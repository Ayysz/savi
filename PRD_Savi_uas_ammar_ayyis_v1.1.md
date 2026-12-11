# PRD — Savi (Save Inventory): Aplikasi Peminjaman Inventaris UKM Semi-Offline

> **Versi**: 1.1 (hasil sesi *grill-me* + release otomatis GitHub Actions, siap diajukan ke Dosen)
> **Project Flutter**: `uas_ammar_ayyis` · **applicationId**: `com.unpam.sipeh02.savi` · **Nama aplikasi**: Savi
> **Mata Kuliah**: Mobile Programming — Sistem Informasi S-1, Universitas Pamulang
> **Dosen Pengampu**: Samso Supriyatna, S.Kom., M.Kom
> **Jenis**: Project UAS individu, Semester Ganjil 2026/2027, **kelas online** (dikumpulkan lewat E-Learning)
> **Pembuat**: Ammar Ayyis · NIM `<isi NIM>` · Kelas `<isi kelas>`
> **Stack**: Flutter 3.x (Dart ^3.11, Material 3) · Supabase (Auth, PostgREST, Storage, Edge Functions) · SQLite (`sqflite`) · Firebase Cloud Messaging
> **Acuan gaya kode**: `CODING_STYLE_GUIDE.md` (Flutter Coding Style & Architecture Guidelines)

Penanda: **[UAS-n]** = memenuhi kriteria penugasan UAS nomor *n*.

---

## 1. Ringkasan Produk

**Savi** adalah aplikasi Android untuk mengelola peminjaman barang inventaris milik UKM atau himpunan mahasiswa, seperti proyektor, kamera, HT, sound system, banner stand, dan alat olahraga. Pengurus (**admin**) mendaftarkan barang beserta foto dan stoknya. Anggota (**peminjam**) melihat katalog, mengajukan pinjaman lengkap dengan lokasi pemakaian, lalu menerima notifikasi saat pengajuannya diproses dan pengingat saat mendekati jatuh tempo.

Aplikasi bersifat **semi-offline**. Data terakhir tetap bisa dibaca tanpa internet, dan sebagian besar perubahan tetap bisa dibuat. Perubahan disimpan dulu di SQLite, lalu otomatis disinkronkan ke Supabase saat koneksi kembali. Aksi yang mengubah stok tetap wajib online supaya stok selalu akurat.

## 2. Keputusan Desain (Hasil Grill-me)

| # | Topik | Keputusan |
| :--- | :--- | :--- |
| Q1 | Konteks | Inventaris organisasi, 2 peran: `admin` dan `peminjam` |
| Q2 | Organisasi | UKM / himpunan mahasiswa |
| Q3 | Alur | Pengajuan wajib disetujui admin |
| Q4 | Model stok | Per stok (barang unik cukup stok = 1) |
| Q5 | Aturan pinjam | Maksimal 14 hari, tanpa denda, tanpa batas jumlah per orang selain stok tersedia |
| Q6 | Offline | Baca semua data, CRUD barang (admin), ajukan/batalkan pengajuan → offline lewat antrean. Setujui/tolak/pengembalian → online-only |
| Q7 | Konflik stok | Admin menolak manual; pengajuan yang melebihi stok diberi chip "Stok kurang"; penolakan menyertakan alasan |
| Q8 | Login | Hanya akun Supabase; sesi tersimpan memungkinkan buka aplikasi saat offline; tidak ada akun lokal SQLite |
| Q9 | Foto | 1 foto per barang + 1 foto kondisi saat pengembalian |
| Q10 | GPS | Lokasi pemakaian saat pengajuan + halaman peta barang yang sedang dipinjam; lokasi simpan barang berupa teks |
| Q11 | Notifikasi | FCM untuk kejadian (via Database Webhook + Edge Function), notifikasi lokal terjadwal untuk pengingat jatuh tempo; tanpa `pg_cron` |
| Q12 | Menu | Bottom navigation 4 tab + options menu ⋮ berisi 5 item |
| Q13 | Identitas | `uas_ammar_ayyis`, `com.unpam.sipeh02.savi`, "Savi", seed color terracotta `#B4553A` dengan netral hangat |
| Q14 | Ekspor | Tidak ada di versi UAS (pengembangan berikutnya) |
| Q15 | Kelas | Online → laporan PDF & bukti pendukung harus berdiri sendiri tanpa demo langsung |

## 3. Tujuan & Indikator Keberhasilan

| Tujuan | Indikator keberhasilan |
| :--- | :--- |
| Memenuhi seluruh 6 kriteria penugasan UAS | Setiap kriteria punya fitur dan bukti di laporan (Bagian 4 & 19) |
| Stok inventaris selalu akurat | Stok hanya berubah lewat fungsi server; tidak pernah minus walau ada pengajuan offline bersamaan |
| Tetap bisa dipakai tanpa internet | Katalog, detail, riwayat terbuka offline; tambah/ubah/hapus barang dan pengajuan masuk antrean lalu tersinkron |
| Dosen bisa menilai tanpa demo langsung | Laporan PDF berisi screenshot lengkap per kriteria, APK siap instal, dan akun demo |
| APK rilis stabil | `flutter analyze` bersih, `flutter test` lulus, APK terpasang dan berjalan di HP tanpa crash |

## 4. Pemetaan Kriteria UAS → Fitur

| No | Kriteria UAS (poin) | Implementasi di Savi | Bukti di laporan |
| :--- | :--- | :--- | :--- |
| 1 | Rancangan (mockup/prototype/wireframe) dengan arsitektur MVVM (20) | Wireframe seluruh layar + diagram arsitektur MVVM + diagram sinkronisasi & notifikasi (Bagian 9–12) | Gambar wireframe/mockup, diagram MVVM |
| 2 | Integrasi API (login, registrasi, transaksi) (20) | Supabase Auth (register/login/logout), PostgREST (CRUD barang & peminjaman), RPC (setujui, tolak, kembalikan), Storage (foto), Edge Function (FCM) | Screenshot login/register + tabel & fungsi di dashboard Supabase |
| 3 | Option Menu minimal 5 menu (20) | Bottom nav: Beranda, Barang, Peminjaman, Profil. Options menu ⋮: Peta Lokasi, Pengaturan, Status Sinkron, Tentang, Logout. Plus Detail Barang | Screenshot setiap menu + options menu terbuka |
| 4 | Image, Camera, GPS, Toast/SnackBar, Alert Dialog, FCM (20) | Foto barang & foto kondisi (kamera/galeri), GPS lokasi pemakaian + peta OpenStreetMap, SnackBar, AlertDialog konfirmasi, push FCM + pengingat lokal (Bagian 14) | Screenshot tiap fitur + notifikasi di status bar |
| 5 | CRUD dengan SQLite + API, simpan data & file (20) | CRUD barang & peminjaman di SQLite (lokal) dan Supabase (cloud); foto di penyimpanan HP + Supabase Storage (Bagian 7–8) | Screenshot create/read/update/delete + isi tabel SQLite & Supabase + file di Storage |
| 6 | Build `.apk` + icon aplikasi, terinstal di HP (20) | Adaptive icon Savi via `flutter_launcher_icons`, signed release APK (Bagian 17) | Screenshot proses build, icon di launcher HP, info aplikasi |

Pemetaan ke **rubrik penilaian**: konsep proyek & akun pengguna (Bagian 5, 7, 9), UI & widget (Bagian 11–12), button/list view/alert/gambar/icon (Bagian 12, 14), tampilan dinamis & CRUD (Bagian 6–8), release `.apk` (Bagian 17).

## 5. Ruang Lingkup

**Termasuk (versi UAS)**
- Registrasi, login, logout, dan profil pengguna (Supabase Auth).
- Dua peran: `admin` dan `peminjam`.
- CRUD barang (admin): nama, kategori, deskripsi, stok, kondisi, lokasi simpan, foto.
- Pengajuan pinjam dengan lokasi pemakaian (GPS/peta), persetujuan/penolakan beralasan, pencatatan pengembalian dengan foto kondisi, dan riwayat.
- Dashboard ringkasan per peran.
- Peta barang yang sedang dipinjam.
- Mode semi-offline dengan antrean sinkronisasi (*outbox*).
- Notifikasi FCM dan pengingat lokal jatuh tempo.
- Pengaturan, halaman status sinkronisasi, halaman tentang.

