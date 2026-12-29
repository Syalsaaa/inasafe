# Skrip setup & pelengkap Gradle wrapper untuk InaSafe v6.3 Frontend (Windows PowerShell)
# Folder android/, web/, manifest izin lokasi, desugaring, ikon & splash SUDAH disertakan.
$ErrorActionPreference = "Stop"

Set-Location -Path $PSScriptRoot

Write-Host "==> [1/4] Memeriksa prasyarat (flutter, dart)..." -ForegroundColor Cyan
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "ERROR: flutter tidak ditemukan di PATH. Pasang Flutter SDK terlebih dahulu."
}
if (-not (Get-Command dart -ErrorAction SilentlyContinue)) {
    throw "ERROR: dart tidak ditemukan di PATH."
}

$needWrapper = (-not (Test-Path "android\gradlew")) -or (-not (Test-Path "android\gradlew.bat")) -or (-not (Test-Path "android\gradle\wrapper\gradle-wrapper.jar"))
if ($needWrapper) {
    Write-Host "==> [2/4] Melengkapi biner Gradle wrapper tanpa menimpa AndroidManifest..." -ForegroundColor Cyan
    $tmpStub = Join-Path ([System.IO.Path]::GetTempPath()) ("inasafe_stub_" + [System.Guid]::NewGuid().ToString("N"))
    try {
        flutter create --project-name app --org id.inasafe --platforms=android $tmpStub | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "flutter create stub gagal." }
        New-Item -ItemType Directory -Force -Path "android\gradle\wrapper" | Out-Null
        Copy-Item -Force (Join-Path $tmpStub "android\gradlew") "android\gradlew"
        Copy-Item -Force (Join-Path $tmpStub "android\gradlew.bat") "android\gradlew.bat"
        $jarSrc = Join-Path $tmpStub "android\gradle\wrapper\gradle-wrapper.jar"
        if (Test-Path $jarSrc) {
            Copy-Item -Force $jarSrc "android\gradle\wrapper\gradle-wrapper.jar"
        }
        Write-Host "    [OK] Gradle wrapper berhasil dilengkapi." -ForegroundColor Green
    } finally {
        if (Test-Path $tmpStub) { Remove-Item -Recurse -Force $tmpStub }
    }
} else {
    Write-Host "==> [2/4] Gradle wrapper sudah lengkap, dilewati." -ForegroundColor Cyan
}

Write-Host "==> [3/4] Mengunduh dependensi Flutter & membuat android/local.properties..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "flutter pub get gagal. Jalankan 'flutter pub outdated' untuk cek versi paket." }

$pyCmd = $null
if (Get-Command python -ErrorAction SilentlyContinue) {
    $pyCmd = "python"
} elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
    $pyCmd = "python3"
} elseif (Get-Command py -ErrorAction SilentlyContinue) {
    $pyCmd = "py"
}

if ($pyCmd -and (Test-Path "tools\patch_android.py")) {
    Write-Host "==> [4/4] Memverifikasi patch AndroidManifest & Gradle desugaring (idempoten)..." -ForegroundColor Cyan
    & $pyCmd tools\patch_android.py
    if ($LASTEXITCODE -ne 0) { throw "patch_android.py gagal." }
} else {
    Write-Host "==> [4/4] Python tidak ditemukan; dilewati karena AndroidManifest & build.gradle.kts sudah di-patch di v6.2." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "SELESAI! Proyek siap dibuka & dijalankan di Android Studio:" -ForegroundColor Green
Write-Host "  - Mode database lokal : flutter run"
Write-Host "  - Mode REST API       : flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000"
Write-Host "  - Analisis & uji unit : flutter analyze ; flutter test"
