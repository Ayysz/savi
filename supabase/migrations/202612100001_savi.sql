create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  nama text not null, nim text not null default '',
  role text not null default 'peminjam' check (role in ('admin','peminjam')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id,nama,nim) values
    (new.id, coalesce(nullif(trim(new.raw_user_meta_data->>'nama'),''),'Anggota'), coalesce(new.raw_user_meta_data->>'nim',''));
  return new;
end $$;
create trigger savi_new_user after insert on auth.users for each row execute function public.handle_new_user();
insert into public.profiles(id,nama,nim)
select id, coalesce(nullif(trim(raw_user_meta_data->>'nama'),''),'Anggota'), coalesce(raw_user_meta_data->>'nim','') from auth.users on conflict do nothing;

create table public.barang (
  id uuid primary key, nama text not null check (length(trim(nama)) > 0),
  kategori text not null check (kategori in ('elektronik','perlengkapan_acara','olahraga','sekretariat','lainnya')),
  deskripsi text, stok_total int not null check(stok_total >= 0),
  stok_tersedia int not null check(stok_tersedia between 0 and stok_total),
  kondisi text not null check(kondisi in ('baik','rusak_ringan','rusak_berat')),
  lokasi_simpan text, foto_url text, created_by uuid references public.profiles default auth.uid(),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz
);
create table public.peminjaman (
  id uuid primary key, barang_id uuid not null references public.barang,
  peminjam_id uuid not null references public.profiles, jumlah int not null check (jumlah > 0),
  tanggal_pinjam date not null, tanggal_jatuh_tempo date not null,
  check(tanggal_jatuh_tempo between tanggal_pinjam and tanggal_pinjam + 14),
  status text not null default 'menunggu' check(status in ('menunggu','dipinjam','dikembalikan','ditolak','dibatalkan')),
  keperluan text not null check(length(trim(keperluan)) > 0),
  latitude double precision not null check(latitude between -90 and 90),
  longitude double precision not null check(longitude between -180 and 180), alamat_pemakaian text,
  diproses_oleh uuid references public.profiles, alasan_tolak text, tanggal_kembali timestamptz,
  kondisi_kembali text check(kondisi_kembali in ('baik','rusak_ringan','rusak_berat')), catatan_kembali text, foto_kondisi_url text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz
);
create index on public.peminjaman(barang_id,status);
create index on public.peminjaman(peminjam_id,updated_at);
create index on public.barang(updated_at);
create table public.device_tokens (
  token text primary key, user_id uuid not null references public.profiles on delete cascade,
  updated_at timestamptz not null default now()
);
create function public.set_updated_at() returns trigger language plpgsql set search_path='' as $$
begin new.updated_at := clock_timestamp(); return new; end $$;
create trigger stempel_barang before insert or update on public.barang for each row execute function public.set_updated_at();
create trigger stempel_pinjam before insert or update on public.peminjaman for each row execute function public.set_updated_at();
create trigger stempel_profil before update on public.profiles for each row execute function public.set_updated_at();
create trigger stempel_token before update on public.device_tokens for each row execute function public.set_updated_at();

create function public.is_admin() returns boolean language sql stable security definer set search_path='' as $$
select exists(select 1 from public.profiles where id=auth.uid() and role='admin')
$$;
create function public.sesuaikan_stok_total() returns trigger language plpgsql set search_path='' as $$
begin
  if tg_op='INSERT' then new.stok_tersedia := new.stok_total;
  else new.stok_tersedia := old.stok_tersedia + new.stok_total - old.stok_total;
  end if;
  if new.stok_tersedia < 0 then raise exception 'Stok total lebih kecil dari jumlah yang sedang dipinjam'; end if;
  return new;
end $$;
create trigger hitung_stok before insert or update of stok_total on public.barang for each row execute function public.sesuaikan_stok_total();

create function public.cegah_hapus_barang_aktif() returns trigger language plpgsql set search_path='' as $$
begin
  if new.deleted_at is not null and exists(select 1 from public.peminjaman where barang_id=new.id and status in ('menunggu','dipinjam')) then
    raise exception 'Barang masih memiliki peminjaman aktif atau menunggu';
  end if;
  return new;
end $$;
create trigger cek_hapus before update of deleted_at on public.barang for each row execute function public.cegah_hapus_barang_aktif();

create function public.cek_barang_pengajuan() returns trigger language plpgsql security definer set search_path='' as $$
begin
  -- Kunci baris yang sama dengan penghapusan agar pengajuan dan hapus tidak berlomba.
  perform 1 from public.barang where id=new.barang_id and deleted_at is null for update;
  if not found then raise exception 'Barang sudah dihapus'; end if;
  return new;
end $$;
create trigger cek_pengajuan before insert on public.peminjaman for each row execute function public.cek_barang_pengajuan();