**Tidak termasuk (Pengembangan Berikutnya)**
- Ekspor/cetak riwayat ke PDF/Excel.
- Scan QR/barcode barang.
- Denda dan pembayaran.
- Multi-organisasi dalam satu aplikasi.
- Foto profil (avatar memakai inisial nama).
- Chat, versi iOS/web, publikasi ke Play Store.

## 6. Kebutuhan Fungsional

### 6.1 Peran & Kategori
| Peran | Siapa | Bisa apa |
| :--- | :--- | :--- |
| **Admin** | Pengurus inventaris UKM | Semua fitur peminjam + CRUD barang, setujui/tolak pengajuan, catat pengembalian, lihat semua peminjaman & peta semua pinjaman aktif |
| **Peminjam** | Anggota UKM | Lihat katalog, ajukan & batalkan pengajuan, lihat peminjaman miliknya & peta pinjamannya |

Akun baru otomatis `peminjam`. Role `admin` diatur manual lewat Table Editor Supabase.

Kategori barang (enum teks): `elektronik`, `perlengkapan_acara`, `olahraga`, `sekretariat`, `lainnya`.

### 6.2 Autentikasi & Profil
| ID | Kebutuhan | Online | Offline |
| :--- | :--- | :---: | :---: |
| FR-01 | Registrasi: nama, NIM/no. anggota, email, password (min. 6 karakter) dengan validasi form | ✅ | ❌ SnackBar "Registrasi butuh koneksi internet" |
| FR-02 | Login email + password; profil (nama, NIM, role) di-*cache* ke SharedPreferences | ✅ | ❌ untuk login pertama |
| FR-03 | Buka aplikasi dengan sesi tersimpan tanpa login ulang, termasuk saat offline | ✅ | ✅ |
| FR-04 | Logout lewat options menu dengan AlertDialog; jika antrean sinkron belum kosong, dialog memperingatkan bahwa perubahan akan hilang | ✅ | ⚠️ diizinkan dengan peringatan |
| FR-05 | Profil: avatar inisial, nama, NIM, email, role, statistik (sedang dipinjam, total pinjaman); edit nama & NIM | ✅ | ✅ (edit masuk antrean) |

### 6.3 Barang
| ID | Kebutuhan | Online | Offline |
| :--- | :--- | :---: | :---: |
| FR-10 | Daftar barang (ListView) dengan foto, nama, kategori, stok `tersedia / total`; `SearchBar` dan `FilterChip` kategori; tanda ikon awan untuk data yang belum tersinkron | ✅ | ✅ dari cache |
| FR-11 | Detail barang: foto besar, deskripsi, kondisi, lokasi simpan, stok, dan riwayat peminjaman barang tersebut | ✅ | ✅ |
| FR-12 | Admin tambah barang (form + foto dari kamera/galeri) | ✅ | ✅ antrean |
| FR-13 | Admin ubah barang. Mengubah `stok_total` tidak mengirim `stok_tersedia`; server menyesuaikannya (Bagian 7.4) | ✅ | ✅ antrean |
| FR-14 | Admin hapus barang (soft delete) dengan AlertDialog; ditolak jika ada peminjaman `menunggu`/`dipinjam` | ✅ | ✅ antrean (divalidasi server saat sinkron) |
| FR-15 | Pull-to-refresh memicu sinkronisasi | ✅ | ❌ SnackBar "Kamu sedang offline" |

### 6.4 Peminjaman
Status: `menunggu` → `dipinjam` → `dikembalikan`, atau `menunggu` → `ditolak` / `dibatalkan`. Status `terlambat` adalah turunan (status `dipinjam` dan hari ini > `tanggal_jatuh_tempo`), tidak disimpan di database.

| ID | Kebutuhan | Online | Offline |
| :--- | :--- | :---: | :---: |
| FR-20 | Peminjam ajukan pinjam: jumlah (1 ≤ jumlah ≤ stok tersedia), tanggal pinjam (≥ hari ini), tanggal jatuh tempo (≤ tanggal pinjam + 14 hari, via `showDatePicker`), keperluan, lokasi pemakaian | ✅ | ✅ antrean, label "Menunggu sinkron" |
| FR-21 | Lokasi pemakaian: tombol "Gunakan lokasi saya" (GPS) atau geser pin di peta; alamat diisi otomatis dari Nominatim jika online, atau diketik manual | ✅ | ✅ (GPS jalan, alamat & tile peta tidak) |
| FR-22 | Peminjam batalkan pengajuan selama `menunggu` (AlertDialog) | ✅ | ✅ antrean |
| FR-23 | Admin setujui pengajuan lewat RPC; jika stok kurang, SnackBar merah "Stok tidak cukup" | ✅ | ❌ tombol memberi pesan "Butuh koneksi internet" |
| FR-24 | Daftar pengajuan admin menampilkan chip **Stok kurang** bila `jumlah > stok_tersedia` | ✅ | ✅ (berdasarkan cache) |
| FR-25 | Admin tolak pengajuan dengan AlertDialog berisi kolom alasan (opsional) | ✅ | ❌ |
| FR-26 | Admin catat pengembalian: foto kondisi (kamera), kondisi akhir (`baik`/`rusak_ringan`/`rusak_berat`), catatan | ✅ | ❌ |
| FR-27 | Daftar peminjaman dengan `SegmentedButton`: Menunggu / Aktif / Riwayat; chip status berwarna + ikon; admin melihat semua, peminjam hanya miliknya | ✅ | ✅ |
| FR-28 | Detail peminjaman: timeline status, peta mini lokasi pemakaian, foto kondisi, alasan tolak | ✅ | ✅ |

### 6.5 Dashboard, Peta & Menu Lain
| ID | Kebutuhan |
| :--- | :--- |
| FR-30 | Dashboard admin: kartu Total barang, Pengajuan menunggu, Sedang dipinjam, Terlambat; daftar "Perlu tindakan" (pengajuan menunggu, pinjaman terlambat) |
| FR-31 | Dashboard peminjam: kartu Pinjaman aktif, Menunggu persetujuan, Jatuh tempo terdekat; daftar pinjamanku |
| FR-32 | Banner offline di bawah AppBar saat tidak ada koneksi + jumlah perubahan yang menunggu sinkron |
| FR-33 | Peta Lokasi: marker semua peminjaman `dipinjam` (admin) atau milik sendiri (peminjam); marker merah untuk terlambat; tap marker → detail. Offline: tampil daftar koordinat sebagai pengganti peta |
| FR-34 | Pengaturan: tema (sistem/terang/gelap), aktif/nonaktif pengingat, jam pengingat (default 08.00), sinkron sekarang, hapus cache foto |
| FR-35 | Status Sinkron: waktu sinkron terakhir, daftar antrean (entitas, operasi, percobaan, error), tombol "Coba lagi" dan "Buang perubahan" (AlertDialog) |
| FR-36 | Tentang: versi aplikasi, nama & NIM pembuat, atribusi OpenStreetMap |

## 7. Strategi Semi-Offline

### 7.1 Prinsip
1. **SQLite adalah sumber tampilan.** View hanya membaca dari SQLite lewat ViewModel, sehingga UI sama cepatnya saat online maupun offline.
2. **Supabase adalah sumber kebenaran.** Setelah perubahan lokal terkirim, data server yang berlaku.
3. **Tulis lokal dulu, kirim kemudian (*outbox*).** Setiap perubahan ditulis ke tabel data dan `sync_queue` dalam satu transaksi SQLite.
4. **UUID dibuat di HP** (paket `uuid`, v4) dan menjadi primary key di Supabase. Kolom `id INTEGER` tetap ada sebagai PK lokal sesuai style guide.
5. **Stok hanya diubah server.** Aplikasi tidak pernah mengirim nilai `stok_tersedia`.

