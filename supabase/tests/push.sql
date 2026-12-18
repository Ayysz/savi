-- Uji trigger dengan data sementara. ROLLBACK mencegah pengiriman ke FCM.
begin;
create temporary table savi_uji_push(id uuid primary key, status text);
create trigger savi_uji_status after insert or update of status on savi_uji_push
for each row execute function savi_private.peminjaman_push();

do $test$
declare
  pinjaman uuid := gen_random_uuid();
  states text[];
begin
  insert into savi_uji_push values (pinjaman, 'menunggu');
  update savi_uji_push set status = 'menunggu';
  update savi_uji_push set status = 'dipinjam';
  update savi_uji_push set status = 'dikembalikan';
  update savi_uji_push set status = 'ditolak';
  update savi_uji_push set status = 'dibatalkan';

  select array_agg(convert_from(body,'utf8')::jsonb->>'status' order by id)
  into states from net.http_request_queue
  where url like '%/functions/v1/kirim-notifikasi'
    and convert_from(body,'utf8')::jsonb->>'id' = pinjaman::text
    and headers->>'x-savi-webhook' ~ '^[a-f0-9]{64}$';
  if states is distinct from array['menunggu','dipinjam','dikembalikan','ditolak'] then
    raise exception 'Antrean status tidak sesuai: %', states;
  end if;
end
$test$;
rollback;
