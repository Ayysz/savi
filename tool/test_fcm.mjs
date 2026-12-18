// Jalankan "node tool/test_fcm.mjs --cek" atau hilangkan --cek untuk mengirim.
import { execSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { setTimeout as wait } from "node:timers/promises";
import { fileURLToPath } from "node:url";

process.chdir(fileURLToPath(new URL("../", import.meta.url)));
const args = process.argv.slice(2);
const check = args[0] === "--cek";
if (args.length && (!check || args.length !== 1)) {
  console.error("Gunakan node tool/test_fcm.mjs [--cek]");
  process.exit(1);
}

// Gunakan sesi CLI pemilik proyek. Kunci pengirim dan token HP tetap di server.
function query(ref, sql, mode) {
  const file = `supabase/.temp/tes-fcm-${randomUUID()}.sql`;
  writeFileSync(file, sql, { flag: "wx" });
  try {
    const output = execSync(
      `npx --yes --prefer-offline supabase@3.7.0 db query --remote=${ref} ${mode} --file ${file} --output-format json`,
      { encoding: "utf8", windowsHide: true, timeout: 60000 },
    );
    return JSON.parse(output).rows[0];
  } catch {
    throw Error("Kueri gagal. Periksa koneksi dan sesi npx supabase login. Cek hasil sebelum mencoba lagi.");
  } finally {
    unlinkSync(file);
  }
}

async function main() {
  const ref = readFileSync("supabase/.temp/project-ref", "utf8").trim();
  const { SUPABASE_URL } = JSON.parse(readFileSync("env.json", "utf8"));
  if (!/^[a-z0-9]{20}$/.test(ref) || SUPABASE_URL !== `https://${ref}.supabase.co`) {
    throw Error("Proyek Supabase CLI dan env.json tidak cocok.");
  }

  const target = query(ref, `
    select p.id, count(t.token) as devices
    from public.profiles p join auth.users u on u.id = p.id
    left join public.device_tokens t on t.user_id = p.id
    where u.email = 'admin@admin.com' and p.role = 'admin' and u.deleted_at is null
    group by p.id;`, "--read-only");
  if (!target) throw Error("Akun admin@admin.com tidak ditemukan atau bukan admin.");
  console.log(`Perangkat admin terdaftar: ${target.devices}`);
  const hint = "Masuk sebagai admin di Savi v1.0.2 atau lebih baru, izinkan notifikasi, lalu sinkronkan.";
  if (check) {
    console.log(target.devices ? "Tujuan tersedia. Tidak ada pesan dikirim." : hint);
    return;
  }
  if (!target.devices) throw Error(hint);
  if (!/^[0-9a-f-]{36}$/.test(target.id)) throw Error("ID admin tidak valid.");
  const { request_id: id } = query(ref, `
    select savi_private.enqueue_push(
      jsonb_build_object('type','TEST_ADMIN','user_id','${target.id}'::uuid)
    ) as request_id;`, "--yes");
  if (!Number.isSafeInteger(id) || id < 1) throw Error("ID antrean tidak valid.");
  console.log(`Memeriksa hasil permintaan #${id}...`);

  // Hanya baca hasil saat menunggu agar satu perintah tidak mengirim dua kali.
  for (let i = 0; i < 4; i++) {
    await wait(1000);
    const row = query(ref, `select status_code, content, timed_out from net._http_response where id = ${id}`, "--read-only");
    if (!row) continue;
    if (row.timed_out) break;
    const result = JSON.parse(row.content || "{}");
    if (row.status_code !== 200) throw Error(`Webhook HTTP ${row.status_code}. FCM: ${result.fcm ?? "periksa log kirim-notifikasi"}.`);
    if (result.terkirim === 1) {
      console.log("FCM menerima satu notifikasi [TES]. Periksa HP admin.");
      return;
    }
    throw Error(hint);
  }
  throw Error(`Belum ada konfirmasi untuk #${id}. Periksa HP sebelum mengulang.`);
}

main().catch((error) => {
  console.error(error.code === "ENOENT" ? "Periksa env.json dan jalankan npx supabase link." : error.message);
  process.exitCode = 1;
});
