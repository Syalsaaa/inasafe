import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/app_data.dart';
import '../models/models.dart';
import 'api_client.dart';

/// Satu pembacaan indeks bahaya di satu titik. [value] null = tidak ada data
/// (piksel kosong, mis. di laut atau di luar cakupan layer).
class RiskReading {
  final double? value;
  final DateTime time;
  const RiskReading(this.value, this.time);

  bool get noData => value == null;
  RiskLevel? get level => value == null ? null : RiskService.classify(value!);
}

/// Indeks bahaya dari BNPB InaRISK lewat layanan ArcGIS REST publik
/// (gis.bnpb.go.id, ImageServer + operasi `identify`).
///
/// Catatan jujur: layanan ini publik dan tanpa login, tetapi BNPB tidak
/// menuliskan syarat pemakaian atau jaminan ketersediaan. Aplikasi hanya
/// menampilkan angkanya apa adanya dan selalu mencantumkan sumbernya.
class RiskService {
  static const base = 'https://gis.bnpb.go.id/server/rest/services/inarisk';

  /// Layer indeks bahaya (nilai 0..1) per jenis bencana.
  static const layers = <DisasterType, String>{
    DisasterType.banjir: 'layer_bahaya_banjir',
    DisasterType.gempa: 'layer_bahaya_gempabumi',
    DisasterType.longsor: 'layer_bahaya_tanah_longsor',
  };

  /// WGS84 (lat/lng) ke EPSG:3395 (World Mercator, elipsoid) yang dipakai layer.
  static (double, double) toMercator(double lat, double lng) {
    const a = 6378137.0;
    const e = 0.0818191908426215;
    final phi = lat * math.pi / 180;
    final x = a * lng * math.pi / 180;
    final y = a *
        math.log(math.tan(math.pi / 4 + phi / 2) *
            math.pow((1 - e * math.sin(phi)) / (1 + e * math.sin(phi)), e / 2));
    return (x, y);
  }

  /// Tiga kelas dengan batas sama rata pada indeks 0..1.
  static RiskLevel classify(double v) {
    if (v < 1 / 3) return RiskLevel.rendah;
    if (v < 2 / 3) return RiskLevel.sedang;
    return RiskLevel.tinggi;
  }

  static Uri identifyUri(DisasterType type, double lat, double lng) {
    final (x, y) = toMercator(lat, lng);
    return Uri.parse('$base/${layers[type]}/ImageServer/identify'
        '?geometry=${x.round()},${y.round()}'
        '&geometryType=esriGeometryPoint&returnGeometry=false'
        '&returnCatalogItems=false&f=json');
  }

  /// Membaca nilai dari balasan `identify`. "NoData" -> null.
  /// Melempar FormatException bila balasan bukan hasil yang sah.
  static double? parseValue(String body) {
    final j = jsonDecode(body);
    if (j is! Map || j.containsKey('error') || !j.containsKey('value')) {
      throw const FormatException('balasan InaRISK tidak dikenali');
    }
    final v = j['value'];
    final d = v is num ? v.toDouble() : double.tryParse('$v');
    if (d == null || d.isNaN) return null;
    return d.clamp(0.0, 1.0).toDouble();
  }

  /// Alasan kegagalan terakhir (ditampilkan di layar peta agar mudah didiagnosis).
  static String? lastError;

  /// Lewat backend InaSafe (`GET /api/geo/risk`). null = backend belum diatur
  /// atau gagal. Backend menyimpan cache MySQL dan mencoba ulang ke InaRISK.
  static Future<RiskReading?> _viaBackend(
      DisasterType type, double lat, double lng) async {
    if (!ApiClient.hasConfiguredBaseUrl) return null;
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/geo/risk'
          '?type=${type.name}&lat=$lat&lng=$lng');
      final r = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 45));
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final j = jsonDecode(r.body);
      if (j is! Map || !j.containsKey('value')) {
        throw const FormatException('balasan backend tidak dikenali');
      }
      final v = j['value'];
      final d = v is num ? v.toDouble() : null;
      return RiskReading(d?.clamp(0.0, 1.0).toDouble(),
          DateTime.tryParse('${j['fetched_at']}')?.toLocal() ?? DateTime.now());
    } catch (e) {
      lastError = 'Backend: $e';
      return null;
    }
  }

  /// null = gagal (jaringan/server). Hasil sukses bisa berisi value null (NoData).
  /// Urutan: backend InaSafe (bila diatur) -> langsung ke InaRISK (2 percobaan).
  static Future<RiskReading?> fetch(
      DisasterType type, double lat, double lng,
      {bool viaBackend = true}) async {
    if (!layers.containsKey(type)) return null;
    if (viaBackend) {
      final b = await _viaBackend(type, lat, lng);
      if (b != null) {
        lastError = null;
        return b;
      }
    }
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        final r = await http
            .get(identifyUri(type, lat, lng),
                headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
        final reading = RiskReading(parseValue(r.body), DateTime.now());
        lastError = null;
        return reading;
      } catch (e) {
        lastError = 'gis.bnpb.go.id: $e';
        debugPrint('InaRISK percobaan $attempt gagal: $e');
        if (attempt < 2) await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    return null;
  }
}

