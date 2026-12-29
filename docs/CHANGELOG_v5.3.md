# InaSafe v5.3 — Lokasi Asli Perangkat (Responsif, Anti-Macet, Tanpa Tebakan IP)

## Perbaikan Utama
1. **Lokasi Asli HP Saja (`lib/services/location_service.dart`):**
   - Menghapus total cadangan IP internet (`ipwho.is`, `geojs.io`, `ipapi.co`) sehingga lokasi tidak lagi nyasar ke Jakarta.
   - Menggunakan Fused Location Android (GPS + Wi-Fi + menara seluler) dengan urutan `high` -> `medium` -> `getLastKnownPosition()` -> Android `LocationManager`, semuanya dengan timeout ketat dan `try/catch`.
2. **Otomatis Terdeteksi Saat Lokasi HP Dinyalakan (`lib/services/location_controller.dart`, `lib/screens/main_shell.dart`):**
   - Menambahkan `watchServiceStatus()` (`Geolocator.getServiceStatusStream()`): begitu toggle **Lokasi** di HP dinyalakan, posisi asli langsung masuk otomatis.
   - Menghapus cache lama `loc_last` dari versi sebelumnya (jika sempat menyimpan lokasi IP Jakarta).
   - Menjalankan reverse geocoding secara asinkron (`unawaited`) dan menambah `try/catch/finally` + timeout global agar loading tidak pernah mutar terus.
3. **Kartu Lokasi Bisa Dipencet Penuh & Anti Dead-Click (`lib/widgets/location_widgets.dart`, `lib/screens/condition_screen.dart`):**
   - Seluruh `LocationCard` dibungkus `Material` + `InkWell` agar bisa diketuk di mana saja.
   - Jika Lokasi HP mati -> langsung membuka Pengaturan Lokasi HP + panduan; jika izin ditolak permanen -> langsung membuka Pengaturan Aplikasi; jika belum ada izin -> langsung memunculkan izin sistem Android; jika lokasi sudah aktif -> membuka bottom sheet cepat (Perbarui Lokasi HP / Pengaturan Lokasi / Pilih di Peta).
