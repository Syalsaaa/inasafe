# InaSafe v5.0 — Dokumentasi Teknis

## 1. Arsitektur
Flutter (Material 3) + Supabase opsional. Tanpa konfigurasi Supabase, aplikasi berjalan **mode lokal** (laporan di HP).

```
lib/
  config.dart            URL/anon key (dart-define), tanpa service-role key
  theme.dart             tema terang/gelap, palet navy/merah/oranye/teal
  models/                models.dart, profile.dart, family_plan.dart
  services/
    location_service.dart     akses Geolocator (izin, GPS, timeout, last-known, stream)
    location_controller.dart  SATU sumber lokasi (ChangeNotifier) + geocoding + simpan 1 lokasi terakhir
    geocoding_service.dart    Nominatim reverse geocoding (cache, 1 req/dtk, UA)
    facility_service.dart     Overpass (RS, puskesmas, klinik, damkar, BPBD, titik kumpul), cache, mirror
    nearby_facilities.dart    controller fasilitas terdekat (melebar 15 km bila perlu)
    weather_service.dart      Open-Meteo cuaca/udara + cache berlabel (12 jam)
    nowcast_service.dart      Peringatan Dini BMKG (CAP), filter wilayah
    remote_reports.dart       laporan ke Supabase, riwayat audit
    report_status_watcher.dart  polling status laporan (dalam aplikasi, bukan push)
    family_cloud.dart         cadangan opsional rencana keluarga
  widgets/  illustrations (CustomPainter), location/facility/map/report widgets, logo
  screens/  Beranda, Peta, Bencana, Cuaca, Profil, Darurat, Fasilitas, Lapor, Laporan Saya, Admin, Rencana Keluarga, dll.
```
State: `ChangeNotifier` singleton (`locationController`, `nearbyFacilities`, `alertRepo`, `quakeRepo`) + `ValueNotifier`.

## 2. Sistem lokasi
- Satu sumber: `locationController`. Semua modul (Beranda, Cuaca, Udara, Peringatan, Peta, Fasilitas, Lapor, Darurat) membaca dari sana; tidak ada kota bawaan.
- Alur: penjelasan izin → izin sistem → GPS (timeout 12 dtk) → fallback last-known → fallback lokasi tersimpan (diberi label "tersimpan") → lokasi rumah (opsional) → pilih kota manual.
- Update: stream hanya saat aplikasi aktif (dihentikan saat `paused`); data per-lokasi dimuat ulang bila bergeser ≥ 1 km (`moveEpoch`).
- Privasi: tanpa lokasi latar belakang; hanya SATU lokasi terakhir disimpan di HP (bukan riwayat); koordinat dikirim ke server **hanya** saat pengguna mengirim laporan; saklar lokasi di Profil; Lokasi saat ini ≠ Lokasi rumah (`home_location`, opsional, lokal).
- Pihak ketiga yang menerima koordinat: Nominatim (nama wilayah), Overpass (fasilitas), Open-Meteo (cuaca/udara), InaRISK (risiko).

## 3. Fasilitas darurat
Sumber OpenStreetMap (relawan) — **tidak** diverifikasi InaSafe (`verified=false`, UI menyebut ini). Urut jarak; tombol telepon hanya bila nomor valid (`dialable`); navigasi via Google Maps / `geo:`. Cache lokal; saat offline memakai cache dan diberi label.

## 4. Alur laporan
Pengguna kirim → `emergency_reports` status `menunggu` → Panel Admin → `terverifikasi` / `ditolak` (alasan wajib ≥ 5 karakter) → pengguna melihat di **Laporan Saya** (+ riwayat) dan mendapat pemberitahuan dalam aplikasi (polling 5 menit). Hanya `terverifikasi` tampil publik lewat view `public_reports` (tanpa user_id/nama pelapor).
Batasan jujur: verifikasi = tinjauan admin InaSafe; laporan **tidak** diteruskan otomatis ke BPBD/RS/instansi mana pun (tidak ada API resmi yang terintegrasi).

## 5. Alur admin
Role admin hanya diset lewat SQL (`update public.users set role='admin' ...`). Reviewer & waktu ditinjau diisi **server** (trigger dari `auth.uid()`/`now()`), bukan klien. Setiap perubahan status tercatat di `report_history`.

## 6. Database (migrasi 003, aditif)
| Tabel | Fungsi |
|---|---|
| users | profil; trigger mengunci role/email/id (hanya nama & telepon boleh diubah) |
| emergency_reports (+incident_at, extra_info, rejection_reason, reviewed_at) | laporan; FK ke users, disaster_types |
| report_history | audit: aksi, pelaku, status lama/baru, alasan; tanpa FK agar jejak hapus bertahan; hanya baca (pemilik/admin) |
| family_plans | cadangan opsional, PK (user_id, local_id), hanya pemilik, admin tidak punya akses |
| facility types | tipe `klinik` ditambahkan |
Pengaman: batas 5 laporan/jam/pengguna, waktu kejadian tidak boleh di masa depan, path foto harus diawali `auth.uid()`, bucket foto privat, view publik tanpa PII, kebijakan `locations_admin_read` dihapus.

## 7. RLS ringkas
- emergency_reports: insert oleh pengguna login (pemilik = auth.uid()); select = pemilik atau admin; update status hanya admin (trigger membatasi kolom); delete = pemilik selama menunggu.
- report_history: select pemilik/admin; tanpa insert/update/delete dari klien (hanya trigger security definer).
- family_plans: `user_id = auth.uid()` untuk semua operasi.
- storage `report-photos`: privat; akses via signed URL.

## 8. Setup Supabase
1. Buat project. 2. SQL Editor: DB baru → `database/schema.sql`; DB lama → `002` lalu `003_report_workflow_audit.sql`. 3. Isi `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` (anon key saja; **jangan** service-role). 4. Auth: atur Site URL/redirect untuk pemulihan kata sandi (tombol "Lupa kata sandi?" memicu email Supabase). 5. Jadikan admin lewat SQL.

## 9. Peta (bug blok persegi)
Penyebab **disimpulkan dari kode, belum direproduksi di perangkat**: tanpa batas zoom (overzoom tile → blok besar), rotasi aktif (grid tile miring), tile gagal tampil kosong tanpa pesan, seluruh `FlutterMap` dibangun ulang tiap progres InaRISK. Perbaikan: zoom 3–18, batas Indonesia, rotasi nonaktif, buffer tile + `errorTileCallback` (banner), hanya lapisan marker/lingkaran yang di-rebuild, atribusi OSM dipertahankan. Catatan: server tile OSM publik punya kebijakan penggunaan; untuk produksi besar gunakan penyedia tile berlangganan.

## 10. Keterbatasan
- Data fasilitas OSM tidak resmi; hasil bisa kosong/usang.
- Pemberitahuan status laporan hanya dalam aplikasi (polling), bukan push.
- Tidak ada integrasi resmi dengan BPBD/RS/pemerintah.
- Pencocokan peringatan BMKG ke wilayah berbasis teks; kosong ≠ aman.
- Nominatim publik dibatasi 1 req/dtk.
- Kode **belum dikompilasi/diuji** di lingkungan penyusun (tidak ada Flutter SDK).
