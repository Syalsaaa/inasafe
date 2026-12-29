# InaSafe v5.1 — Ringkasan Perbaikan Pra-Presentasi

## Perbaikan Frontend
1. **Logo Merah InaSafe**: `lib/widgets/ui.dart`, seluruh SVG di `assets/branding/`, dan ikon PNG di `assets/icon/` diperbarui memakai identitas perisai merah + pin putih + palang merah, sekaligus kompresi `icon.png` dari ~926 KB menjadi <30 KB.
2. **Perbaikan GPS Loading Terus**: `lib/services/location_service.dart` menerapkan timeout 6 detik + fallback `getLastKnownPosition()` + fallback akurasi rendah (Wi-Fi/BTS) 4 detik agar tidak menggantung di dalam ruangan.
3. **Urutan Kota A–Z & Pencarian**: `lib/screens/condition_screen.dart` mengurutkan daftar kota secara alfabetis (A–Z) lengkap dengan kolom pencarian instan.
4. **Transparansi Masa Berlaku Peringatan Cuaca**: Banner & detail peringatan CAP BMKG menampilkan status aktif/kedaluwarsa serta keterangan masa berlaku (2–6 jam).

## Perbaikan Backend & Database
1. **Verifikasi Anti-Hoaks Multi-Lapis**:
   - `lib/models/models.dart`: Menambahkan `isLiveCapture`, `confidenceScore`, `corroborationCount`, dan `effectiveConfidence`.
   - `lib/screens/admin_screen.dart`: Menampilkan badge **Skor Kepercayaan (0–100)**, status GPS, dan jumlah laporan sekitar di panel verifikasi admin.
2. **Migrasi SQL Baru (`database/migrations/004_anti_hoax_and_alerts.sql`)**:
   - Kolom `trust_score` pada `public.users`.
   - Kolom anti-hoaks & trigger otomatis hitung skor kepercayaan (`trg_emergency_reports_confidence`) serta update reputasi pelapor (`trg_update_reporter_trust`) pada `public.emergency_reports`.
   - Tabel `public.weather_alerts` dengan RLS, `issued_at`, `expires_at`, dan `fetched_at`.
3. **Data Demo (`database/seed_demo.sql`)**: Contoh fasilitas darurat & peringatan cuaca untuk uji presentasi.

## Cara Import & Build APK
1. Jalankan `flutter create --org id.inasafe --platforms android inasafe_app`
2. Ekstrak isi folder `inasafe/` dari ZIP ini dan timpa ke dalam `inasafe_app/`
3. Jalankan:
   ```bash
   python tools/patch_android.py
   flutter pub get
   dart run flutter_launcher_icons
   dart run flutter_native_splash:create
   flutter test
   flutter build apk --release
   ```
