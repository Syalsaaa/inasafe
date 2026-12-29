import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import 'api_client.dart';

/// Mode backend aktif InaSafe v6.3.
enum BackendMode {
  /// Terhubung ke Supabase Cloud (PostgreSQL + Auth + Storage).
  supabase,

  /// Terhubung ke server REST API Node.js + Express + MySQL (XAMPP) di `backend/`.
  restApi,

  /// Database lokal terstruktur bawaan (langsung siap pakai tanpa konfigurasi).
  localDb,
}

/// Pengelola koneksi backend terpusat.
/// Mendukung perpindahan runtime antara Mode REST API (MySQL/XAMPP) dan
/// Database Lokal langsung dari Layar Login atau Pengaturan.
class Backend {
  static BackendMode _mode = BackendMode.localDb;
  static final ValueNotifier<BackendMode> modeNotifier =
      ValueNotifier<BackendMode>(BackendMode.localDb);

  static BackendMode get mode => _mode;
  static bool get configured => true;
  static bool get isSupabase => _mode == BackendMode.supabase;
  static bool get isRestApi => _mode == BackendMode.restApi;
  static bool get isLocalDb => _mode == BackendMode.localDb;

  static String get modeLabel => switch (_mode) {
        BackendMode.supabase => 'Supabase Cloud',
        BackendMode.restApi => 'REST API (MySQL)',
        BackendMode.localDb => 'Database Lokal',
      };

  static void _setMode(BackendMode next) {
    _mode = next;
    modeNotifier.value = next;
  }

  static Future<void> init() async {
    // Muat token & URL runtime terlebih dahulu sebelum menentukan mode aktif.
    await ApiClient.init();

    // Jika pengguna secara eksplisit menyimpan URL server di aplikasi, prioritaskan REST API.
    if (ApiClient.runtimeBaseUrl != null &&
        ApiClient.runtimeBaseUrl!.isNotEmpty) {
      _setMode(BackendMode.restApi);
      return;
    }

    if (supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty) {
      try {
        await Supabase.initialize(
          url: supabaseUrl.trim(),
          anonKey: supabaseAnonKey.trim(),
        );
        _setMode(BackendMode.supabase);
        return;
      } catch (_) {
        // Fallback ke REST API atau LocalDB bila init Supabase gagal.
      }
    }
    if (ApiClient.hasConfiguredBaseUrl) {
      _setMode(BackendMode.restApi);
      return;
    }
    _setMode(BackendMode.localDb);
  }

  /// Mengubah URL server REST API secara runtime.
  /// Kirim string kosong/null untuk kembali ke Mode Database Lokal (atau default).
  static Future<void> applyRuntimeServerUrl(String? url) async {
    final clean = (url ?? '').trim();
    await ApiClient.setRuntimeBaseUrl(clean.isEmpty ? null : clean);
    await ApiClient.setToken(null);
    if (clean.isNotEmpty) {
      _setMode(BackendMode.restApi);
    } else if (apiBaseUrl.trim().isNotEmpty) {
      _setMode(BackendMode.restApi);
    } else {
      _setMode(BackendMode.localDb);
    }
  }

  static SupabaseClient get client => Supabase.instance.client;
}