### 7.2 Matriks Offline
| Aksi | Offline? | Perilaku |
| :--- | :---: | :--- |
| Lihat katalog, detail, peminjaman, dashboard | ✅ | Dari cache + label "Terakhir sinkron: …" |
| Tambah/ubah/hapus barang (admin) | ✅ | Antrean, ikon `cloud_upload` pada item |
| Ajukan / batalkan pengajuan | ✅ | Antrean, label "Menunggu sinkron" |
| Ambil foto, ambil koordinat GPS | ✅ | Foto disimpan di folder dokumen aplikasi |
| Alamat dari koordinat, tile peta | ❌ | Koordinat tetap tampil; alamat bisa diketik manual |
| Setujui / tolak / catat pengembalian | ❌ | Pesan "Butuh koneksi internet" |
| Login pertama, registrasi | ❌ | Pesan error yang jelas |
| Pengingat jatuh tempo | ✅ | Notifikasi lokal terjadwal |

### 7.3 Alur Sinkronisasi
```mermaid
sequenceDiagram
    participant V as View
    participant VM as ViewModel
    participant S as BarangService
    participant DB as SQLite
    participant SY as SyncService
    participant SB as Supabase
    V->>VM: simpanBarang()
    VM->>S: tambah(barang)
    S->>DB: INSERT barang + INSERT sync_queue (1 transaksi)
    S-->>VM: berhasil (sync_status = pending)
    VM-->>V: SnackBar "Barang disimpan, akan disinkron"
    SY->>DB: ambil antrean (FIFO)
    SY->>SB: upload foto ke Storage (jika ada)
    SY->>SB: insert / update via PostgREST
    SB-->>SY: OK / ditolak
    SY->>DB: hapus antrean + sync_status = synced (atau failed + error)
    SY->>SB: pull perubahan (updated_at > lastSyncAt)
    SY->>DB: upsert ke SQLite (lewati baris pending)
    SY->>VM: notifikasi data berubah → UI diperbarui
```

**Pemicu**: aplikasi dibuka, koneksi kembali (`connectivity_plus` + uji panggilan ringan ke Supabase), pull-to-refresh, setelah setiap penulisan lokal, tombol "Sinkron sekarang".

**Aturan push**
- Antrean diproses berurutan (FIFO); foto diunggah sebelum barisnya.
- `insert` dikirim sebagai upsert dengan `ignoreDuplicates` agar aman diulang bila respons sebelumnya hilang.
- `update` mengirim **hanya kolom yang berubah** dengan filter `id`, bukan seluruh baris, supaya tidak menimpa perubahan admin di server.
- `delete` dikirim sebagai update `deleted_at = now()`.
- Beberapa update untuk entitas yang sama digabung sebelum dikirim.
- Gagal jaringan → dicoba lagi dengan jeda 5 detik, 30 detik, 2 menit (maks. 5 percobaan otomatis).
- Ditolak server (RLS, stok, validasi) → `sync_status = failed`, SnackBar merah, dan muncul di halaman Status Sinkron. Contoh: peminjam membatalkan pengajuan saat offline, tetapi admin sudah menyetujuinya. RLS menolak update karena status bukan lagi `menunggu`, lalu *pull* menampilkan status `dipinjam` yang benar.

**Aturan pull**
- `select` baris dengan `updated_at > lastSyncAt` (disimpan di SharedPreferences), lalu upsert ke SQLite.
- Baris lokal yang masih `pending` tidak ditimpa; baris itu diperbarui setelah push-nya berhasil.
- Baris dengan `deleted_at` terisi ditandai `is_deleted = 1` di lokal.
- Setelah pull, `NotificationService` menyesuaikan jadwal pengingat lokal (Bagian 14).

### 7.4 Penjagaan Stok
- `stok_tersedia` hanya berubah lewat RPC `setujui_peminjaman` (−jumlah) dan `kembalikan_peminjaman` (+jumlah), keduanya memakai `select ... for update` pada baris barang.
- Saat admin mengubah `stok_total`, trigger server menyesuaikan `stok_tersedia` sebesar selisihnya, dan menolak perubahan jika `stok_total` baru lebih kecil dari jumlah yang sedang dipinjam.
- Pengajuan tidak mengurangi stok, sehingga dua pengajuan offline untuk barang terakhir tidak membuat stok minus. Admin hanya bisa menyetujui satu, lalu menolak yang lain (Q7).
- Di HP, `stok_tersedia` hanya diperbarui dari hasil pull.

## 8. Model Data

### 8.1 SQLite (`savi.db`)
Kolom `snake_case`, boolean `INTEGER` 0/1, tanggal teks ISO-8601 (UTC untuk timestamp, `YYYY-MM-DD` untuk tanggal).

```sql
CREATE TABLE barang (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uuid TEXT NOT NULL UNIQUE,
  nama TEXT NOT NULL,
  kategori TEXT NOT NULL,            -- elektronik | perlengkapan_acara | olahraga | sekretariat | lainnya
  deskripsi TEXT,
  stok_total INTEGER NOT NULL,
  stok_tersedia INTEGER NOT NULL,    -- hanya diisi dari server
  kondisi TEXT NOT NULL,             -- baik | rusak_ringan | rusak_berat
  lokasi_simpan TEXT,                -- contoh: "Sekretariat, lemari B"
  foto_local_path TEXT,
  foto_url TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  is_deleted INTEGER NOT NULL DEFAULT 0,
  sync_status TEXT NOT NULL DEFAULT 'synced'   -- synced | pending | failed
);

CREATE TABLE peminjaman (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uuid TEXT NOT NULL UNIQUE,
  barang_uuid TEXT NOT NULL,
  peminjam_id TEXT NOT NULL,         -- auth.users.id
  peminjam_nama TEXT NOT NULL,       -- denormalisasi agar tampil offline
  jumlah INTEGER NOT NULL,
  tanggal_pinjam TEXT NOT NULL,
  tanggal_jatuh_tempo TEXT NOT NULL,
  tanggal_kembali TEXT,
  status TEXT NOT NULL,              -- menunggu | dipinjam | dikembalikan | ditolak | dibatalkan
  keperluan TEXT,
  alasan_tolak TEXT,
  latitude REAL,                     -- lokasi pemakaian
  longitude REAL,
  alamat_pemakaian TEXT,
  kondisi_kembali TEXT,
  catatan_kembali TEXT,
  foto_kondisi_local_path TEXT,
  foto_kondisi_url TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  is_deleted INTEGER NOT NULL DEFAULT 0,
  sync_status TEXT NOT NULL DEFAULT 'synced'
);

CREATE TABLE sync_queue (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  entity TEXT NOT NULL,              -- barang | peminjaman | profile
  entity_uuid TEXT NOT NULL,
  operation TEXT NOT NULL,           -- insert | update | delete
  payload TEXT NOT NULL,             -- JSON kolom yang berubah
  attempt_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at TEXT NOT NULL
);

CREATE INDEX idx_peminjaman_barang ON peminjaman(barang_uuid);
CREATE INDEX idx_peminjaman_status ON peminjaman(status);
CREATE INDEX idx_sync_queue_entity ON sync_queue(entity, entity_uuid);
```

**SharedPreferences**: `isLoggedIn`, `userId`, `email`, `nama`, `nim`, `role`, `lastSyncAt`, `themeMode`, `reminderEnabled`, `reminderHour`.

