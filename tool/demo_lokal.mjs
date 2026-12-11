// Membuat akun penilaian pada Supabase CLI yang berjalan di laptop.
import { execFileSync } from "node:child_process";
import { writeFileSync } from "node:fs";

const cli = process.platform === "win32" ? "supabase.exe" : "supabase";
const local = JSON.parse(execFileSync(cli, ["status", "-o", "json"], { encoding: "utf8" }));
const base = new URL(local.API_URL);
if (!["localhost", "127.0.0.1"].includes(base.hostname)) throw Error("Gunakan proyek Supabase lokal.");
const secret = local.SERVICE_ROLE_KEY ?? local.SECRET_KEY;
const anon = local.ANON_KEY ?? local.PUBLISHABLE_KEY;
if (!secret || !anon) throw Error("Kunci Supabase lokal tidak ditemukan.");

async function api(path, method = "GET", body) {
  const response = await fetch(new URL(path, base), {
    method, headers: { apikey: secret, Authorization: "Bearer " + secret, "Content-Type": "application/json" },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!response.ok) throw Error(method + " " + path.split("?")[0] + " gagal (" + response.status + ")");
  const text = await response.text();
  return text ? JSON.parse(text) : null;
}

const users = (await api("/auth/v1/admin/users?per_page=1000")).users;
for (const [role, nama, nim] of [["admin", "Pengurus Demo", "UKM-001"], ["peminjam", "Anggota Demo", "UKM-002"]]) {
  const email = role + "@savi.test";
  const entry = users.find((u) => u.email === email);
  const body = { password: "Savi-Demo-2026", email_confirm: true, user_metadata: { nama, nim } };
  const user = entry ? await api("/auth/v1/admin/users/" + entry.id, "PUT", body)
    : await api("/auth/v1/admin/users", "POST", { email, ...body });
  await api("/rest/v1/profiles?id=eq." + user.id, "PATCH", { nama, nim, role });
}
writeFileSync("env.local.json", JSON.stringify({ SUPABASE_URL: base.origin, SUPABASE_ANON_KEY: anon }, null, 2));
console.log("Dua akun demo lokal siap. Konfigurasi Android tersedia di env.local.json.");
