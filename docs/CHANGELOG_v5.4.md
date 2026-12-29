# InaSafe v5.4 — Perbaikan Tombol "Izinkan Lokasi" & Deteksi Izin Otomatis

## Perbaikan Utama
1. **Deteksi Jelas Jika `AndroidManifest.xml` Belum Punya Izin Lokasi (`lib/services/location_service.dart`, `lib/services/location_controller.dart`):**
   - Tidak lagi menelan `PermissionDefinitionsNotFoundException` secara diam-diam.
   - Bila izin `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` lupa dipasang di `android/app/src/main/AndroidManifest.xml`, aplikasi langsung menampilkan pesan yang jelas di kartu lokasi & SnackBar.
2. **Tombol "Izinkan Lokasi" Dijamin Merespons di Semua HP Android (`lib/widgets/location_widgets.dart`):**
   - Menambahkan deteksi `dialogSuppressed` (<350ms langsung kembali `denied`): jika Android/OEM menahan pop-up izin, menekan "Izinkan lokasi" otomatis langsung membuka **Pengaturan Aplikasi HP** agar pengguna tinggal menyalakan izin Lokasi.
   - Setelah izin aktif dan pengguna kembali ke InaSafe, lokasi langsung terdeteksi otomatis tanpa perlu menekan tombol lagi.
