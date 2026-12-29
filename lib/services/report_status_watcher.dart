import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'auth_service.dart';
import 'backend.dart';
import 'remote_reports.dart';

/// Laporan milik pengguna yang statusnya berubah (diverifikasi / ditolak)
/// sejak terakhir dilihat. Dipakai Beranda dan MainShell untuk memberi tahu
/// pengguna di dalam aplikasi.
final reportUpdatesNotifier = ValueNotifier<List<IncidentReport>>(const []);

/// Memeriksa status laporan pengguna secara berkala selama aplikasi aktif.
/// Ini pemberitahuan DI DALAM aplikasi (bukan push notification): pengguna
/// melihatnya saat membuka aplikasi atau selama aplikasi terbuka.
class ReportStatusWatcher {
  static const _k = 'report_status_seen';
  static Timer? _timer;

  static void start() {
    if (!Backend.configured) return;
    _timer ??= Timer.periodic(const Duration(minutes: 5), (_) => check());
    check();
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Bandingkan status terbaru dengan yang tersimpan. Laporan yang baru pertama
  /// kali terlihat hanya dicatat (tanpa pemberitahuan).
  static Future<void> check() async {
    if (!Backend.configured) return;
    if (authNotifier.value == null) return;
    try {
      final list = await RemoteReports.mine();
      final p = await SharedPreferences.getInstance();
      final prev = <String, String>{};
      final raw = p.getString(_k);
      if (raw != null) {
        (jsonDecode(raw) as Map<String, dynamic>)
            .forEach((k, v) => prev[k] = v.toString());
      }
      final changed = changedReports(prev, list);
      await p.setString(
          _k, jsonEncode({for (final r in list) r.id: r.status.name}));
      if (changed.isNotEmpty) {
        final ids = changed.map((e) => e.id).toSet();
        reportUpdatesNotifier.value = [
          ...changed,
          ...reportUpdatesNotifier.value.where((e) => !ids.contains(e.id)),
        ];
      }
    } catch (_) {
      // Jaringan bermasalah: coba lagi pada pemeriksaan berikutnya.
    }
  }

  /// Laporan yang statusnya berbeda dari catatan sebelumnya DAN sudah ditinjau.
  @visibleForTesting
  static List<IncidentReport> changedReports(
      Map<String, String> previous, List<IncidentReport> now) {
    return [
      for (final r in now)
        if (previous[r.id] != null &&
            previous[r.id] != r.status.name &&
            r.status != ReportStatus.menunggu)
          r,
    ];
  }

  static void markSeen() => reportUpdatesNotifier.value = const [];
}