### 8.2 Supabase (PostgreSQL)
```sql
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nama text not null,
  nim text,
  role text not null default 'peminjam' check (role in ('admin','peminjam')),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table barang (
  id uuid primary key,
  nama text not null,
  kategori text not null
    check (kategori in ('elektronik','perlengkapan_acara','olahraga','sekretariat','lainnya')),
  deskripsi text,
  stok_total int not null check (stok_total >= 0),
  stok_tersedia int not null check (stok_tersedia >= 0 and stok_tersedia <= stok_total),
  kondisi text not null check (kondisi in ('baik','rusak_ringan','rusak_berat')),
  lokasi_simpan text,
  foto_url text,
  created_by uuid references profiles(id),
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  deleted_at timestamptz
);

create table peminjaman (
  id uuid primary key,
  barang_id uuid not null references barang(id),
  peminjam_id uuid not null references profiles(id),
  jumlah int not null check (jumlah > 0),
  tanggal_pinjam date not null,
  tanggal_jatuh_tempo date not null,
  tanggal_kembali timestamptz,
  status text not null default 'menunggu'
    check (status in ('menunggu','dipinjam','dikembalikan','ditolak','dibatalkan')),
  keperluan text,
  alasan_tolak text,
  latitude double precision,
  longitude double precision,
  alamat_pemakaian text,
  kondisi_kembali text,
  catatan_kembali text,
  foto_kondisi_url text,
  diproses_oleh uuid references profiles(id),
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  deleted_at timestamptz,
  check (tanggal_jatuh_tempo >= tanggal_pinjam
         and tanggal_jatuh_tempo <= tanggal_pinjam + 14)
);

create table device_tokens (
  token text primary key,
  user_id uuid not null references profiles(id) on delete cascade,
  updated_at timestamptz default now()
);
```

**Fungsi & trigger**
| Nama | Jenis | Fungsi |
| :--- | :--- | :--- |
| `set_updated_at` | trigger | Server mengisi `updated_at` di setiap tabel |
| `handle_new_user` | trigger `auth.users` | Membuat baris `profiles` dari metadata registrasi (nama, NIM) |
| `is_admin()` | function `security definer` | Dipakai kebijakan RLS |
| `sesuaikan_stok_total` | trigger `barang` | Menyesuaikan `stok_tersedia` saat `stok_total` berubah; menolak jika di bawah jumlah dipinjam |
| `cegah_hapus_barang_aktif` | trigger `barang` | Menolak `deleted_at` jika ada peminjaman `menunggu`/`dipinjam` |
| `setujui_peminjaman(p_id)` | RPC | Cek admin, status `menunggu`, stok cukup → `dipinjam`, kurangi stok |
| `tolak_peminjaman(p_id, p_alasan)` | RPC | Cek admin, status `menunggu` → `ditolak` + alasan |
| `kembalikan_peminjaman(p_id, p_kondisi, p_catatan, p_foto_url)` | RPC | Cek admin, status `dipinjam` → `dikembalikan`, tambah stok, isi `tanggal_kembali` |

**Row Level Security**
| Tabel | Select | Insert | Update | Delete |
| :--- | :--- | :--- | :--- | :--- |
| `profiles` | semua user login | via trigger | pemilik (kecuali `role`) | — |
| `barang` | semua user login | admin | admin (stok lewat trigger) | — (soft delete) |
| `peminjaman` | pemilik atau admin | peminjam untuk dirinya, status `menunggu` | peminjam: ke `dibatalkan` hanya jika masih `menunggu`; perubahan admin lewat RPC | — |
| `device_tokens` | pemilik | pemilik | pemilik | pemilik |

**Storage**: bucket privat `foto-barang` (tulis: admin) dan `foto-kondisi` (tulis: admin), baca untuk user login, path `{uuid}.jpg`. Foto ditampilkan lewat *signed URL* atau unduhan terautentikasi lalu di-*cache* ke folder lokal.

## 9. Arsitektur (MVVM)

Mengikuti style guide: MVVM bawaan Flutter (`ChangeNotifier` + `ListenableBuilder`), tanpa Bloc/Riverpod/GetX. Login dan Register cukup `StatefulWidget` + `setState()`.

```mermaid
flowchart TB
  subgraph View["View · lib/views, lib/auth"]
    P[Pages & Widgets<br/>ListenableBuilder]
  end
  subgraph VM["ViewModel · lib/viewmodels"]
    VMs[*ViewModel extends ChangeNotifier<br/>_safeNotify · isLoading · errorMessage]
  end
  subgraph Svc["Service · lib/services"]
    BS[BarangService / PeminjamanService]
    SS[SyncService]
    AS[AuthService]
    NS[NotificationService]
    LS[LocationService / MediaService]
    CS[ConnectivityService]
  end
  subgraph Data["Sumber data"]
    DB[(SQLite · DbHelper)]
    RB[SaviRemoteBackend<br/>interface]
    SBI[SupabaseRemoteBackend]
    FCM[Firebase Messaging<br/>+ Local Notifications]
  end
  P -->|aksi user| VMs
  VMs -->|state| P
  VMs --> BS & AS & NS & LS
  BS --> DB
  BS -->|aksi online-only| RB
  SS --> DB
  SS --> RB
  CS --> SS
  RB -.implementasi.- SBI
  SBI --> SUPA[(Supabase)]
  NS --> FCM
```

**Aturan lapisan**
- View tidak pernah memanggil `DbHelper` atau Supabase langsung.
- ViewModel menerima dependensi lewat constructor opsional (`BarangService? service`) agar bisa diuji dengan *fake*; memakai `_isDisposed` + `_safeNotify()`; membatalkan semua `StreamSubscription`/`Timer` di `dispose()`.
- Service berupa singleton (`static final instance`). Akses jaringan dipisah ke interface `SaviRemoteBackend` dengan implementasi `SupabaseRemoteBackend`, sehingga `SyncService` dapat diuji dengan `FakeRemoteBackend`.
- Model immutable: field `final`, `int? id`, `toMap()`/`fromMap()` untuk SQLite, `toRemoteMap()`/`fromRemoteMap()` untuk Supabase, `copyWith()`.
- Setelah `await`, View selalu cek `if (!mounted) return;` sebelum `Navigator`/`ScaffoldMessenger`.

Contoh model:
```dart
class BarangModel {
  final int? id;
  final String uuid;
  final String nama;
  final String kategori;
  final String? deskripsi;
  final int stokTotal;
  final int stokTersedia;
  final String kondisi;
  final String? lokasiSimpan;
  final String? fotoLocalPath;
  final String? fotoUrl;
  final DateTime updatedAt;
  final bool isDeleted;
  final String syncStatus;

  const BarangModel({
    this.id,
    required this.uuid,
    required this.nama,
    required this.kategori,
    this.deskripsi,
    required this.stokTotal,
    required this.stokTersedia,
    required this.kondisi,
    this.lokasiSimpan,
    this.fotoLocalPath,
    this.fotoUrl,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = 'pending',
  });

  // Konversi dari BarangModel ke Map untuk query INSERT / UPDATE SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uuid': uuid,
      'nama': nama,
      'kategori': kategori,
      'deskripsi': deskripsi,
      'stok_total': stokTotal,
      'stok_tersedia': stokTersedia,
      'kondisi': kondisi,
      'lokasi_simpan': lokasiSimpan,
      'foto_local_path': fotoLocalPath,
      'foto_url': fotoUrl,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'is_deleted': isDeleted ? 1 : 0,
      'sync_status': syncStatus,
    };
  }

  // Parsing hasil query SQLite menjadi BarangModel
  factory BarangModel.fromMap(Map<String, dynamic> map) {
    return BarangModel(
      id: map['id'] as int?,
      uuid: map['uuid'] as String,
      nama: map['nama'] as String,
      kategori: map['kategori'] as String,
      deskripsi: map['deskripsi'] as String?,
      stokTotal: map['stok_total'] as int,
      stokTersedia: map['stok_tersedia'] as int,
      kondisi: map['kondisi'] as String,
      lokasiSimpan: map['lokasi_simpan'] as String?,
      fotoLocalPath: map['foto_local_path'] as String?,
      fotoUrl: map['foto_url'] as String?,
      updatedAt: DateTime.parse(map['updated_at'] as String),
      isDeleted: (map['is_deleted'] as int) == 1,
      syncStatus: map['sync_status'] as String,
    );
  }

  // Data untuk Supabase: stok_tersedia sengaja tidak dikirim (dikelola server)
  Map<String, dynamic> toRemoteMap() {
    return {
      'id': uuid,
      'nama': nama,
      'kategori': kategori,
      'deskripsi': deskripsi,
      'stok_total': stokTotal,
      'kondisi': kondisi,
      'lokasi_simpan': lokasiSimpan,
      'foto_url': fotoUrl,
    };
  }

  // copyWith() dan fromRemoteMap() mengikuti pola yang sama
}
```

