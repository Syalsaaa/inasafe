import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'photo_service.dart';

/// Penyimpanan laporan lokal. Pada versi lanjutan, ganti dengan
/// pemanggilan API / Supabase (tabel emergency_reports).
class ReportStore {
  static const _key = 'incident_reports';

  /// Naik setiap kali data berubah supaya daftar riwayat ikut diperbarui.
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static Future<List<IncidentReport>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final list = raw
        .map((e) =>
            IncidentReport.fromJson(jsonDecode(e) as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  static Future<void> add(IncidentReport report) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.add(jsonEncode(report.toJson()));
    await prefs.setStringList(_key, raw);
    version.value++;
  }

  static Future<void> delete(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    for (final e in raw) {
      final m = jsonDecode(e) as Map<String, dynamic>;
      if (m['id'] == id) {
        await PhotoService.deleteLocal(
            ((m['photos'] as List?) ?? const []).map((x) => x.toString()));
      }
    }
    raw.removeWhere((e) => (jsonDecode(e) as Map<String, dynamic>)['id'] == id);
    await prefs.setStringList(_key, raw);
    version.value++;
  }
}