create function public.setujui_peminjaman(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
declare p public.peminjaman;
begin
  if not public.is_admin() then raise exception 'Khusus admin'; end if;
  select * into p from public.peminjaman where id=p_id and status='menunggu' for update;
  if not found then raise exception 'Pengajuan sudah diproses'; end if;
  update public.barang set stok_tersedia=stok_tersedia-p.jumlah where id=p.barang_id and deleted_at is null and stok_tersedia >= p.jumlah;
  if not found then raise exception 'Stok tidak cukup'; end if;
  update public.peminjaman set status='dipinjam', diproses_oleh=auth.uid() where id=p_id;
end $$;

create function public.tolak_peminjaman(p_id uuid,p_alasan text) returns void language plpgsql security definer set search_path='' as $$
begin
  if not public.is_admin() then raise exception 'Khusus admin'; end if;
  update public.peminjaman set status='ditolak',alasan_tolak=nullif(trim(p_alasan),''),diproses_oleh=auth.uid() where id=p_id and status='menunggu';
  if not found then raise exception 'Pengajuan sudah diproses'; end if;
end $$;
create function public.kembalikan_peminjaman(p_id uuid,p_kondisi text,p_catatan text,p_foto_url text) returns void language plpgsql security definer set search_path='' as $$
declare p public.peminjaman;
begin
  if not public.is_admin() then raise exception 'Khusus admin'; end if;
  if p_kondisi is null or p_kondisi not in ('baik','rusak_ringan','rusak_berat') or coalesce(trim(p_foto_url),'')='' then raise exception 'Lengkapi kondisi dan foto'; end if;
  select * into p from public.peminjaman where id=p_id and status='dipinjam' for update;
  if not found then raise exception 'Pinjaman sudah diproses'; end if;
  update public.barang set stok_tersedia=stok_tersedia+p.jumlah, kondisi=p_kondisi where id=p.barang_id;
  update public.peminjaman set status='dikembalikan',tanggal_kembali=now(),diproses_oleh=auth.uid(),
    kondisi_kembali=p_kondisi,catatan_kembali=p_catatan,foto_kondisi_url=p_foto_url where id=p_id;
end $$;

alter table public.profiles enable row level security;
alter table public.barang enable row level security;
alter table public.peminjaman enable row level security;
alter table public.device_tokens enable row level security;
revoke all on public.profiles,public.barang,public.peminjaman,public.device_tokens from public,anon,authenticated;
grant select on public.profiles,public.barang,public.peminjaman,public.device_tokens to authenticated;
grant update(nama,nim) on public.profiles to authenticated;
grant insert(id,nama,kategori,deskripsi,stok_total,kondisi,lokasi_simpan,foto_url),update(nama,kategori,deskripsi,stok_total,kondisi,lokasi_simpan,foto_url,deleted_at) on public.barang to authenticated;
grant insert(id,barang_id,peminjam_id,jumlah,tanggal_pinjam,tanggal_jatuh_tempo,keperluan,latitude,longitude,alamat_pemakaian),update(status) on public.peminjaman to authenticated;
grant insert,update,delete on public.device_tokens to authenticated;
grant all on public.profiles,public.barang,public.peminjaman,public.device_tokens to service_role;
create policy baca_profil on public.profiles for select to authenticated using(true);
create policy ubah_profil on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy baca_barang on public.barang for select to authenticated using(true);
create policy tambah_barang on public.barang for insert to authenticated with check(public.is_admin());
create policy ubah_barang on public.barang for update to authenticated using(public.is_admin() and deleted_at is null) with check(public.is_admin());
create policy baca_pinjam on public.peminjaman for select to authenticated using(peminjam_id=auth.uid() or public.is_admin());
create policy ajukan on public.peminjaman for insert to authenticated with check(peminjam_id=auth.uid() and status='menunggu');
create policy batalkan on public.peminjaman for update to authenticated using(peminjam_id=auth.uid() and status='menunggu') with check(status='dibatalkan' and peminjam_id=auth.uid());
create policy token_sendiri on public.device_tokens for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
insert into storage.buckets(id,name,public) values ('foto-barang','foto-barang',false),('foto-kondisi','foto-kondisi',false);
create policy baca_foto on storage.objects for select to authenticated using(bucket_id in ('foto-barang','foto-kondisi'));
create policy tambah_foto on storage.objects for insert to authenticated with check(bucket_id in ('foto-barang','foto-kondisi') and public.is_admin());
create policy ubah_foto on storage.objects for update to authenticated using(bucket_id in ('foto-barang','foto-kondisi') and public.is_admin()) with check(bucket_id in ('foto-barang','foto-kondisi') and public.is_admin());
revoke execute on function public.setujui_peminjaman(uuid),public.tolak_peminjaman(uuid,text),public.kembalikan_peminjaman(uuid,text,text,text),public.is_admin() from public,anon;
grant execute on function public.setujui_peminjaman(uuid),public.tolak_peminjaman(uuid,text),public.kembalikan_peminjaman(uuid,text,text,text),public.is_admin() to authenticated;