## 10. Struktur Folder

```text
lib/
├── main.dart                     # Init Firebase, Supabase, DbHelper, NotificationService → cek sesi → runApp
├── navbar.dart                   # AppBar + options menu ⋮, BottomNavigationBar + IndexedStack, banner offline
├── auth/
│   ├── login.dart
│   └── register.dart
├── theme/
│   └── savi_design_system.dart   # Token warna, spasi, radius, tipografi, warna status
├── helpers/
│   ├── db_helper.dart            # Singleton SQLite + migrasi aman
│   └── format_helper.dart        # Tanggal Indonesia, sisa hari, label status
├── models/
│   ├── barang_model.dart
│   ├── peminjaman_model.dart
│   ├── profile_model.dart
│   └── sync_task_model.dart
├── services/
│   ├── auth_service.dart
│   ├── barang_service.dart
│   ├── peminjaman_service.dart
│   ├── sync_service.dart
│   ├── connectivity_service.dart
│   ├── notification_service.dart # FCM + pengingat lokal
│   ├── location_service.dart     # geolocator + Nominatim
│   ├── media_service.dart        # image_picker + simpan file lokal
│   └── backends/
│       ├── savi_remote_backend.dart     # interface
│       └── supabase_remote_backend.dart # implementasi Supabase
├── viewmodels/
│   ├── dashboard_viewmodel.dart
│   ├── barang_list_viewmodel.dart
│   ├── barang_form_viewmodel.dart
│   ├── peminjaman_viewmodel.dart
│   ├── peminjaman_form_viewmodel.dart
│   ├── peta_viewmodel.dart
│   ├── profile_viewmodel.dart
│   ├── settings_viewmodel.dart
│   └── sync_status_viewmodel.dart
├── widgets/
│   ├── barang_card.dart
│   ├── status_chip.dart
│   ├── stok_kurang_chip.dart
│   ├── offline_banner.dart
│   ├── sync_badge.dart
│   ├── summary_card.dart
│   ├── empty_state.dart
│   ├── confirm_dialog.dart
│   ├── alasan_tolak_dialog.dart
│   ├── foto_picker_sheet.dart    # ModalBottomSheet kamera/galeri
│   └── osm_attribution_badge.dart
└── views/
    ├── dashboard_page.dart
    ├── barang_list_page.dart
    ├── barang_detail_page.dart
    ├── barang_form_page.dart
    ├── peminjaman_list_page.dart
    ├── peminjaman_form_page.dart
    ├── peminjaman_detail_page.dart
    ├── pengembalian_form_page.dart
    ├── pilih_lokasi_page.dart
    ├── peta_lokasi_page.dart
    ├── profile_page.dart
    ├── settings_page.dart
    ├── sync_status_page.dart
    └── about_page.dart
.github/
└── workflows/release.yml        # Build & rilis APK/AAB bertanda tangan (Bagian 17.1)
supabase/
├── migrations/                   # Skema, RLS, trigger, RPC, storage policy
└── functions/kirim-notifikasi/   # Edge Function pengirim FCM
test/
└── uas_*_test.dart
```

## 11. Desain UI & Design System

**`SaviDesignSystem`**
| Token | Nilai |
| :--- | :--- |
| Seed color | Terracotta `#B4553A` → `ColorScheme.fromSeed(seedColor: ..., useMaterial3: true)` (varian bawaan `tonalSpot` agar warna kalem) |
| Canvas / surface | `#FAF7F5` / `#FFFFFF` |
| Border | 1px `#EAE2DD`, tanpa bayangan berat |
| Radius | 12 (kartu), 20 (tombol pil), 8 (chip) |
| Status `menunggu` | Amber, ikon `schedule` |
| Status `dipinjam` | Biru, ikon `inventory_2` |
| Status `dikembalikan` | Hijau, ikon `check_circle` |
| Status `terlambat` / `ditolak` | `colorScheme.error` (merah tua, berbeda dari terracotta), ikon `warning` / `cancel` |
| Status `dibatalkan` | Abu hangat, ikon `block` |
| Angka dinamis | `FontFeature.tabularFigures()` untuk stok, sisa hari, koordinat |
| Mode gelap | Didukung lewat `ColorScheme.fromSeed(brightness: Brightness.dark)` dan token netral gelap |

Status tidak pernah ditandai dengan warna saja; selalu warna + ikon + teks. Transparansi memakai `withValues(alpha: ...)`.

**Daftar layar**: Splash/cek sesi, Login, Register, Dashboard (admin & peminjam), Daftar Barang, Detail Barang, Form Barang, Form Pengajuan, Pilih Lokasi, Daftar Peminjaman, Detail Peminjaman, Form Pengembalian, Peta Lokasi, Profil, Pengaturan, Status Sinkron, Tentang.

**Wireframe kasar** (versi final dibuat di Figma atau kertas untuk laporan):
```text
Dashboard (admin)                      Detail Barang
┌──────────────────────────────┐       ┌──────────────────────────────┐
│ Savi                     ⋮   │       │ ←  Proyektor Epson     ✎  🗑  │
│ ⚠ Offline · 2 menunggu sinkron│       │ ┌──────────────────────────┐ │
│ Halo, Ammar                  │       │ │          [ FOTO ]        │ │
│ ┌──────┐┌──────┐┌──────┐┌────┐│       │ └──────────────────────────┘ │
│ │  24  ││   3  ││   5  ││  1 ││       │ Elektronik · Kondisi baik    │
│ │Barang││Menung││Dipinj││Tlmb││       │ Stok tersedia        3 / 4   │
│ └──────┘└──────┘└──────┘└────┘│       │ Disimpan: Sekretariat, lmr B │
│ Perlu tindakan               │       │ Riwayat peminjaman        ▸  │
│ • Andi – HT ×2  [Stok kurang]│       │                              │
│ • Sinta – Kamera  terlambat  │       │      [  Ajukan pinjam  ]     │
├──────────────────────────────┤       └──────────────────────────────┘
│ Beranda  Barang  Pinjam Profil│
└──────────────────────────────┘

Options menu ⋮                         Form Pengajuan
┌───────────────────┐                  ┌──────────────────────────────┐
│ Peta lokasi       │                  │ ←  Ajukan pinjam             │
│ Pengaturan        │                  │ Jumlah          [ − 1 + ]    │
│ Status sinkron    │                  │ Tanggal pinjam  [12/12/2026] │
│ Tentang           │                  │ Jatuh tempo     [19/12/2026] │
│ Logout            │                  │ Keperluan       [__________] │
└───────────────────┘                  │ Lokasi pemakaian             │
                                       │ [📍 Gunakan lokasi saya]     │
                                       │ ┌──────────────────────────┐ │
                                       │ │      [ peta + pin ]      │ │
                                       │ └──────────────────────────┘ │
                                       │       [  Kirim pengajuan  ]  │
                                       └──────────────────────────────┘
```

## 12. Navigasi & Menu  [UAS-3]

| Menu | Letak | Admin | Peminjam |
| :--- | :--- | :--- | :--- |
| Beranda | Bottom nav | Ringkasan & perlu tindakan | Pinjamanku & jatuh tempo |
| Barang | Bottom nav | Daftar + FAB "Tambah barang" | Daftar + tombol "Ajukan pinjam" di detail |
| Peminjaman | Bottom nav | Semua pengajuan & pinjaman | Milik sendiri |
| Profil | Bottom nav | Profil & statistik | Profil & statistik |
| Peta Lokasi | Options menu ⋮ | Semua pinjaman aktif | Pinjaman aktif sendiri |
| Pengaturan | Options menu ⋮ | Sama | Sama |
| Status Sinkron | Options menu ⋮ | Sama | Sama |
| Tentang | Options menu ⋮ | Sama | Sama |
| Logout | Options menu ⋮ | AlertDialog konfirmasi | AlertDialog konfirmasi |
| Detail Barang | Halaman turunan | + tombol ubah/hapus | + tombol ajukan |

