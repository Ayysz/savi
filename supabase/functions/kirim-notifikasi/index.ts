import { createClient } from "npm:@supabase/supabase-js@2.90.1";
import { importPKCS8, SignJWT } from "npm:jose@6.1.3";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
let cached: { token: string; expires: number } | undefined;
type Account = { project_id: string; client_email: string; private_key: string };

async function accessToken(account: Account) {
  if (cached && cached.expires > Date.now() + 60000) return cached.token;
  const audience = "https://oauth2.googleapis.com/token";
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/firebase.messaging" })
    .setProtectedHeader({ alg: "RS256" }).setIssuer(account.client_email)
    .setAudience(audience).setIssuedAt().setExpirationTime("55m")
    .sign(await importPKCS8(account.private_key, "RS256"));
  const response = await fetch(audience, { method: "POST", body: new URLSearchParams({
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion,
  }) });
  if (!response.ok) throw new Error("Autentikasi FCM gagal");
  const data = await response.json();
  cached = { token: data.access_token, expires: Date.now() + data.expires_in * 1000 };
  return cached.token;
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("WEBHOOK_SECRET");
  if (!secret || req.headers.get("x-savi-webhook") !== secret) return new Response("Akses ditolak", { status: 401 });
  if (req.method !== "POST") return new Response(null, { status: 405 });
  try {
    const event = await req.json();
    const record = event.record;
    if (event.table !== "peminjaman" || event.schema !== "public" || !record) return new Response(null, { status: 204 });
    const fresh = event.type === "INSERT" && record.status === "menunggu";
    const changed = event.type === "UPDATE" && event.old_record?.status !== record.status &&
      ["dipinjam", "ditolak", "dikembalikan"].includes(record.status);
    if (!fresh && !changed) return new Response(null, { status: 204 });
    const { data: item, error: itemError } = await db.from("barang").select("nama").eq("id", record.barang_id).single();
    if (itemError) throw itemError;
    const { data: person, error: personError } = await db.from("profiles").select("nama").eq("id", record.peminjam_id).single();
    if (personError) throw personError;
    const itemName = item.nama + " ×" + record.jumlah;
    const body = fresh ? "Pengajuan baru dari " + person.nama + " untuk " + itemName + "." :
      record.status === "dipinjam" ? "Pengajuan " + itemName + " disetujui. Jatuh tempo " + record.tanggal_jatuh_tempo + "." :
      record.status === "ditolak" ? "Pengajuan " + itemName + " ditolak. " + (record.alasan_tolak || "") :
      "Pengembalian " + itemName + " tercatat. Terima kasih!";
    let query = db.from("device_tokens").select("token, profiles!inner(role)");
    query = fresh ? query.eq("profiles.role", "admin") : query.eq("user_id", record.peminjam_id);
    const { data: devices, error } = await query;
    if (error) throw error;
    if (!devices.length) return Response.json({ terkirim: 0 });
    const account: Account = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!);
    const bearer = await accessToken(account);
    let sent = 0;
    for (const { token } of devices) {
      const resp = await fetch("https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send", {
        method: "POST", headers: { Authorization: "Bearer " + bearer, "Content-Type": "application/json" },
        body: JSON.stringify({ message: { fid: token, notification: { title: "Savi · Peminjaman", body },
          data: { peminjaman_id: record.id }, android: { notification: { tag: record.id + "-" + record.status } } } }),
      });
      if (resp.ok) { sent++; continue; }
      const result = await resp.json();
      if (result.error?.details?.some((d: { errorCode?: string }) => d.errorCode === "UNREGISTERED")) {
        await db.from("device_tokens").delete().eq("token", token);
      } else { throw new Error("FCM gagal mengirim (" + resp.status + ")"); }
    }
    return Response.json({ terkirim: sent });
  } catch {
    return Response.json({ error: "Pengiriman notifikasi gagal. Periksa konfigurasi fungsi dan layanan FCM." }, { status: 502 });
  }
});
