# Savi

Savi adalah aplikasi Android untuk peminjaman inventaris UKM. Anggota bisa mencari barang, memilih lokasi pemakaian, mengajukan pinjaman hingga 14 hari, dan memantau pengembalian. Pengurus mengelola katalog dan memproses pengajuan. Tanggal jatuh tempo, status, dan foto kondisi tersimpan bersama riwayat pinjaman.

## Rancangan layar

Delapan belas pratinjau menampilkan widget aplikasi pada ukuran 390 × 844 dengan data uji. Beranda tersedia untuk kedua peran. Layar lokasi memperlihatkan kondisi offline. [Lihat rancangan layar](docs/rancangan/README.md)

## Menjalankan proyek

Proyek ini memakai Flutter 3.47.5, Dart 3.13.4, Java 17 dan Android SDK 36. Nama paket Android adalah `com.unpam.sipeh02.savi`. Versi minimum Android adalah 7.0 (API 24).

1. Terapkan `supabase/migrations/202612100001_savi.sql` ke proyek Supabase Savi melalui SQL Editor. Jika memakai CLI yang sudah masuk, jalankan `supabase link --project-ref <project-ref>` lalu `supabase db push`. `supabase/seed.sql` mengisi empat barang contoh dan aman dijalankan kembali.
2. Aktifkan penyedia Email di Supabase Auth. Salin `env.example.json` menjadi `env.json` lalu isi URL dan **publishable key atau anon key** proyek. Isi `AUTHOR_NIM` bila NIM pembuat sudah tersedia.
3. Daftarkan aplikasi Android dengan nama paket di atas di proyek Firebase. Simpan konfigurasi klien di `android/app/google-services.json`. Konfigurasi pengirim push dijelaskan di bagian notifikasi.
4. Jalankan perintah berikut dari folder yang berisi `pubspec.yaml`.

```sh
flutter pub get
flutter run --dart-define-from-file=env.json
```

Daftar dari layar awal, lalu konfirmasi email jika fitur konfirmasi aktif. Akun baru mendapat peran `peminjam`. Untuk menunjuk pengurus, ubah `profiles.role` akun tersebut menjadi `admin` di Supabase, lalu sinkronkan aplikasi.

## Demo lokal dengan Supabase CLI

Untuk pengujian di laptop dengan Docker dan Supabase CLI, jalankan `supabase start` dari folder proyek. Migrasi dan inventaris contoh dimuat saat database lokal pertama kali dibuat. Dengan Node.js 18 ke atas, jalankan rangkaian berikut untuk menyiapkan dua akun Supabase Auth dan membuka aplikasi di emulator atau HP yang terhubung melalui ADB.

```sh
node tool/demo_lokal.mjs
adb reverse tcp:54321 tcp:54321
flutter run --dart-define-from-file=env.local.json
```

| Peran | Email lokal | Kata sandi demo lokal |
| --- | --- | --- |
| Pengurus | admin@savi.test | Savi-Demo-2026 |
| Anggota | peminjam@savi.test | Savi-Demo-2026 |

Skrip demo hanya menggunakan server loopback milik Supabase CLI. Akun pada proyek cloud dibuat melalui Auth proyek tersebut. APK release menggunakan HTTPS untuk backend.

## Penyimpanan dan sinkronisasi

Setiap akun memiliki database SQLite dan direktori foto sendiri. Sesi Supabase yang tersimpan memungkinkan pengguna membuka aplikasi saat koneksi terputus. Perubahan barang, profil, pengajuan, dan pembatalan ditulis bersama tugas sinkronisasi dalam satu transaksi. Layar **Status sinkron** menunjukkan jumlah percobaan dan pesan kegagalan. Pengguna bisa mencoba lagi atau membuang perubahan dan memulihkan data server.

```mermaid
flowchart LR
  V[Layar Flutter] --> VM[SaviViewModel]
  VM --> L[(SQLite dan antrean)]
  L --> SY[SyncService]
  SY --> API[Supabase Auth, PostgREST dan Storage]
  API --> SY --> L
  VM --> RPC[RPC keputusan admin]
  RPC --> PG[(PostgreSQL)]
  PG --> WH[Database Webhook]
  WH --> EF[kirim-notifikasi]
  EF --> FCM[Firebase Cloud Messaging]
```

