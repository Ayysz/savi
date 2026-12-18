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

async function signedBody(req: Request) {
  const secret = Deno.env.get("WEBHOOK_SECRET");
  const signature = req.headers.get("x-savi-webhook");
  if (!secret || !signature || !/^[a-f0-9]{64}$/.test(signature)) return null;
  const body = await req.arrayBuffer();
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" }, false, ["verify"]);
  const mac = Uint8Array.from(signature.match(/../g)!, (pair) => parseInt(pair, 16));
  if (!await crypto.subtle.verify("HMAC", key, mac, body)) return null;
  const event = JSON.parse(new TextDecoder().decode(body));
  if (!Number.isSafeInteger(event.iat) || Math.abs(Date.now() / 1000 - event.iat) > 300) return null;
  return event;
}

async function send(account: Account, message: object, validateOnly = false) {
  const bearer = await accessToken(account);
  return fetch("https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send", {
    method: "POST", headers: { Authorization: "Bearer " + bearer, "Content-Type": "application/json" },
    body: JSON.stringify({ message, validate_only: validateOnly }),
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response(null, { status: 405 });
  try {
    const event = await signedBody(req);
    if (!event) return new Response("Akses ditolak", { status: 401 });
    const account: Account = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!);
    if (event.type === "VALIDATE") {
      const probe = await send(account, {
        topic: "savi_validation_only", notification: { title: "Savi", body: "Uji konfigurasi" },
      }, true);
      return Response.json({ valid: probe.ok }, { status: probe.ok ? 200 : 502 });
    }
    // Hanya perintah bertanda tangan dari antrean privat. Tidak membuat pinjaman.
    if (event.type === "TEST_ADMIN") {
      const { data: device, error } = await db.from("device_tokens")
        .select("token, profiles!inner(role)").eq("profiles.role", "admin")
        .eq("user_id", event.user_id).order("updated_at", { ascending: false })
        .limit(1).maybeSingle();
      if (error) throw error;
      if (!device) return Response.json({ terkirim: 0 });
      const response = await send(account, {
        fid: device.token,
        notification: {
          title: "[TES] Savi · Pengajuan baru",
          body: "Simulasi pengajuan peminjaman 1 proyektor dari anggota. Tidak perlu diproses.",
        },
        data: { jenis: "tes_pengajuan" },
        android: { priority: "high", ttl: "60s", notification: { tag: "savi-tes-pengajuan" } },
      });
      if (response.ok) return Response.json({ terkirim: 1 });
      const result = await response.json();
      const code = result.error?.details?.find((d: { errorCode?: string }) => d.errorCode)?.errorCode;
      return Response.json({ terkirim: 0, fcm: code ?? response.status }, { status: 502 });
    }
    const fresh = event.type === "INSERT" && event.status === "menunggu";
    const changed = event.type === "UPDATE" && ["dipinjam", "ditolak", "dikembalikan"].includes(event.status);
    if (!fresh && !changed) return new Response(null, { status: 204 });
    const { data: record, error: recordError } = await db.from("peminjaman")
      .select("id,barang_id,peminjam_id,status,jumlah,tanggal_jatuh_tempo,alasan_tolak")
      .eq("id", event.id).eq("status", event.status).is("deleted_at", null).maybeSingle();
    if (recordError) throw recordError;
    if (!record) return new Response(null, { status: 204 });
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
    let sent = 0;
    for (const { token } of devices) {
      const resp = await send(account, {
        fid: token, notification: { title: "Savi · Peminjaman", body },
        data: { peminjaman_id: record.id }, android: { notification: { tag: record.id + "-" + record.status } },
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
