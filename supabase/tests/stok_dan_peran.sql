-- Jalankan dengan psql -v ON_ERROR_STOP=1 pada database pengujian setelah migrasi.
begin;
insert into auth.users(id,raw_user_meta_data) values
('00000000-0000-4000-8000-000000000001','{"nama":"Pengurus uji"}'),
('00000000-0000-4000-8000-000000000002','{"nama":"Anggota uji"}');
update public.profiles set role='admin' where id='00000000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
insert into public.barang(id,nama,kategori,stok_total,kondisi) values
('00000000-0000-4000-8000-000000000003','HT uji','elektronik',1,'baik') on conflict (id) do nothing;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
insert into public.peminjaman(id,barang_id,peminjam_id,jumlah,tanggal_pinjam,tanggal_jatuh_tempo,keperluan,latitude,longitude)
select id::uuid,'00000000-0000-4000-8000-000000000003',auth.uid(),1,current_date,current_date+14,'Acara',-6.3,106.7
from (values ('00000000-0000-4000-8000-000000000004'),('00000000-0000-4000-8000-000000000005')) as ids(id)
on conflict (id) do nothing;
do $$
begin
  begin
    update public.profiles set role='admin' where id=auth.uid();
    raise exception 'Role dapat diubah oleh peminjam';
  exception when insufficient_privilege then null; end;
  begin
    perform public.setujui_peminjaman('00000000-0000-4000-8000-000000000004');
    raise exception 'Persetujuan peminjam diterima';
  exception when raise_exception then if sqlerrm <> 'Khusus admin' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
select public.setujui_peminjaman('00000000-0000-4000-8000-000000000004');
do $$
begin
  if (select stok_tersedia from public.barang where id='00000000-0000-4000-8000-000000000003')<>0 then raise exception 'Stok gagal berkurang'; end if;
  begin
    perform public.setujui_peminjaman('00000000-0000-4000-8000-000000000005');
    raise exception 'Dua pengajuan mendapat stok terakhir';
  exception when raise_exception then if sqlerrm <> 'Stok tidak cukup' then raise; end if; end;
  begin
    update public.barang set deleted_at=now() where id='00000000-0000-4000-8000-000000000003';
    raise exception 'Barang aktif dapat dihapus';
  exception when raise_exception then if sqlerrm <> 'Barang masih memiliki peminjaman aktif atau menunggu' then raise; end if; end;
end $$;
select public.tolak_peminjaman('00000000-0000-4000-8000-000000000005','Stok habis');
select public.kembalikan_peminjaman('00000000-0000-4000-8000-000000000004','baik','Lengkap','uji.jpg');
do $$
begin
  if (select stok_tersedia from public.barang where id='00000000-0000-4000-8000-000000000003')<>1 then raise exception 'Stok gagal kembali'; end if;
end $$;
rollback;
