#!/usr/bin/env python3
"""Merapikan konfigurasi Android InaSafe setelah `flutter create` secara IDEMPOTEN.

Yang dilakukan skrip ini (aman dijalankan berkali-kali):
1. `android/app/src/main/AndroidManifest.xml`:
   - Menambahkan izin wajib: INTERNET, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION,
     POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, SEND_SMS.
   - Menambahkan blok <queries> untuk tel, sms, https, dan PROCESS_TEXT.
   - Mengatur android:label="InaSafe".
   - Memastikan android:usesCleartextTraffic TIDAK diaktifkan pada manifest utama (release aman).
2. `android/app/src/debug/AndroidManifest.xml`:
   - Mengaktifkan android:usesCleartextTraffic="true" HANYA untuk build debug
     agar emulator/HP fisik dapat mengakses server lokal HTTP (mis. http://10.0.2.2:4000).
3. `android/app/build.gradle.kts` ATAU `android/app/build.gradle`:
   - Mengaktifkan Java 17 + Core Library Desugaring (`desugar_jdk_libs:2.1.4`)
     yang wajib untuk `flutter_local_notifications`.

Pemakaian (dari folder `frontend/`):
  python3 tools/patch_android.py
  python3 tools/patch_android.py --android-dir path/ke/android
"""

import argparse
import re
import sys
from pathlib import Path

PERMISSIONS = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.RECEIVE_BOOT_COMPLETED',
    'android.permission.SEND_SMS',
]

QUERIES_BLOCK = """    <queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="sms"/></intent>
        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="smsto"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.PROCESS_TEXT"/><data android:mimeType="text/plain"/></intent>
    </queries>
"""

DEBUG_MANIFEST_CONTENT = """<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <!-- Izin HTTP lokal (cleartext) HANYA aktif saat build debug.
         Untuk build release/produksi, selalu gunakan HTTPS. -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <application
        android:usesCleartextTraffic="true"
        tools:targetApi="m" />
</manifest>
"""

DESUGAR_LIB = 'com.android.tools:desugar_jdk_libs:2.1.4'


def patch_main_manifest(manifest_path: Path) -> None:
    if not manifest_path.exists():
        sys.exit(
            f'Tidak ditemukan: {manifest_path}\n'
            'Jalankan terlebih dahulu: flutter create . --project-name inasafe --org id.inasafe --platforms=android,web'
        )
    content = manifest_path.read_text(encoding='utf-8')

    content = re.sub(r'[ \t]*<uses-permission[^>]*/>\s*\n', '', content)
    perm_xml = ''.join(f'    <uses-permission android:name="{p}"/>\n' for p in PERMISSIONS)

    content = re.sub(r'[ \t]*<queries>.*?</queries>\s*\n', '', content, flags=re.S)

    m = re.search(r'<manifest[^>]*>\s*\n', content)
    if not m:
        sys.exit(f'Format manifest utama tidak dikenali: {manifest_path}')
    content = content[:m.end()] + perm_xml + QUERIES_BLOCK + content[m.end():]

    content = re.sub(r'android:label="[^"]*"', 'android:label="InaSafe"', content, count=1)
    content = re.sub(r'\s+android:usesCleartextTraffic="true"', '', content)

    manifest_path.write_text(content, encoding='utf-8')
    print(f'[OK] Manifest utama diperbarui : {manifest_path}')


def patch_debug_manifest(debug_manifest_path: Path) -> None:
    debug_manifest_path.parent.mkdir(parents=True, exist_ok=True)
    if debug_manifest_path.exists():
        content = debug_manifest_path.read_text(encoding='utf-8')
        if 'android:usesCleartextTraffic="true"' in content:
            print(f'[OK] Manifest debug sudah siap : {debug_manifest_path}')
            return
        if '<application' in content:
            if 'xmlns:tools=' not in content:
                content = content.replace(
                    '<manifest ',
                    '<manifest xmlns:tools="http://schemas.android.com/tools" ',
                    1,
                )
            content = re.sub(
                r'<application\b([^>]*?)(\/?>)',
                r'<application\1 android:usesCleartextTraffic="true"\2',
                content,
                count=1,
            )
            debug_manifest_path.write_text(content, encoding='utf-8')
            print(f'[OK] Manifest debug diperbarui : {debug_manifest_path}')
            return
    debug_manifest_path.write_text(DEBUG_MANIFEST_CONTENT, encoding='utf-8')
    print(f'[OK] Manifest debug dibuat     : {debug_manifest_path}')


