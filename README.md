# InaSafe v6.2 Frontend (Flutter — Ready for Android Studio)

Folder `android/`, `web/`, `.metadata`, izin lengkap `AndroidManifest.xml` (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SEND_SMS`), `debug/AndroidManifest.xml` (`usesCleartextTraffic="true"` debug-only), Kotlin DSL Gradle (`desugar_jdk_libs:2.1.4`, Java 17, `id.inasafe.app`), ikon launcher, dan splash screen Android 12+ **sudah langsung disertakan**.

Panduan lengkap fullstack (termasuk backend Node.js, Supabase, dan 10 kasus Troubleshooting) tersedia di **[`../README.md`](../README.md)**.

## Cara Membuka di Android Studio

1. Ekstrak ZIP, lalu buka tepat folder **`inasafe_v6/frontend`** lewat **File → Open...** di Android Studio.
2. Di **Terminal** Android Studio (path berakhiran `...\inasafe_v6\frontend`), jalankan sekali untuk melengkapi biner `gradlew`/`gradle-wrapper.jar` + `flutter pub get`:
   - Windows: `powershell -ExecutionPolicy Bypass -File .\setup.ps1`
   - Linux / macOS: `chmod +x setup.sh && ./setup.sh`
3. Pilih emulator / HP Android, lalu klik **Run ▶**:
   - Mode Database Lokal (langsung jalan tanpa server): `flutter run`
   - Mode Backend REST API (Emulator): `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000`
   - Mode Backend REST API (HP Fisik Wi-Fi LAN): `flutter run --dart-define=API_BASE_URL=http://IP_LAPTOP:4000`
   - Mode Supabase Cloud (gunakan `ANON_KEY`, JANGAN `service_role`): `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

## Akun Bawaan (Mode Lokal & REST API)

- Super Admin: `admin@inasafe.id` / `admin123`
- Petugas BPBD: `petugas@inasafe.id` / `petugas123`
- Warga: `warga@inasafe.id` / `warga123`

## Dokumen Terkait

- Catatan rilis v6.2: [`docs/CHANGELOG_v6.2.md`](docs/CHANGELOG_v6.2.md)
- Panduan rilis & keystore Android: [`docs/RILIS_ANDROID.md`](docs/RILIS_ANDROID.md)
- Status audit & pengujian jujur: [`docs/LAPORAN_PENGUJIAN.md`](docs/LAPORAN_PENGUJIAN.md)
- Skema Supabase v6.1 (satu-satunya sumber): [`../database/01_schema_complete.sql`](../database/01_schema_complete.sql)
