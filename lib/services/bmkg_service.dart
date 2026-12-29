import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/gempa.dart';

/// Sumber data: BMKG (Badan Meteorologi, Klimatologi, dan Geofisika)
/// https://data.bmkg.go.id/gempabumi
class BmkgService {
  static const _base = 'https://data.bmkg.go.id/DataMKG/TEWS/';

  static Future<dynamic> fetchRaw(String file) async {
    final res = await http
        .get(Uri.parse('$_base$file'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return jsonDecode(res.body);
  }

  static Gempa parseLatest(dynamic j) {
    var g = j['Infogempa']['gempa'];
    if (g is List) g = g.first;
    return Gempa.fromJson(Map<String, dynamic>.from(g as Map));
  }

  static List<Gempa> parseList(dynamic j) {
    final g = j['Infogempa']['gempa'];
    final items = g is List ? g : [g];
    return items
        .map((e) => Gempa.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

/// State gempa yang dipakai bersama oleh Home, Peta, dan halaman Gempa.
/// Jika offline, data terakhir yang tersimpan tetap ditampilkan.
class QuakeRepository extends ChangeNotifier {
  static const _kCache = 'quake_cache';

  Gempa? latest;
  List<Gempa> m5 = [];
  List<Gempa> felt = [];
  bool loading = false;
  bool offline = false;
  String? error;
  DateTime? lastUpdated;
  Timer? _timer;

  void start() {
    _bootstrap();
    _timer ??= Timer.periodic(const Duration(minutes: 3), (_) => refresh());
  }

  /// Tampilkan data tersimpan lebih dulu (kartu tidak kosong saat sinyal lemah),
  /// lalu ambil data terbaru dari BMKG.
  Future<void> _bootstrap() async {
    if (latest == null && await _loadCache()) {
      offline = true;
      notifyListeners();
    }
    await refresh();
  }

  void _apply(dynamic a, dynamic b, dynamic c) {
    latest = BmkgService.parseLatest(a);
    m5 = BmkgService.parseList(b);
    felt = BmkgService.parseList(c);
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await Future.wait<dynamic>([
        BmkgService.fetchRaw('autogempa.json'),
        BmkgService.fetchRaw('gempaterkini.json'),
        BmkgService.fetchRaw('gempadirasakan.json'),
      ]);
      _apply(r[0], r[1], r[2]);
      offline = false;
      lastUpdated = DateTime.now();
      await _saveCache(r);
    } catch (_) {
      offline = true;
      if (latest == null) {
        final ok = await _loadCache();
        if (!ok) {
          error = 'Tidak dapat mengambil data BMKG. Periksa koneksi internet.';
        }
      }
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _saveCache(List<dynamic> raw) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _kCache,
        jsonEncode({
          'latest': raw[0],
          'm5': raw[1],
          'felt': raw[2],
          'time': DateTime.now().toIso8601String(),
        }),
      );
    } catch (_) {}
  }

  /// Hanya untuk test: mengatur keadaan tanpa jaringan.
  @visibleForTesting
  void setStateForTest({
    Gempa? latest,
    bool? offline,
    bool? loading,
    String? error,
    DateTime? lastUpdated,
  }) {
    this.latest = latest ?? this.latest;
    this.offline = offline ?? this.offline;
    this.loading = loading ?? this.loading;
    this.error = error;
    this.lastUpdated = lastUpdated ?? this.lastUpdated;
    notifyListeners();
  }

  /// Hanya untuk test: kembali ke keadaan awal.
  @visibleForTesting
  void resetForTest() {
    latest = null;
    m5 = [];
    felt = [];
    loading = false;
    offline = false;
    error = null;
    lastUpdated = null;
  }

  Future<bool> _loadCache() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_kCache);
      if (s == null) return false;
      final m = jsonDecode(s) as Map<String, dynamic>;
      _apply(m['latest'], m['m5'], m['felt']);
      lastUpdated = DateTime.tryParse(m['time'] as String? ?? '');
      return true;
    } catch (_) {
      return false;
    }
  }
}

final quakeRepo = QuakeRepository();
