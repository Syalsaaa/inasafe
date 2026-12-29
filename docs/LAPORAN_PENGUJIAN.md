# Laporan Audit & Pengujian InaSafe v6.1

Dokumen ini mencatat secara **jujur** apa yang benar-benar diverifikasi selama audit kode dan apa yang **WAJIB diverifikasi oleh pengguna** di lingkungan lokal karena lingkungan audit tidak memiliki Flutter SDK, Dart SDK, maupun Node.js.

---

## 1. Yang Benar-Benar Dijalankan di Lingkungan Audit (Python 3.10)

| Pemeriksaan | Status | Keterangan |
|---|---|---|
| Uji idempotensi `frontend/tools/patch_android.py` (2x eksekusi beruntun) | **LULUS** | Diverifikasi pada mock `AndroidManifest.xml`, `src/debug/AndroidManifest.xml`, `build.gradle.kts` (Kotlin DSL), dan `build.gradle` (Groovy). |
| Audit statis pola kode Dart (`withOpacity`, `WillPopScope`, `MaterialStateProperty`, kebocoran `service_role` pada kode aktif) | **LULUS** | Seluruh file `.dart` di `frontend/lib/` dan `frontend/test/` bebas dari pola API lama tersebut dan bebas dari penggunaan `service_role` di kode aktif. |
| Konsistensi `DropdownButtonFormField` | **DIPERBAIKI** | `lib/screens/report_screen.dart` diselaraskan memakai `value:` agar kompatibel mulai Flutter 3.27+. |
| Konsolidasi skema SQL `database/01_schema_complete.sql` | **DIPERBAIKI** | Duplikasi migrasi `002`/`003` dibersihkan, `is_admin_level()` + RLS `users` & `emergency_facilities` ditambahkan, skema v5 dipindah ke `database/legacy_v5/`. |
| Validasi integritas arsip ZIP | **LULUS** | `zipfile.testzip()` mengembalikan `None` (0 file rusak). |

---

## 2. PERLU DIVERIFIKASI PENGGUNA (Belum Dijalankan di Lingkungan Audit)

Lingkungan audit tidak memiliki runtime `flutter`, `dart`, `node`, maupun instance PostgreSQL/Supabase aktif. Jalankan perintah berikut di komputermu dan cocokkan hasilnya:

### A. Verifikasi Backend Node.js
```bash
cd backend
npm install
npm test
```
**Hasil yang diharapkan:** Seluruh 4 grup tes di `backend/test/api.test.js` lulus (`GET /api/health` & `/health`, `POST /api/auth/login`, alur laporan `menunggu -> terverifikasi`, dan otorisasi `warga` vs `petugas` vs `admin`).

### B. Verifikasi Penolakan Start Produksi Tanpa `JWT_SECRET` Aman
```bash
cd backend
NODE_ENV=production JWT_SECRET=pendek node src/server.js
```
**Hasil yang diharapkan:** Server keluar dengan kode error (non-zero) dan pesan `KEAMANAN: Di NODE_ENV=production, JWT_SECRET wajib diisi...`.

### C. Verifikasi Dependensi, Analisis & Tes Frontend Flutter
```bash
cd frontend
# Jalankan setup.ps1 (Windows) atau ./setup.sh (Linux/macOS) terlebih dahulu
flutter pub outdated
flutter analyze
flutter test
```
**Hasil yang diharapkan:**
- `flutter pub get` sukses. *(Jika ada paket bertanda `PERLU DIVERIFIKASI` di `pubspec.yaml` yang tidak cocok dengan versi Flutter lokalmu, sesuaikan versinya berdasarkan `flutter pub outdated`.)*
- `flutter analyze` bebas error (0 errors).
- `flutter test` menjalankan seluruh berkas tes termasuk 3 file tes baru:
  - `test/local_db_service_test.dart`
  - `test/api_client_test.dart`
  - `test/admin_models_test.dart`

### D. Verifikasi Skema Supabase (Bila Memakai Mode C)
1. Jalankan `database/01_schema_complete.sql` di Supabase SQL Editor -> tidak ada syntax/policy error.
2. Jalankan `database/02_seed_indonesia.sql` dua kali berturut-turut -> berhasil tanpa data duplikat.
3. Jalankan `database/04_migrate_v5_to_v6.sql` pada DB v5 lama -> berhasil idempoten.

### E. Verifikasi End-to-End di Emulator / HP Android
1. Jalankan backend (`npm start`), jalankan Flutter dengan `--dart-define=API_BASE_URL=http://10.0.2.2:4000`.
2. Buka **Pengaturan & Tentang → Cek Koneksi Server** -> tampil status hijau dengan latensi (ms).
3. Uji GPS, kirim laporan, verifikasi laporan lewat akun `admin@inasafe.id`, dan uji notifikasi gempa.
