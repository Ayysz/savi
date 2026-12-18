-- Jalankan setelah migrasi Savi dan konfigurasi Vault. Aman dijalankan ulang.
begin;
create extension if not exists pg_net with schema extensions;
create schema if not exists savi_private;
revoke all on schema savi_private from public, anon, authenticated;

-- Kirim tanda tangan per kejadian. Kunci dan isi lengkap pinjaman tidak masuk antrean.
create or replace function savi_private.enqueue_push(event jsonb)
returns bigint language plpgsql set search_path = '' as $$
declare
  endpoint text;
  secret text;
  payload jsonb := event || jsonb_build_object('iat', floor(extract(epoch from clock_timestamp()))::bigint);
begin
  select decrypted_secret into strict endpoint from vault.decrypted_secrets where name = 'savi_project_url';
  select decrypted_secret into strict secret from vault.decrypted_secrets where name = 'savi_webhook_secret';
  if endpoint !~ '^https://[a-z0-9]+[.]supabase[.]co$' or length(secret) < 32 then
    raise exception 'Konfigurasi webhook Savi tidak valid';
  end if;
  return net.http_post(
    url := endpoint || '/functions/v1/kirim-notifikasi',
    body := payload,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-savi-webhook', encode(extensions.hmac(payload::text, secret, 'sha256'), 'hex')
    ),
    timeout_milliseconds := 15000
  );
end $$;
revoke all on function savi_private.enqueue_push(jsonb) from public, anon, authenticated;

create or replace function savi_private.peminjaman_push()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (tg_op = 'INSERT' and new.status = 'menunggu') or
     (tg_op = 'UPDATE' and old.status is distinct from new.status and
      new.status in ('dipinjam','ditolak','dikembalikan')) then
    perform savi_private.enqueue_push(jsonb_build_object(
      'type', tg_op, 'id', new.id, 'status', new.status
    ));
  end if;
  return new;
exception when others then
  -- Gangguan notifikasi tidak boleh membatalkan transaksi peminjaman.
  raise warning 'Antrean notifikasi Savi gagal (%)', sqlstate;
  return new;
end $$;
revoke all on function savi_private.peminjaman_push() from public, anon, authenticated;

create or replace trigger savi_push_peminjaman
after insert or update of status on public.peminjaman
for each row execute function savi_private.peminjaman_push();
commit;