def patch_gradle_kts(gradle_path: Path) -> None:
    content = gradle_path.read_text(encoding='utf-8')

    if 'isCoreLibraryDesugaringEnabled' not in content:
        if 'compileOptions {' in content:
            content = re.sub(
                r'(compileOptions\s*\{[^}]*?)(\n\s*\})',
                lambda m: (
                    re.sub(r'JavaVersion\.VERSION_\d+', 'JavaVersion.VERSION_17', m.group(1))
                    + '\n        isCoreLibraryDesugaringEnabled = true'
                    + m.group(2)
                ),
                content,
                count=1,
                flags=re.S,
            )
        else:
            content = re.sub(
                r'(android\s*\{)',
                r'\1\n    compileOptions {\n'
                r'        sourceCompatibility = JavaVersion.VERSION_17\n'
                r'        targetCompatibility = JavaVersion.VERSION_17\n'
                r'        isCoreLibraryDesugaringEnabled = true\n'
                r'    }\n',
                content,
                count=1,
            )
    else:
        content = re.sub(
            r'isCoreLibraryDesugaringEnabled\s*=\s*false',
            'isCoreLibraryDesugaringEnabled = true',
            content,
        )

    content = re.sub(
        r'jvmTarget\s*=\s*JavaVersion\.VERSION_\d+\.toString\(\)',
        'jvmTarget = JavaVersion.VERSION_17.toString()',
        content,
    )
    content = re.sub(r'jvmTarget\s*=\s*"1\.8"', 'jvmTarget = "17"', content)
    content = re.sub(r'jvmTarget\s*=\s*"11"', 'jvmTarget = "17"', content)

    if 'desugar_jdk_libs' not in content:
        if re.search(r'\bdependencies\s*\{', content):
            content = re.sub(
                r'(\bdependencies\s*\{)',
                f'\\1\n    coreLibraryDesugaring("{DESUGAR_LIB}")',
                content,
                count=1,
            )
        else:
            content = content.rstrip() + f'\n\ndependencies {{\n    coreLibraryDesugaring("{DESUGAR_LIB}")\n}}\n'

    gradle_path.write_text(content, encoding='utf-8')
    print(f'[OK] Kotlin DSL Gradle ditambal: {gradle_path}')


def patch_gradle_groovy(gradle_path: Path) -> None:
    content = gradle_path.read_text(encoding='utf-8')

    if 'coreLibraryDesugaringEnabled' not in content:
        if 'compileOptions {' in content:
            content = re.sub(
                r'(compileOptions\s*\{[^}]*?)(\n\s*\})',
                lambda m: (
                    re.sub(r'JavaVersion\.VERSION_\d+', 'JavaVersion.VERSION_17', m.group(1))
                    + '\n        coreLibraryDesugaringEnabled true'
                    + m.group(2)
                ),
                content,
                count=1,
                flags=re.S,
            )
        else:
            content = re.sub(
                r'(android\s*\{)',
                r'\1\n    compileOptions {\n'
                r'        sourceCompatibility JavaVersion.VERSION_17\n'
                r'        targetCompatibility JavaVersion.VERSION_17\n'
                r'        coreLibraryDesugaringEnabled true\n'
                r'    }\n',
                content,
                count=1,
            )
    else:
        content = re.sub(
            r'coreLibraryDesugaringEnabled\s+false',
            'coreLibraryDesugaringEnabled true',
            content,
        )

    content = re.sub(r"jvmTarget\s*=\s*['\"]1\.8['\"]", "jvmTarget = '17'", content)
    content = re.sub(r"jvmTarget\s*=\s*['\"]11['\"]", "jvmTarget = '17'", content)

    if 'desugar_jdk_libs' not in content:
        if re.search(r'\bdependencies\s*\{', content):
            content = re.sub(
                r'(\bdependencies\s*\{)',
                f"\\1\n    coreLibraryDesugaring '{DESUGAR_LIB}'",
                content,
                count=1,
            )
        else:
            content = content.rstrip() + f"\n\ndependencies {{\n    coreLibraryDesugaring '{DESUGAR_LIB}'\n}}\n"

    gradle_path.write_text(content, encoding='utf-8')
    print(f'[OK] Groovy Gradle ditambal    : {gradle_path}')


def main() -> None:
    parser = argparse.ArgumentParser(description='Patch konfigurasi Android InaSafe secara idempoten.')
    parser.add_argument(
        '--android-dir',
        default='android',
        help='Path ke folder android/ (default: ./android)',
    )
    args = parser.parse_args()
    android_dir = Path(args.android_dir)

    patch_main_manifest(android_dir / 'app/src/main/AndroidManifest.xml')
    patch_debug_manifest(android_dir / 'app/src/debug/AndroidManifest.xml')

    kts_path = android_dir / 'app/build.gradle.kts'
    groovy_path = android_dir / 'app/build.gradle'
    if kts_path.exists():
        patch_gradle_kts(kts_path)
    elif groovy_path.exists():
        patch_gradle_groovy(groovy_path)
    else:
        print(
            '[PERINGATAN] Tidak menemukan android/app/build.gradle.kts maupun build.gradle. '
            'Pastikan sudah menjalankan `flutter create` dan aktifkan desugaring manual (lihat docs/RILIS_ANDROID.md).'
        )


if __name__ == '__main__':
    main()