- Bottom nav memakai `IndexedStack` agar state tiap tab tidak ter-reset; susunan tab sama untuk kedua role.
- Options menu memakai `PopupMenuButton` di AppBar dan berisi tepat 5 item, sehingga memenuhi kriteria walau "Option Menu" ditafsirkan secara harfiah.
- Navigasi memakai `MaterialPageRoute` langsung; logout memakai `pushAndRemoveUntil` ke `LoginPage`.
- Tap notifikasi membuka Detail Peminjaman terkait.

## 13. Kontrak API

| Kebutuhan | Endpoint / metode Supabase | Dipanggil oleh |
| :--- | :--- | :--- |
| Registrasi | `auth.signUp(email, password, data: {nama, nim})` | `AuthService.register()` |
| Login / logout | `auth.signInWithPassword()`, `auth.signOut()` | `AuthService` |
| Profil | `from('profiles').select().eq('id', uid)` / `update()` | `AuthService`, `SyncService` |
| Pull data | `from('barang' / 'peminjaman').select().gt('updated_at', lastSyncAt)` | `SyncService.pull()` |
| Push insert | `from(...).upsert(row, ignoreDuplicates: true)` | `SyncService.push()` |
| Push update/delete | `from(...).update(kolomBerubah).eq('id', uuid)` | `SyncService.push()` |
| Setujui / tolak / kembalikan | `rpc('setujui_peminjaman')`, `rpc('tolak_peminjaman')`, `rpc('kembalikan_peminjaman')` | `PeminjamanService` (online-only) |
| Upload foto | `storage.from('foto-barang' / 'foto-kondisi').upload(path, file)` | `SyncService`, `PeminjamanService` |
| Token FCM | `from('device_tokens').upsert({token, user_id})` | `NotificationService` |
| Kirim push | Database Webhook `peminjaman` (insert/update) → Edge Function `kirim-notifikasi` → FCM HTTP v1 | Server |
| Alamat dari koordinat | Nominatim `reverse` lewat `http` (header `User-Agent: Savi/1.0`) | `LocationService` |

**Konfigurasi rahasia**: `SUPABASE_URL` dan `SUPABASE_ANON_KEY` dibaca dari `--dart-define-from-file=env.json` (di `.gitignore`, contoh di `env.example.json`). Anon key memang dirancang untuk aplikasi klien dan dilindungi RLS. Kunci `service_role` dan akun layanan Firebase **hanya** disimpan di *secrets* Edge Function.

## 14. Multimedia & Fitur Pendukung  [UAS-4]

| Fitur | Paket | Penggunaan di Savi |
| :--- | :--- | :--- |
| **Image** | `Image.file` / `Image.network` | Foto barang di kartu & detail (file lokal didahulukan), foto kondisi di detail peminjaman, icon aplikasi, ilustrasi empty state |
| **Camera** | `image_picker` (`imageQuality: 70`, `maxWidth: 1280`) | Foto barang (kamera/galeri via ModalBottomSheet); foto kondisi saat pengembalian (kamera) |
| **GPS** | `geolocator` + `flutter_map` + `latlong2` | Lokasi pemakaian saat pengajuan; halaman Peta Lokasi; badge atribusi OSM di `Stack` |
| **Toast/SnackBar** | `ScaffoldMessenger` | Hijau = berhasil, merah = gagal/ditolak server, netral = info offline/antrean |
| **Alert Dialog** | `showDialog` + `AlertDialog` | Hapus barang, batalkan pengajuan, tolak dengan alasan, logout, buang perubahan gagal, penjelasan izin ditolak |
| **FCM** | `firebase_core`, `firebase_messaging` | Push antar pengguna untuk kejadian peminjaman (tabel di bawah) |
| **Notifikasi lokal** | `flutter_local_notifications` + `timezone` | Menampilkan FCM saat aplikasi di *foreground*; pengingat jatuh tempo terjadwal |

**Event FCM** (dikirim Edge Function `kirim-notifikasi`)
| Pemicu | Penerima | Isi |
| :--- | :--- | :--- |
| Insert pengajuan `menunggu` | Semua admin | "Pengajuan baru dari Andi: HT ×2" |
| Status → `dipinjam` | Peminjam | "Pengajuan HT ×2 disetujui. Jatuh tempo 19 Des." |
| Status → `ditolak` | Peminjam | "Pengajuan HT ditolak: stok sedang dipakai acara." |
| Status → `dikembalikan` | Peminjam | "Pengembalian HT tercatat. Terima kasih!" |

Pengajuan yang dibuat offline baru memicu notifikasi ke admin setelah tersinkron.

**Pengingat lokal**
- Setelah *pull*, untuk setiap peminjaman milik user dengan status `dipinjam`, `NotificationService` menjadwalkan pengingat **H-1 pukul 08.00** (jam bisa diubah di Pengaturan) dan **H+1 pukul 08.00** ("Terlambat 1 hari").
- ID notifikasi diturunkan dari `uuid` peminjaman; jadwal dibatalkan bila status berubah atau pengingat dimatikan.
- Memakai mode jadwal *inexact* (`AndroidScheduleMode.inexactAllowWhileIdle`) sehingga tidak perlu izin *exact alarm*; jadwal dipulihkan setelah HP restart sesuai konfigurasi receiver plugin.

**Alur FCM**
```mermaid
sequenceDiagram
    participant P as HP Peminjam
    participant SB as Supabase DB
    participant EF as Edge Function
    participant F as FCM
    participant A as HP Admin
    P->>SB: insert peminjaman (menunggu) saat sinkron
    SB->>EF: Database Webhook
    EF->>SB: ambil token semua admin
    EF->>F: kirim pesan (HTTP v1)
    F-->>A: "Pengajuan baru dari Andi"
    A->>SB: rpc setujui_peminjaman
    SB->>EF: Database Webhook (status berubah)
    EF->>F: kirim ke token peminjam
    F-->>P: "Pengajuan disetujui"
    P->>P: pull → jadwalkan pengingat H-1 & H+1
```

**Izin Android**: `INTERNET`, `ACCESS_NETWORK_STATE`, `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS` (Android 13+), `RECEIVE_BOOT_COMPLETED`. Izin diminta saat fitur pertama kali dipakai; penolakan dijelaskan lewat AlertDialog dengan tombol menuju pengaturan aplikasi.

## 15. Kebutuhan Non-Fungsional

| Aspek | Target |
| :--- | :--- |
| Performa | Daftar barang tampil dari cache < 1 detik; foto dikompres ±300 KB |
| Keandalan | Antrean tetap ada walau aplikasi ditutup saat offline; stok tidak pernah minus |
| Keamanan | RLS aktif di semua tabel; bucket Storage privat; query SQLite pakai `whereArgs`; `key.properties`, `*.jks`, `env.json` di `.gitignore` |
| Kualitas kode | `flutter analyze` → `No issues found!`; komentar Bahasa Indonesia; `if (!mounted) return;` setelah `await`; semua controller di-`dispose()` |
| Aksesibilitas | Target sentuh ≥ 48dp; status = warna + ikon + teks; `tooltip`/`Semantics` pada tombol ikon |
| Bahasa | Teks UI, error, dan notifikasi dalam Bahasa Indonesia yang sopan dan jelas |
| Kompatibilitas | Android 7.0 (API 24) ke atas, `targetSdk = 36` |

## 16. Dependensi (`pubspec.yaml`)

`dependencies`: `supabase_flutter`, `http`, `sqflite`, `path`, `path_provider`, `shared_preferences`, `connectivity_plus`, `uuid`, `image_picker`, `geolocator`, `flutter_map`, `latlong2`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, `timezone`, `intl`.

`dev_dependencies`: `flutter_test`, `flutter_lints`, `flutter_launcher_icons`, `sqflite_common_ffi`.

Gunakan versi stabil terbaru saat mulai mengerjakan, lalu kunci lewat `pubspec.lock`.

## 17. Build & Release  [UAS-6]