/// Data risiko per kota untuk peta, dengan cache 7 hari.
class RiskRepository extends ChangeNotifier {
  static const ttl = Duration(days: 7);
  static const prefix = 'risk_';

  final Map<String, RiskReading> _data = {};
  final Set<String> _failed = {};
  final Set<String> _stale = {};
  final Set<DisasterType> _running = {};
  int done = 0;
  int total = 0;

  bool get loading => _running.isNotEmpty;

  static String _key(DisasterType t, RiskRegion r) => '$prefix${t.name}_${r.id}';

  RiskReading? reading(DisasterType t, RiskRegion r) => _data[_key(t, r)];
  bool failed(DisasterType t, RiskRegion r) => _failed.contains(_key(t, r));
  bool isStale(DisasterType t, RiskRegion r) => _stale.contains(_key(t, r));

  /// Muat indeks untuk semua kota pada satu jenis bencana.
  Future<void> load(DisasterType type, {bool force = false}) async {
    if (!RiskService.layers.containsKey(type) || _running.contains(type)) return;
    _running.add(type);
    final p = await SharedPreferences.getInstance();
    final todo = <RiskRegion>[];
    final now = DateTime.now();
    for (final r in AppData.regions) {
      final k = _key(type, r);
      final raw = p.getString(k);
      var fresh = false;
      if (raw != null) {
        try {
          final m = jsonDecode(raw) as Map<String, dynamic>;
          final t = DateTime.parse(m['t'] as String);
          _data[k] = RiskReading((m['v'] as num?)?.toDouble(), t);
          fresh = now.difference(t) < ttl;
        } catch (_) {}
      }
      if (force || !fresh) todo.add(r);
    }
    done = 0;
    total = todo.length;
    notifyListeners();

    // Bila backend InaSafe diatur: ambil semua kota sekaligus dalam 1 permintaan.
    if (todo.isNotEmpty && ApiClient.hasConfiguredBaseUrl) {
      final solved = await _loadBatch(type, todo, p);
      todo.removeWhere((r) => solved.contains(r.id));
      done = total - todo.length;
      notifyListeners();
    }

    var next = 0;
    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= todo.length) return;
        final r = todo[i];
        final k = _key(type, r);
        final res = await RiskService.fetch(type, r.center.latitude, r.center.longitude,
            viaBackend: false);
        if (res != null) {
          _data[k] = res;
          _failed.remove(k);
          _stale.remove(k);
          await p.setString(
              k, jsonEncode({'v': res.value, 't': res.time.toIso8601String()}));
        } else if (_data.containsKey(k)) {
          _stale.add(k); // pakai data lama, tandai belum diperbarui
        } else {
          _failed.add(k);
        }
        done++;
        notifyListeners();
      }
    }

    await Future.wait(List.generate(6, (_) => worker()));
    _running.remove(type);
    notifyListeners();
  }

  /// Satu permintaan `POST /api/geo/risk/batch`. Mengembalikan id kota yang
  /// berhasil; sisanya dicoba lagi langsung ke InaRISK oleh pemanggil.
  Future<Set<String>> _loadBatch(
      DisasterType type, List<RiskRegion> todo, SharedPreferences p) async {
    final solved = <String>{};
    try {
      final res = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/geo/risk/batch'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'type': type.name,
              'points': [
                for (final r in todo)
                  {'id': r.id, 'lat': r.center.latitude, 'lng': r.center.longitude}
              ],
            }),
          )
          .timeout(const Duration(seconds: 120));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final j = jsonDecode(res.body);
      final list = (j is Map ? j['results'] : null);
      if (list is! List) throw const FormatException('balasan batch tidak dikenali');
      for (final e in list) {
        if (e is! Map || e['ok'] != true) continue;
        final id = e['id']?.toString();
        final region = todo.where((r) => r.id == id).firstOrNull;
        if (region == null) continue;
        final v = e['value'];
        final reading = RiskReading(
            v is num ? v.toDouble().clamp(0.0, 1.0).toDouble() : null,
            DateTime.tryParse('${e['fetched_at']}')?.toLocal() ?? DateTime.now());
        final k = _key(type, region);
        _data[k] = reading;
        _failed.remove(k);
        if (e['stale'] == true) {
          _stale.add(k);
        } else {
          _stale.remove(k);
        }
        await p.setString(k,
            jsonEncode({'v': reading.value, 't': reading.time.toIso8601String()}));
        solved.add(region.id);
      }
    } catch (e) {
      RiskService.lastError = 'Backend: $e';
      debugPrint('Batch risiko gagal: $e');
    }
    return solved;
  }

  /// Dipakai "Hapus semua data" (kunci cache dihapus di SettingsStore).
  void reset() {
    _data.clear();
    _failed.clear();
    _stale.clear();
    done = 0;
    total = 0;
    notifyListeners();
  }
}

final riskRepo = RiskRepository();
