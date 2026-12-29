# Panduan Setup & Rilis Android InaSafe v6.2

Mulai **v6.2**, folder `frontend/android/`, `frontend/web/`, `frontend/.metadata`, izin lengkap `AndroidManifest.xml`, konfigurasi Gradle Kotlin DSL (Java 17 + `desugar_jdk_libs:2.1.4`), ikon launcher (`mdpi`–`xxxhdpi` + adaptive + round), serta splash screen Android 12+ **sudah langsung disertakan di dalam ZIP**.

> **Catatan Kejujuran:** Karena lingkungan pengemasan tidak memiliki Flutter SDK / Java, file biner `android/gradlew`, `android/gradlew.bat`, `android/gradle/wrapper/gradle-wrapper.jar`, serta `android/local.properties` tidak dibundel. Jalankan `setup.ps1` (Windows) atau `./setup.sh` (Linux/macOS) sekali di `frontend/` untuk melengkapinya otomatis **tanpa menimpa** `AndroidManifest.xml`, `build.gradle.kts`, ikon, maupun splash screen.

---

## 1. Setup Otomatis Satu Perintah (Disarankan)

Masuk ke folder `frontend/` lalu jalankan skrip sesuai sistem operasi:

**Windows (PowerShell):**
```powershell
cd frontend
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

**Linux / macOS:**
```bash
cd frontend
chmod +x setup.sh
./setup.sh
```

Skrip di atas akan otomatis:
1. Menghapus `pubspec.lock` lama (jika ada).
2. Menjalankan `flutter create . --project-name inasafe --org id.inasafe --platforms=android,web`.
3. Menjalankan `flutter pub get`.
4. Menjalankan `python3 tools/patch_android.py` (idempoten — aman dijalankan berulang).
5. Menghasilkan ikon launcher dan splash screen (`flutter_launcher_icons` & `flutter_native_splash`).

---

## 2. Langkah Manual (Bila Ingin Menjalankan Satu per Satu)

### 2.1 Buat folder platform Android & Web
```bash
cd frontend
flutter create . --project-name inasafe --org id.inasafe --platforms=android,web
flutter pub get
```
> Catatan: `--org id.inasafe` + `--project-name inasafe` menghasilkan `applicationId` `id.inasafe.inasafe`. Jika ingin persis `id.inasafe.app` untuk rilis Play Store, ubah `applicationId` & `namespace` di `android/app/build.gradle(.kts)` lalu samakan `appPackageName` di `lib/config.dart`.

### 2.2 Terapkan patch Android Manifest & Desugaring
```bash
python3 tools/patch_android.py
```
Yang ditambahkan secara otomatis:
- **`android/app/src/main/AndroidManifest.xml`**:
  - Izin: `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SEND_SMS`.
  - Blok `<queries>` untuk `tel:`, `sms:`, `smsto:`, `https:`, dan `PROCESS_TEXT`.
  - Nama aplikasi `android:label="InaSafe"`.
  - **Tidak** menyalakan `usesCleartextTraffic` di manifest utama agar build rilis tetap aman (HTTPS-only).
- **`android/app/src/debug/AndroidManifest.xml`**:
  - Mengaktifkan `android:usesCleartextTraffic="true"` **khusus untuk build debug** agar aplikasi di emulator (`http://10.0.2.2:4000`) dan HP fisik (IP LAN laptop) bisa terhubung ke backend lokal tanpa error `Cleartext HTTP traffic not permitted`.

### 2.3 Konfigurasi Core Library Desugaring (Wajib untuk `flutter_local_notifications`)

`tools/patch_android.py` sudah menambal file Gradle secara otomatis. Jika ingin memeriksa atau menambal manual, gunakan blok berikut sesuai format file Gradle di proyekmu:

#### Opsi A — Format Kotlin DSL (`android/app/build.gradle.kts`, Flutter terbaru)
```kotlin
android {
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

#### Opsi B — Format Groovy (`android/app/build.gradle`, Flutter lebih lama)
```groovy
android {
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
        coreLibraryDesugaringEnabled true
    }

    kotlinOptions {
        jvmTarget = '17'
    }
}

dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'
}
```

### 2.4 Generate Ikon Aplikasi & Splash Screen
Pastikan berkas gambar di `assets/icon/` (`icon.png`, `icon_foreground.png`, `splash.png`) ada, lalu jalankan perintah persis ini:
```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

---

## 3. Penandatanganan Rilis (Signing) untuk APK / AppBundle

Buat keystore (simpan **di luar** folder proyek dan cadangkan):
```bash
keytool -genkey -v -keystore ~/inasafe-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias inasafe
```

Buat file `android/key.properties` (**JANGAN di-commit**):
```properties
storePassword=GANTI_PASSWORD_STORE
keyPassword=GANTI_PASSWORD_KEY
keyAlias=inasafe
storeFile=/path/lengkap/ke/inasafe-release.jks
```

Build rilis:
```bash
flutter analyze
flutter test
flutter build apk --release
# atau untuk Play Store:
flutter build appbundle --release
```
Hasil build:
- APK: `build/app/outputs/apk/release/app-release.apk`
- AAB: `build/app/outputs/bundle/release/app-release.aab`

> **Penting untuk Rilis Produksi:**
> - Jangan pernah menaruh `service_role` key Supabase di kode Flutter.
> - Gunakan HTTPS (`https://...`) pada `API_BASE_URL` produksi karena `usesCleartextTraffic="true"` hanya aktif di build debug.
> - Cantumkan keterangan di deskripsi toko bahwa InaSafe adalah proyek pembelajaran/pendamping kesiapsiagaan dan bukan sistem peringatan dini resmi BMKG/BNPB.