- `android/app/build.gradle.kts`: `namespace` dan `applicationId = "com.unpam.sipeh02.savi"`, `compileSdk = 36`, `targetSdk = 36`, JVM 17, `isCoreLibraryDesugaringEnabled = true` (dibutuhkan `flutter_local_notifications`).
- Label aplikasi di `AndroidManifest.xml`: `android:label="Savi"`.
- Signing release membaca `android/key.properties` dengan fallback aman; keystore tidak di-commit dan tidak ikut zip.
- Icon: logo Savi (kotak/kardus inventaris bergaya sederhana, terracotta di atas krem) via `flutter_launcher_icons` di `dev_dependencies`, dengan `adaptive_icon_background` + `adaptive_icon_foreground`, lalu `dart run flutter_launcher_icons`.
- `google-services.json` di `android/app/`.
- Build: `flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json`.
- Uji di HP fisik: instal APK → login admin & peminjam (dua perangkat atau HP + emulator) → mode pesawat → buat data → online lagi → cek data di Supabase → cek notifikasi.
- GitHub Actions dipakai untuk build release otomatis (Bagian 17.1). Build lokal tetap bisa dilakukan untuk pengujian.

### 17.1 Release Otomatis dengan GitHub Actions

**Tujuan**: setiap kali tag versi (contoh `v1.0.0`) di-push, GitHub Actions menjalankan `flutter analyze` dan `flutter test`, membangun **APK dan AAB bertanda tangan**, memverifikasi tanda tangannya, lalu melampirkannya ke halaman **GitHub Release**. Workflow juga bisa dijalankan manual dari tab Actions (`workflow_dispatch`) untuk build uji; hasilnya tersedia sebagai *artifact* tanpa membuat Release.

File: `.github/workflows/release.yml` (disediakan terpisah sebagai `release.yml`).

```mermaid
flowchart LR
  T[git push tag v1.0.0] --> C[Checkout + Java 17 + Flutter stable]
  C --> V[Tentukan versi<br/>tag → build-name<br/>run number → build-number]
  V --> G[pub get → analyze → test]
  G -->|gagal| X[Berhenti, tidak ada rilis]
  G --> S[Cek 7 secrets<br/>buat keystore, key.properties,<br/>env.json, google-services.json]
  S --> B[Build APK + AAB<br/>--obfuscate --split-debug-info]
  B --> K[Verifikasi tanda tangan<br/>apksigner, tolak debug key]
  K --> A[Upload artifact<br/>APK, AAB, debug symbols, SHA256]
  A --> R[GitHub Release<br/>Savi-vX.Y.Z.apk/.aab]
  R --> H[Hapus file rahasia<br/>if: always]
```

**Repository Secrets** (Settings → Secrets and variables → Actions → *New repository secret*)

| Secret | Isi | Asal |
| :--- | :--- | :--- |
| `KEYSTORE_BASE64` | Isi file `upload-keystore.jks` dalam base64 | Style guide |
| `KEYSTORE_PASSWORD` | Password keystore | Style guide |
| `KEY_PASSWORD` | Password key | Style guide |
| `KEY_ALIAS` | Alias key, contoh `upload` | Style guide |
| `SUPABASE_URL` | URL project Supabase | Tambahan Savi (`env.json`) |
| `SUPABASE_ANON_KEY` | Anon key Supabase | Tambahan Savi (`env.json`) |
| `GOOGLE_SERVICES_JSON_BASE64` | Isi `android/app/google-services.json` dalam base64 | Tambahan Savi (FCM) |

**Langkah persiapan (sekali saja)**
1. Buat keystore release di folder `android/app/`:
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. **Simpan cadangan** keystore dan password-nya di tempat aman (misalnya Google Drive pribadi, bukan folder project). Keystore yang hilang berarti APK versi berikutnya tidak bisa dipasang sebagai pembaruan di atas versi lama.
3. Ubah file menjadi base64 lalu salin ke secret:
   ```powershell
   # Windows PowerShell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("google-services.json")) | Set-Clipboard
   ```
   ```bash
   # Linux / macOS
   base64 -w 0 upload-keystore.jks      # macOS: base64 -i upload-keystore.jks
   ```
4. Isi ketujuh secrets di GitHub. Workflow langsung gagal dengan pesan jelas jika ada yang kosong.
5. Pastikan `.gitignore` (root dan `android/`) memuat:
   ```gitignore
   android/key.properties
   *.jks
   *.keystore
   env.json
   android/app/google-services.json
   ```
6. Konfigurasi signing di `android/app/build.gradle.kts` dengan fallback aman bila `key.properties` tidak ada:
   ```kotlin
   import java.io.FileInputStream
   import java.util.Properties

   // Baca key.properties jika tersedia (dibuat otomatis oleh GitHub Actions)
   val keystoreProperties = Properties()
   val keystorePropertiesFile = rootProject.file("key.properties")
   if (keystorePropertiesFile.exists()) {
       keystoreProperties.load(FileInputStream(keystorePropertiesFile))
   }

   android {
       // ... namespace, compileSdk = 36, defaultConfig, dll.

       signingConfigs {
           create("release") {
               if (keystorePropertiesFile.exists()) {
                   keyAlias = keystoreProperties["keyAlias"] as String
                   keyPassword = keystoreProperties["keyPassword"] as String
                   storeFile = file(keystoreProperties["storeFile"] as String)
                   storePassword = keystoreProperties["storePassword"] as String
               }
           }
       }

       buildTypes {
           release {
               // Fallback ke debug key hanya untuk build lokal tanpa key.properties
               signingConfig = if (keystorePropertiesFile.exists()) {
                   signingConfigs.getByName("release")
               } else {
                   signingConfigs.getByName("debug")
               }
           }
       }
   }
   ```
   Langkah "Verifikasi tanda tangan APK" di workflow menolak APK yang ternyata masih memakai debug key, jadi fallback ini tidak akan lolos ke rilis.

**Cara merilis**
```bash
git tag v1.0.0
git push origin v1.0.0
```
Pantau prosesnya di tab **Actions**. Setelah hijau, unduh `Savi-v1.0.0.apk` dari halaman **Releases**.

**Aturan versi**
- `build-name` diambil dari tag (`v1.0.0` → `1.0.0`); format tag wajib `vMAJOR.MINOR.PATCH`.
- `build-number` (`versionCode`) memakai `github.run_number`, sehingga selalu naik dan APK baru bisa dipasang di atas versi lama.
- APK debug dari laptop dan APK release dari CI memakai tanda tangan berbeda. Saat berpindah sumber, uninstall dulu versi lama di HP.

**Isi artifact & Release**
| File | Artifact | Release | Keterangan |
| :--- | :---: | :---: | :--- |
| `Savi-vX.Y.Z.apk` | ✅ | ✅ | Diinstal di HP & dikumpulkan ke Drive |
| `Savi-vX.Y.Z.aab` | ✅ | ✅ | Format Play Store (sesuai style guide, tidak wajib untuk UAS) |
| `Savi-vX.Y.Z-debug-symbols.zip` | ✅ | ❌ | Untuk membaca stack trace dari build yang di-*obfuscate* |
| `SHA256SUMS.txt` | ✅ | ✅ | Checksum untuk memastikan file tidak rusak |

**Catatan**
- Versi *action* (`actions/checkout@v4`, `subosito/flutter-action@v2`, dll.) adalah versi mayor saat PRD ditulis; periksa versi terbaru di GitHub Marketplace sebelum dipakai.
- Repository private memiliki kuota menit GitHub Actions gratis per bulan; satu kali rilis Savi hanya memakai sebagian kecil kuota itu.
- Ambil screenshot tab Actions (run hijau) dan halaman Release untuk bukti [UAS-6] di laporan.

## 18. Rencana Pengujian

| Jenis | Cakupan | File |
| :--- | :--- | :--- |
| Unit test ViewModel | Validasi form barang & pengajuan (jumlah, rentang 14 hari), status terlambat, sisa hari, chip stok kurang, state loading/error | `test/uas_barang_viewmodel_test.dart`, `test/uas_peminjaman_viewmodel_test.dart` |
| Unit test sinkronisasi | Antrean tersimpan offline, urutan push, penggabungan update, payload hanya kolom berubah, beda penanganan error jaringan vs ditolak server, pull tidak menimpa baris pending | `test/uas_sync_service_test.dart` (`FakeRemoteBackend` + `sqflite_common_ffi`) |
| Unit test pengingat | Jadwal H-1/H+1 dibuat & dibatalkan sesuai status | `test/uas_notification_scheduler_test.dart` |
| Widget test | Render login, validasi form kosong, navigasi tab, options menu berisi 5 item, banner offline, AlertDialog hapus | `test/uas_navigation_widget_test.dart` |
| Uji manual | Kamera, GPS, peta, FCM (foreground/background/terminated), pengingat lokal, APK release | Checklist di laporan |

