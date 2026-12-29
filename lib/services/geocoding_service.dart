import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

/// Nama wilayah hasil reverse geocoding.
class PlaceInfo {
  final String? province;
  final String? city;
  final String? district;
  final DateTime fetchedAt;
  const PlaceInfo(
      {this.province, this.city, this.district, required this.fetchedAt});

  bool get isEmpty => province == null && city == null && district == null;

  /// Judul pendek (kota, atau kecamatan / provinsi bila kota tak ada).
  String get title => city ?? district ?? province ?? 'Lokasi saat ini';

  /// "Kecamatan, Kota, Provinsi" tanpa bagian yang kosong atau berulang.
  String get full {
    final parts = <String>[];
    for (final p in [district, city, province]) {
      if (p != null && p.isNotEmpty && !parts.contains(p)) parts.add(p);
    }
    return parts.join(', ');
  }

  Map<String, dynamic> toJson() => {
        'province': province,
        'city': city,
        'district': district,
        't': fetchedAt.toIso8601String(),
      };

  factory PlaceInfo.fromJson(Map<String, dynamic> j) => PlaceInfo(
        province: j['province'] as String?,
        city: j['city'] as String?,
        district: j['district'] as String?,
        fetchedAt: DateTime.tryParse((j['t'] ?? '').toString()) ?? DateTime.now(),
      );

  /// Membaca balasan Nominatim (`format=jsonv2&addressdetails=1`).
  /// null bila tidak ada rincian alamat (mis. di laut).
  static PlaceInfo? fromNominatim(dynamic json, {DateTime? now}) {
    if (json is! Map) return null;
    final a = json['address'];
    if (a is! Map) return null;
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = a[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    final info = PlaceInfo(
      province: pick(['state', 'province', 'region']),
      city: pick(['city', 'county', 'municipality', 'town', 'regency']),
      district: pick(['city_district', 'district', 'suburb']),
      fetchedAt: now ?? DateTime.now(),
    );
    return info.isEmpty ? null : info;
  }
}

/// Menyederhanakan nama wilayah supaya bisa dicocokkan dengan teks peringatan
/// BMKG ("Daerah Khusus Ibukota Jakarta" -> "jakarta", "Kota Bandung" -> "bandung").
String normalizeRegionName(String s) {
  var t = s.toLowerCase().trim();
  const prefixes = [
    'daerah khusus ibukota ',
    'daerah khusus ibu kota ',
    'daerah istimewa ',
    'provinsi ',
    'kabupaten ',
    'kab. ',
    'kota administrasi ',
    'kota ',
    'dki ',
  ];
  var changed = true;
  while (changed) {
    changed = false;
    for (final p in prefixes) {
      if (t.startsWith(p)) {
        t = t.substring(p.length).trim();
        changed = true;
      }
    }
  }
  return t;
}

/// Reverse geocoding lewat Nominatim (OpenStreetMap).
/// Kebijakan Nominatim: maks. 1 permintaan/detik, wajib User-Agent yang jelas,
/// hasil sebaiknya di-cache. Karena itu hasil disimpan per sel ~1 km dan
/// pemanggilan diberi jeda. Gagal -> null (aplikasi tetap menampilkan koordinat).
class GeocodingService {
  static final Map<String, PlaceInfo> _mem = {};
  static DateTime _lastCall = DateTime.fromMillisecondsSinceEpoch(0);
  static const _minGap = Duration(milliseconds: 1100);

  static String _key(double lat, double lng) =>
      '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}';

  static Uri uri(double lat, double lng) =>
      Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': lat.toStringAsFixed(6),
        'lon': lng.toStringAsFixed(6),
        'zoom': '14',
        'addressdetails': '1',
        'accept-language': 'id',
      });

  static Future<PlaceInfo?> reverse(double lat, double lng,
      {http.Client? client}) async {
    final k = _key(lat, lng);
    final hit = _mem[k];
    if (hit != null) return hit;

    final wait = _minGap - DateTime.now().difference(_lastCall);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    _lastCall = DateTime.now();

    final c = client ?? http.Client();
    try {
      final res = await c.get(uri(lat, lng), headers: {
        'User-Agent': 'InaSafe/5.0 ($appPackageName)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final p = PlaceInfo.fromNominatim(jsonDecode(utf8.decode(res.bodyBytes)));
      if (p != null) _mem[k] = p;
      return p;
    } catch (_) {
      return null;
    } finally {
      if (client == null) c.close();
    }
  }

  static void clearCache() => _mem.clear();
}
