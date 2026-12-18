# Savi

Savi adalah aplikasi Android untuk peminjaman inventaris UKM. Anggota bisa mencari barang, memilih lokasi pemakaian, mengajukan pinjaman hingga 14 hari, dan memantau pengembalian. Pengurus mengelola katalog dan memproses pengajuan. Tanggal jatuh tempo, status, dan foto kondisi tersimpan bersama riwayat pinjaman.

## Rancangan layar

Delapan belas pratinjau menampilkan widget aplikasi pada ukuran 390 × 844 dengan data uji. Beranda tersedia untuk kedua peran. Layar lokasi memperlihatkan kondisi offline. [Lihat rancangan layar](docs/rancangan/README.md)

## Menjalankan proyek

Proyek ini memakai Flutter 3.47.5, Dart 3.13.4, Java 17 dan Android SDK 36. Nama paket Android adalah `com.unpam.sipeh02.savi`. Versi minimum Android adalah 7.0 (API 24).

1. Di proyek Supabase untuk Savi, buka **SQL Editor** dan jalankan [migrasi Savi](supabase/migrations/202612100001_savi.sql) sekali sebelum membuat akun pertama. Migrasi membuat tabel `profiles`, `barang`, `peminjaman` dan `device_tokens`, kebijakan akses serta dua bucket privat `foto-barang` dan `foto-kondisi`. Jika tabel sudah ada, cek skemanya sebelum menjalankan migrasi. Untuk proyek baru yang memakai CLI, pilih jalur `supabase link --project-ref <project-ref>` lalu `supabase db push` sebagai alternatif SQL Editor. [Data contoh](supabase/seed.sql) mengisi empat barang dan aman dijalankan kembali.
2. Aktifkan penyedia Email di Supabase Auth. Salin [env.example.json](env.example.json) menjadi `env.json` di samping `pubspec.yaml`. Isi `SUPABASE_URL` dengan URL proyek HTTPS dan `SUPABASE_ANON_KEY` dengan **publishable key** atau **anon key** dari proyek yang sama. `AUTHOR_NIM` opsional. Nilai ini ikut dikemas ke aplikasi. Simpan kunci `service_role`, `sb_secret_...` dan akun layanan hanya di server.
3. Daftarkan aplikasi Android `com.unpam.sipeh02.savi` di Firebase. Unduh konfigurasi aplikasi Android dan simpan di `android/app/google-services.json`. Ikuti [langkah notifikasi](#notifikasi) untuk mengaktifkan pengiriman dari server.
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
  PG --> WH[Trigger PostgreSQL dan pg_net]
  WH --> EF[kirim-notifikasi]
  EF --> FCM[Firebase Cloud Messaging]
```

Pengajuan menyimpan jumlah yang diminta. Persetujuan mengurangi stok dalam satu transaksi server, pengembalian menambahkannya kembali. Dua pengajuan bisa meminta unit terakhir. Hanya satu persetujuan dapat menggunakan unit tersebut. Admin dapat menolak pengajuan lain dengan alasan. Foto yang sudah diunduh tetap tersedia di perangkat. Saat offline, halaman peta menampilkan koordinat pemakaian.

## Notifikasi

Untuk proyek baru, selesaikan migrasi sebelum memasang pemicu berikut. Pada backend yang sudah aktif, gunakan bagian pengujian di bawah untuk mengecek konfigurasi.

1. Di Firebase, aktifkan Cloud Messaging API. Buat akun layanan khusus pengirim dengan peran **Firebase Cloud Messaging API Admin** pada proyek aplikasi Android. [Panduan FCM HTTP v1](https://firebase.google.com/docs/cloud-messaging/send/v1-api)
2. Di Supabase Vault, simpan `savi_project_url` berisi `https://<project-ref>.supabase.co` tanpa garis miring di akhir dan `savi_webhook_secret` berisi 32 byte acak dalam format heksadesimal.
3. Di **Edge Functions → Secrets**, isi `FIREBASE_SERVICE_ACCOUNT` dengan JSON akun pengirim dan `WEBHOOK_SECRET` dengan nilai yang sama persis dengan `savi_webhook_secret`. Simpan kunci privat di server. Fungsi juga menggunakan `SUPABASE_URL` dan `SUPABASE_SERVICE_ROLE_KEY` bawaan Supabase.
4. Jalankan `supabase functions deploy kirim-notifikasi --use-api` dari proyek yang sudah ditautkan. Pengaturan `verify_jwt = false` di `supabase/config.toml` berlaku khusus fungsi ini. Fungsi memeriksa tanda tangan HMAC-SHA256 atas isi permintaan dan menolak tanda tangan yang lebih lama dari lima menit.
5. Jalankan [setup_push.sql](supabase/setup_push.sql) di SQL Editor. Skrip memasang satu trigger `savi_push_peminjaman` pada `public.peminjaman` dan mengirimkan kejadian lewat `pg_net`. Hindari webhook kedua untuk kejadian yang sama agar pesan tidak terkirim ganda.

### Menguji push

#### Simulasi pengajuan dengan satu HP

Pasang Savi v1.0.2 atau lebih baru. Masuk sekali sebagai `admin@admin.com`, izinkan notifikasi dan sinkronkan saat online. Biarkan akun admin tetap masuk. Untuk menguji notifikasi di latar belakang, tekan tombol Home di HP.

Dari folder proyek di laptop, jalankan salah satu perintah berikut.

```sh
node tool/test_fcm.mjs --cek
node tool/test_fcm.mjs
```

`--cek` hanya menghitung perangkat admin yang terdaftar. Perintah tanpa opsi mengirim satu pemberitahuan **[TES] Savi · Pengajuan baru** ke perangkat admin yang paling baru terdaftar. Tes ini tidak membuat pinjaman atau mengubah stok. Jika FCM menerima pesan, periksa panel notifikasi di HP untuk memastikan pesan tampil.

[Skrip Node.js](tool/test_fcm.mjs) memakai Node.js 22+, npm, `env.json` dan sesi Supabase CLI dari proyek yang ditautkan. Untuk laptop baru, jalankan `npx supabase login` dan `npx supabase link --project-ref <project-ref>` terlebih dahulu. Kunci privat tetap di server. Mode pengiriman memerlukan versi terbaru fungsi `kirim-notifikasi`.

#### Pengujian server tanpa HP

[Tes SQL](supabase/tests/push.sql) menguji perubahan status dengan tabel sementara dan rollback. Untuk memeriksa koneksi Vault, Edge Function dan FCM tanpa mengirim notifikasi, jalankan kueri ini di SQL Editor.

```sql
select savi_private.enqueue_push('{"type":"VALIDATE"}'::jsonb) as request_id;
```

Tunggu beberapa detik lalu ganti `123` dengan ID dari hasil kueri tadi.

```sql
select status_code, content, error_msg from net._http_response where id = 123;
```

Hasil yang diharapkan adalah HTTP 200 dengan `{"valid":true}`. Untuk menguji penerimaan di perangkat, masuk sebagai admin dan anggota di dua HP, izinkan notifikasi, lalu ajukan dan setujui pinjaman. Admin menerima pengajuan baru. Anggota menerima perubahan status. Pengajuan offline baru mengirim push sesudah sinkronisasi.

Savi mendaftarkan Firebase Installation ID di `device_tokens` dan mengirim pesan melalui HTTP v1. Pengingat H−1 dan H+1 dijadwalkan di perangkat berdasarkan zona waktu dan jam pilihan pengguna. [Referensi pesan FCM](https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages)

## Build release di Windows

Buka PowerShell di folder proyek. Pastikan `flutter.bat` tersedia di PATH, `JAVA_HOME` menunjuk ke JDK, dan `ANDROID_HOME` menunjuk ke Android SDK dengan Build Tools 36.0.0. Gunakan keystore yang sama untuk setiap pembaruan. Simpan cadangan privat keystore dan `android/key.properties` di luar repo. Properti `storeFile` relatif terhadap `android/app`, disertai `storePassword`, `keyAlias` dan `keyPassword`.

```powershell
.\release.ps1 -CheckOnly
.\release.ps1
```

Perintah pertama memeriksa alat, sertifikat dan konfigurasi klien secara lokal. Perintah kedua juga mengunci versi dependensi sesuai `pubspec.lock`, menjalankan analisis dan tes, membangun APK dan AAB, lalu mencocokkan kedua tanda tangan dengan keystore. Hasil beserta `SHA256SUMS.txt` ada di `build/release/` per versi dan waktu build. Angka setelah `+` pada `version` di `pubspec.yaml` adalah nomor build. Naikkan untuk pembaruan yang akan dibagikan.

Simpan salinan simbol dari `build/symbols/` sebelum menjalankan `flutter clean`. Build lokal tidak mengunggah berkas atau membuat tag Git. Uji login, sinkronisasi dan push pada perangkat sebelum distribusi.

Jika berkas klien belum tersedia, `.\release.ps1 -TestBuild` tetap dapat menguji kompilasi dan signing. Hasilnya khusus pengujian di `build/uji/`. Tanpa `env.json`, login tidak tersedia. Tanpa `google-services.json`, push Firebase tidak tersedia.

## Pengujian dan build manual

```sh
flutter analyze
flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
```

Tes Flutter mencakup validasi, pergantian tab, dialog hapus, antrean SQLite setelah restart, penggabungan update, konflik pembatalan, dan jadwal pengingat. Untuk menguji izin dan stok setelah migrasi, jalankan `psql -v ON_ERROR_STOP=1 -f supabase/tests/stok_dan_peran.sql` pada database uji sebagai pemilik database. Uji SQL memakai transaksi yang diakhiri dengan rollback.

Perintah Flutter langsung memakai tanda tangan debug jika `android/key.properties` tidak ada. Skrip `release.ps1` akan berhenti dalam kondisi tersebut.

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