Gerbang sebelum build final: `flutter analyze` bersih dan `flutter test` lulus 100%.

## 19. Pengumpulan (Kelas Online)

Karena tidak ada pengecekan langsung, laporan dan berkas pendukung harus bisa membuktikan setiap fitur tanpa dosen perlu bertanya.

### 19.1 Berkas yang dikumpulkan
1. **Laporan PDF** di E-Learning bagian UAS, nama file `UAS_<Kelas>_<Kel>_<NIM>_Ammar Ayyis.pdf`.
2. **Link Google Drive** (akses "siapa saja yang memiliki link") berisi:
   - `uas_ammar_ayyis.zip`: source code **tanpa** `build/`, `.dart_tool/`, `android/.gradle/`, `key.properties`, `*.jks`, `env.json`; **dengan** folder `supabase/`, `env.example.json`, dan `README.md` (cara setup & menjalankan).
   - `Savi-vX.Y.Z.apk` hasil GitHub Release (di luar zip agar mudah diunduh). Link halaman GitHub Release boleh dicantumkan di laporan sebagai alternatif unduhan.
   - `demo_savi.mp4`, video demo 3–5 menit (opsional, sangat disarankan).
3. **Akun demo** ditulis di laporan dan README: satu akun admin dan satu akun peminjam, berisi data contoh inventaris UKM.

### 19.2 Struktur laporan PDF
1. Cover & identitas.
2. Deskripsi tema + bukti persetujuan tema dari dosen.
3. Rancangan: wireframe/mockup semua layar, diagram arsitektur MVVM, diagram sinkronisasi & notifikasi [UAS-1].
4. Tahapan pembuatan UI: screenshot setiap tahap (kosong → layout → widget → data nyata) beserta keterangan.
5. Bukti per kriteria UAS sesuai checklist di bawah.
6. Potongan source code penting beserta penjelasan alurnya (pengganti penjelasan lisan).
7. Hasil akhir di HP + link Drive + akun demo.

### 19.3 Checklist screenshot
| Kriteria | Screenshot wajib |
| :--- | :--- |
| UAS-1 | Wireframe semua layar, diagram MVVM, struktur folder di VS Code/Android Studio |
| UAS-2 | Halaman register & login (berhasil dan gagal), tabel `profiles`/`barang`/`peminjaman` di Supabase, daftar fungsi RPC, Edge Function |
| UAS-3 | Keempat tab, options menu ⋮ terbuka, kelima halaman di options menu, Detail Barang |
| UAS-4 | Ambil foto (kamera & galeri), foto tampil, izin lokasi, peta + pin, SnackBar hijau & merah, AlertDialog hapus/tolak/logout, notifikasi FCM di status bar (admin & peminjam), pengingat lokal |
| UAS-5 | Create, read, update, delete barang; pengajuan & pembatalan; isi tabel SQLite (via App Inspection → Database Inspector) dan tabel Supabase yang sama; file foto di Storage; alur offline: mode pesawat → banner offline → data tersimpan → online → tersinkron |
| UAS-6 | Konfigurasi `flutter_launcher_icons`, run GitHub Actions yang berhasil (semua langkah hijau), halaman GitHub Release berisi APK, icon Savi di launcher HP, layar info aplikasi |

### 19.4 Isi video demo (opsional)
Instal APK → login peminjam → ajukan pinjam saat mode pesawat → matikan mode pesawat dan tunjukkan sinkron → notifikasi masuk di HP admin → admin setujui → notifikasi masuk di HP peminjam → admin catat pengembalian dengan foto kondisi → tunjukkan data di Supabase.

## 20. Rencana Kerja

| Fase | Isi | Output |
| :--- | :--- | :--- |
| F0 | Ajukan tema Savi ke dosen + PRD v1.0 | Persetujuan tema |
| F1 | Wireframe/mockup + diagram MVVM | Rancangan [UAS-1] |
| F2 | Setup project & Firebase, `SaviDesignSystem`, Supabase (skema, RLS, trigger, RPC, storage), Auth | Login/register jalan [UAS-2] |
| F3 | `DbHelper`, model, CRUD barang lokal, navbar + options menu, semua halaman dasar | CRUD lokal & menu [UAS-3, UAS-5] |
| F4 | `SyncService`, upload foto, pengajuan & persetujuan, penjagaan stok | Sinkron jalan [UAS-2, UAS-5] |
| F5 | Kamera, GPS & peta, SnackBar, AlertDialog, FCM + Edge Function, pengingat lokal | Fitur multimedia [UAS-4] |
| F6 | Testing, polishing UI, icon, keystore + secrets + `release.yml`, rilis `v1.0.0` lewat GitHub Actions, uji di HP, data & akun demo | APK [UAS-6] |
| F7 | Laporan PDF, video demo, zip, upload | Pengumpulan |

Ambil screenshot **sambil mengerjakan** setiap fase, bukan di akhir, karena laporan meminta screenshot setiap tahapan pembuatan UI.

## 21. Risiko & Mitigasi

| Risiko | Mitigasi |
| :--- | :--- |
| Sinkronisasi terlalu rumit untuk waktu UAS | Aksi stok online-only; push hanya kolom berubah; kerjakan F3 (offline lokal) sampai stabil sebelum F4 |
| Stok tidak akurat | Stok hanya diubah RPC & trigger server dengan row lock; aplikasi tidak pernah mengirim `stok_tersedia` |
| FCM tidak muncul di HP tertentu (penghemat baterai) | Pengingat lokal tetap jalan; sertakan screenshot/video sebagai bukti |
| Dosen tidak bisa mencoba aplikasi | APK di Drive, akun demo, video demo |
| Proyek Supabase gratis di-*pause* karena tidak aktif | Buka aplikasi atau dashboard Supabase secara berkala sampai nilai keluar |
| Kunci rahasia ikut ter-zip | Cek isi zip sebelum upload; gunakan `env.example.json` |
| Keystore atau password hilang | Simpan cadangan di luar folder project; tanpa keystore yang sama, APK baru tidak bisa menimpa versi lama |
| Build GitHub Actions gagal menjelang tenggat | Lakukan rilis uji (`v0.1.0`) di awal F6; build lokal tetap tersedia sebagai cadangan |
| Tema belum disetujui dosen | Ajukan di F0 sebelum mulai coding; PRD ini bisa dilampirkan |

## 22. Pengembangan Berikutnya

Ekspor riwayat ke PDF/Excel, scan QR barang, foto profil, denda keterlambatan, dukungan beberapa organisasi, dan publikasi ke Play Store.

---

### Riwayat Revisi
| Versi | Tanggal | Perubahan |
| :--- | :--- | :--- |
| 0.1 | 10 Desember 2026 | Draft awal dari soal UAS + coding style guide |
| 1.1 | 10 Desember 2026 | Tambah Bagian 17.1: release otomatis APK/AAB lewat GitHub Actions (7 secrets, signing `build.gradle.kts`, verifikasi tanda tangan, aturan versi); update checklist UAS-6, rencana kerja, dan risiko |
| 1.0 | 10 Desember 2026 | Hasil grill-me Q1–Q15: identitas Savi & warna terracotta; konteks UKM; GPS dipindah ke lokasi pemakaian + halaman Peta; tambah `alasan_tolak`, chip "Stok kurang", RPC tolak; penjagaan stok (stok tidak dikirim klien, trigger `stok_total`); push hanya kolom berubah; FCM via webhook + pengingat lokal, tanpa `pg_cron`; options menu 5 item; hapus avatar & tabel `users` lokal; bagian pengumpulan untuk kelas online |
