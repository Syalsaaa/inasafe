/// Konfigurasi InaSafe v6.3 Fullstack (3 Mode Otomatis + Pengaturan URL Runtime):
///
/// 1) Mode Supabase Cloud:
///    Isi `supabaseUrl` & `supabaseAnonKey` (atau lewat `--dart-define`).
/// 2) Mode Backend REST API + MySQL/XAMPP (`backend/`):
///    Isi `apiBaseUrl` lewat `--dart-define=API_BASE_URL=...` ATAU atur langsung
///    dari tombol badge Server di Layar Login / menu Pengaturan -> Koneksi Server:
///    - Emulator Android : `http://10.0.2.2:4000`
///    - HP Fisik (Wi-Fi) : `http://192.168.1.10:4000` (ganti dengan IP LAN laptop)
///    - Server Produksi  : `https://api.domainkamu.com`
/// 3) Mode Database Lokal Bawaan (Instant Ready):
///    Jika keduanya kosong, InaSafe otomatis berjalan penuh dengan database
///    lokal terstruktur (Login, Register, Admin 5 Tab, Broadcast, Audit Log
///    langsung aktif sejak aplikasi pertama kali dibuka).
///
/// JANGAN PERNAH menaruh Supabase service_role key di aplikasi Flutter.
const String supabaseUrl =
    String.fromEnvironment('SUPABASE_URL', defaultValue: '');
const String supabaseAnonKey =
    String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

const String apiBaseUrl =
    String.fromEnvironment('API_BASE_URL', defaultValue: '');

/// Identitas aplikasi untuk User-Agent peta OpenStreetMap.
const String appPackageName = 'id.inasafe.app';