Pengajuan menyimpan jumlah yang diminta. Persetujuan mengurangi stok dalam satu transaksi server, pengembalian menambahkannya kembali. Dua pengajuan bisa meminta unit terakhir. Hanya satu persetujuan dapat menggunakan unit tersebut. Admin dapat menolak pengajuan lain dengan alasan. Foto yang sudah diunduh tetap tersedia di perangkat. Saat offline, halaman peta menampilkan koordinat pemakaian.

## Notifikasi

1. Aktifkan Firebase Cloud Messaging API pada proyek Firebase dan beri akun layanan izin `cloudmessaging.messages.create`.
2. Di **Supabase → Edge Functions → Secrets**, isi `FIREBASE_SERVICE_ACCOUNT` dengan JSON akun layanan Firebase dan `WEBHOOK_SECRET` dengan nilai acak khusus proyek. Edge Function menggunakan `SUPABASE_URL` dan `SUPABASE_SERVICE_ROLE_KEY` bawaan lingkungan Supabase.
3. Jalankan `supabase functions deploy kirim-notifikasi` dari proyek yang sudah ditautkan. Fungsi memeriksa header rahasia yang dikirim webhook.
4. Buat Database Webhook untuk `public.peminjaman`, peristiwa **INSERT** dan **UPDATE**. Gunakan HTTP POST ke `https://<project-ref>.supabase.co/functions/v1/kirim-notifikasi` dengan header `Content-Type: application/json` dan `x-savi-webhook` berisi nilai `WEBHOOK_SECRET`.
5. Buka aplikasi sebagai admin dan anggota pada dua perangkat, izinkan notifikasi, lalu ajukan dan setujui pinjaman. Pengajuan yang dibuat saat offline baru mengirim push sesudah tersinkron.

Savi mendaftarkan Firebase Installation ID di `device_tokens` dan mengirim pesan melalui HTTP v1. Pengingat H−1 dan H+1 dijadwalkan di perangkat berdasarkan zona waktu dan jam pilihan pengguna. [Referensi pesan FCM](https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages)

## Pengujian dan build

```sh
flutter analyze
flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
```

Tes Flutter mencakup validasi, pergantian tab, dialog hapus, antrean SQLite setelah restart, penggabungan update, konflik pembatalan, dan jadwal pengingat. Untuk menguji izin dan stok setelah migrasi, jalankan `psql -v ON_ERROR_STOP=1 -f supabase/tests/stok_dan_peran.sql` pada database uji sebagai pemilik database. Uji SQL memakai transaksi yang diakhiri dengan rollback.

Build release lokal membaca `android/key.properties`. Properti yang diperlukan adalah `storeFile`, `storePassword`, `keyAlias`, dan `keyPassword`. `storeFile` relatif terhadap `android/app`. Simpan cadangan privat keystore dan konfigurasi signing. Fallback debug digunakan ketika berkas signing lokal belum tersedia.

Workflow `.github/workflows/release.yml` menguji kode, membangun APK dan AAB bertanda tangan, lalu mengunggah artifact, checksum dan simbol debug. Siapkan repository secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, dan `GOOGLE_SERVICES_JSON_BASE64`. Dispatch manual menghasilkan artifact. Push tag `vMAJOR.MINOR.PATCH` menerbitkan GitHub Release.

## Berkas utama

| Lokasi | Isi |
| --- | --- |
| `lib/auth`, `lib/views`, `lib/navbar.dart` | Autentikasi, empat tab, menu dan formulir |
| `lib/viewmodels`, `lib/models` | State dan validasi aplikasi |
| `lib/helpers/db_helper.dart` | Skema SQLite, transaksi dan pemulihan perubahan |
| `lib/services` | Sinkronisasi, backend, lokasi, foto, push dan pengingat |
| `supabase` | Migrasi, kebijakan akses, contoh inventaris, uji SQL dan Edge Function |
| `test` | Pengujian unit dan widget |
| `PRD_Savi_uas_ammar_ayyis_v1.1.md` | Spesifikasi dan checklist uji perangkat untuk pengumpulan UAS |
