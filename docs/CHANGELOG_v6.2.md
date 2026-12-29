# Changelog InaSafe v6.2 (Ready for Android Studio)

Pembaruan dari **v6.1** agar folder **`inasafe_v6/frontend/`** langsung siap dibuka di Android Studio tanpa harus menambah izin `AndroidManifest.xml` manual:

- **Menyertakan folder `frontend/android/` (Kotlin DSL):**
  - `app/src/main/AndroidManifest.xml` sudah memuat izin `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SEND_SMS`, blok `<queries>` (`tel`, `sms`, `smsto`, `https`, `PROCESS_TEXT`), `android:label="InaSafe"`, `@mipmap/ic_launcher`, dan `@mipmap/ic_launcher_round` (tanpa `usesCleartextTraffic` agar rilis tetap HTTPS-only).
  - `app/src/debug/AndroidManifest.xml` sudah mengaktifkan `usesCleartextTraffic="true"` **khusus mode debug** untuk koneksi backend lokal (`http://10.0.2.2:4000` / IP LAN).
  - `app/src/profile/AndroidManifest.xml` sudah disertakan.
  - `app/build.gradle.kts`, `build.gradle.kts`, `settings.gradle.kts`, `gradle.properties`, `gradle/wrapper/gradle-wrapper.properties`, dan `MainActivity.kt` memakai `applicationId` / `namespace` `id.inasafe.app` (selaras dengan `appPackageName` di `lib/config.dart`), Java 17, `minSdk >= 23`, `multiDexEnabled = true`, serta Core Library Desugaring (`desugar_jdk_libs:2.1.4`).
  - Seluruh PNG **ikon launcher** (`ic_launcher.png`, `ic_launcher_round.png`, adaptive `ic_launcher_foreground.png` + `mipmap-anydpi-v26/`) untuk `mdpi`–`xxxhdpi` sudah dibuat dari `assets/icon/`.
  - Resource **splash screen** terang/gelap termasuk **Android 12+ (`values-v31/`, `values-night-v31/`)** dan density buckets `drawable-mdpi`–`drawable-xxxhdpi` sudah disertakan.
- **Menyertakan folder `frontend/web/` & `frontend/.metadata`:**
  - `index.html`, `manifest.json`, `favicon.png`, serta `icons/Icon-192.png`, `Icon-512.png`, `Icon-maskable-192.png`, `Icon-maskable-512.png`.
- **Memperbarui `setup.ps1` & `setup.sh`:**
  - Tidak lagi menjalankan `flutter create .` menimpa proyek; hanya membuat stub di folder sementara jika biner `gradlew`/`gradlew.bat`/`gradle-wrapper.jar` belum ada, lalu menjalankan `flutter pub get` dan verifikasi idempoten `tools/patch_android.py`.
- **Catatan kejujuran:** Biner `gradlew`, `gradlew.bat`, `gradle-wrapper.jar`, dan `android/local.properties` tidak dibundel karena lingkungan pengemasan tidak memiliki Flutter SDK / Java. Jalankan `setup.ps1` / `setup.sh` sekali (atau biarkan Flutter / Android Studio melengkapinya saat `flutter pub get` / build).
