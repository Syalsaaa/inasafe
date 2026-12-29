#!/usr/bin/env bash
set -euo pipefail

# Skrip setup & pelengkap Gradle wrapper untuk InaSafe v6.3 Frontend (Linux / macOS)
# Folder android/, web/, manifest izin lokasi, desugaring, ikon & splash SUDAH disertakan.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "==> [1/4] Memeriksa prasyarat (flutter, dart)..."
command -v flutter >/dev/null 2>&1 || { echo "ERROR: flutter tidak ditemukan di PATH."; exit 1; }
command -v dart >/dev/null 2>&1 || { echo "ERROR: dart tidak ditemukan di PATH."; exit 1; }

if [ ! -f "android/gradlew" ] || [ ! -f "android/gradle/wrapper/gradle-wrapper.jar" ]; then
  echo "==> [2/4] Melengkapi biner Gradle wrapper (gradlew, gradle-wrapper.jar) tanpa menimpa AndroidManifest..."
  TMP_STUB="$(mktemp -d)"
  trap 'rm -rf "$TMP_STUB"' EXIT
  flutter create --project-name app --org id.inasafe --platforms=android "$TMP_STUB/stub" >/dev/null
  mkdir -p android/gradle/wrapper
  cp -f "$TMP_STUB/stub/android/gradlew" android/gradlew
  chmod +x android/gradlew
  [ -f "$TMP_STUB/stub/android/gradlew.bat" ] && cp -f "$TMP_STUB/stub/android/gradlew.bat" android/gradlew.bat
  [ -f "$TMP_STUB/stub/android/gradle/wrapper/gradle-wrapper.jar" ] && cp -f "$TMP_STUB/stub/android/gradle/wrapper/gradle-wrapper.jar" android/gradle/wrapper/gradle-wrapper.jar
  echo "    [OK] Gradle wrapper berhasil dilengkapi."
else
  echo "==> [2/4] Gradle wrapper sudah lengkap, dilewati."
fi

echo "==> [3/4] Mengunduh dependensi Flutter & membuat android/local.properties..."
flutter pub get

PY=""
if command -v python3 >/dev/null 2>&1; then
  PY="python3"
elif command -v python >/dev/null 2>&1; then
  PY="python"
fi
if [ -n "$PY" ] && [ -f "tools/patch_android.py" ]; then
  echo "==> [4/4] Memverifikasi patch AndroidManifest & Gradle desugaring (idempoten)..."
  "$PY" tools/patch_android.py
else
  echo "==> [4/4] Python tidak ditemukan; dilewati karena AndroidManifest & build.gradle.kts sudah di-patch di v6.2."
fi

echo ""
echo "SELESAI! Proyek siap dibuka & dijalankan di Android Studio:"
echo "  - Mode database lokal : flutter run"
echo "  - Mode REST API       : flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000"
echo "  - Analisis & uji unit : flutter analyze && flutter test"
