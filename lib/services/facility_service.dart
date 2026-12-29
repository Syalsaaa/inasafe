import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'api_client.dart';

/// Hasil pencarian fasilitas.
class FacilityResult {
  final List<Facility> items;

  /// true bila data berasal dari cache (jaringan gagal atau cache masih segar).
  final bool fromCache;

  /// Waktu data diambil dari OpenStreetMap.
  final DateTime? fetchedAt;

  /// true bila pengambilan terbaru gagal (items bisa berisi cache lama atau kosong).
  final bool failed;
  const FacilityResult(this.items,
      {this.fromCache = false, this.fetchedAt, this.failed = false});
}

/// Fasilitas darurat asli dari OpenStreetMap lewat Overpass API.
/// Data © OpenStreetMap contributors (ODbL), wajib diberi atribusi di UI.
class FacilityService {
  static const endpoint = 'https://overpass-api.de/api/interpreter';

  /// Server cadangan bila server utama sibuk / membatasi permintaan / diblokir
  /// operator seluler. Urutan: utama dulu, lalu cadangan.
  static const mirrorEndpoint = 'https://overpass.kumi.systems/api/interpreter';
  static const extraMirrors = <String>[
    'https://overpass.private.coffee/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  /// Alasan kegagalan terakhir (untuk ditampilkan agar mudah didiagnosis di HP).
  static String? lastError;
  static const radiusM = 5000;

  /// Radius lebih luas untuk pencarian rumah sakit bila 5 km kosong.
  static const wideRadiusM = 15000;
  static const cacheTtl = Duration(hours: 24);
  static const _kPrefix = 'facility_cache_';

  /// Kunci cache: koordinat dibulatkan ke ~1 km agar bergeser sedikit tetap
  /// kena cache. Radius selain default ikut masuk kunci.
  static String cacheKey(double lat, double lng, {int radius = radiusM}) =>
      '${_kPrefix}v5_${lat.toStringAsFixed(2)}_${lng.toStringAsFixed(2)}'
      '${radius == radiusM ? '' : '_r$radius'}';

  static const _dist = Distance();

  /// Jarak garis lurus (meter) antara dua titik.
  static double distanceM(LatLng a, LatLng b) =>
      _dist.as(LengthUnit.Meter, a, b);

  /// Urutkan dari yang terdekat. [types] membatasi jenis (null = semua).
  static List<NearbyFacility> rank(List<Facility> items, LatLng from,
      {Set<FacilityType>? types}) {
    final out = <NearbyFacility>[
      for (final f in items)
        if (types == null || types.contains(f.type))
          NearbyFacility(f, distanceM(from, f.location)),
    ];
    out.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return out;
  }

  /// Fasilitas terdekat untuk satu jenis, atau null bila tidak ada.
  static NearbyFacility? nearestOf(
      List<Facility> items, LatLng from, FacilityType type) {
    final r = rank(items, from, types: {type});
    return r.isEmpty ? null : r.first;
  }

  /// Nomor telepon yang layak ditelepon: minimal 5 digit. Mengembalikan nomor
  /// bersih (angka dan +), atau null bila tidak ada nomor yang valid.
  /// Hanya mengambil nomor pertama bila OSM menulis beberapa nomor (dipisah ;).
  static String? dialable(String? raw) {
    if (raw == null) return null;
    final first = raw.split(RegExp(r'[;,/]')).first;
    final cleaned = first.replaceAll(RegExp(r'[^0-9+]'), '');
    final digits = cleaned.replaceAll('+', '');
    if (digits.length < 5 || digits.length > 16) return null;
    return cleaned;
  }

  static String buildQuery(double lat, double lng, {int radius = radiusM}) {
    final a = 'around:$radius,$lat,$lng';
    return '[out:json][timeout:25];('
        'nwr["amenity"="hospital"]($a);'
        'nwr["healthcare"="hospital"]($a);'
        'nwr["amenity"="clinic"]($a);'
        'nwr["healthcare"="clinic"]($a);'
        'nwr["healthcare"="centre"]($a);'
        'nwr["emergency"="ambulance_station"]($a);'
        'nwr["amenity"="fire_station"]($a);'
        'nwr["office"="government"]["name"~"BPBD|penanggulangan bencana",i]($a);'
        'nwr["emergency"="assembly_point"]($a);'
        ');out center tags 300;';
  }

  static FacilityType? classify(Map<String, dynamic> tags) {
    final amenity = tags['amenity'];
    final healthcare = tags['healthcare'];
    final name = (tags['name'] ?? '').toString().toLowerCase();
    final isPuskesmas =
        name.contains('puskesmas') || name.contains('pusat kesehatan masyarakat');
    if (tags['emergency'] == 'assembly_point') return FacilityType.evakuasi;
    if (amenity == 'fire_station') return FacilityType.damkar;
    final health = amenity == 'hospital' ||
        amenity == 'clinic' ||
        healthcare == 'hospital' ||
        healthcare == 'clinic' ||
        healthcare == 'centre';
    if (health && isPuskesmas) return FacilityType.puskesmas;
    if (amenity == 'hospital' || healthcare == 'hospital') {
      return FacilityType.rumahSakit;
    }
    if (amenity == 'clinic' || healthcare == 'clinic' || healthcare == 'centre') {
      return FacilityType.klinik;
    }
    if (tags['emergency'] == 'ambulance_station') {
      return FacilityType.kesehatanLain;
    }
    if (tags['office'] == 'government' &&
        (name.contains('bpbd') || name.contains('penanggulangan bencana'))) {
      return FacilityType.bpbd;
    }
    return null;
  }

  static String _defaultName(FacilityType t) => t.label;

  /// Mengubah respons Overpass menjadi daftar fasilitas.
  static List<Facility> parse(dynamic json) {
    final out = <Facility>[];
    final els = (json is Map ? json['elements'] : null);
    if (els is! List) return out;
    for (final e in els) {
      if (e is! Map) continue;
      final tags = Map<String, dynamic>.from((e['tags'] as Map?) ?? {});
      final type = classify(tags);
      if (type == null) continue;
      final lat = (e['lat'] ?? (e['center'] as Map?)?['lat']) as num?;
      final lon = (e['lon'] ?? (e['center'] as Map?)?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final name = (tags['name'] ?? '').toString().trim();
      final phone = (tags['phone'] ?? tags['contact:phone'])?.toString();
      out.add(Facility(
        name: name.isEmpty ? _defaultName(type) : name,
        type: type,
        location: LatLng(lat.toDouble(), lon.toDouble()),
        phone: (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
        address: _address(tags),
        // Data OSM disunting relawan: bukan data resmi dan belum diverifikasi InaSafe.
        verified: false,
      ));
    }
    return out;
  }

  /// Alamat dari tag OSM bila ada; null bila tidak ada (tidak dikarang).
  static String? _address(Map<String, dynamic> tags) {
    final full = tags['addr:full']?.toString().trim();
    if (full != null && full.isNotEmpty) return full;
    final parts = <String>[];
    final street = tags['addr:street']?.toString().trim() ?? '';
    final no = tags['addr:housenumber']?.toString().trim() ?? '';
    if (street.isNotEmpty) parts.add(no.isEmpty ? street : '$street No. $no');
    for (final k in ['addr:suburb', 'addr:city', 'addr:subdistrict']) {
      final v = tags[k]?.toString().trim() ?? '';
      if (v.isNotEmpty && !parts.contains(v)) parts.add(v);
    }
    return parts.isEmpty ? null : parts.join(', ');
  }

  static Map<String, dynamic> _toJson(Facility f) => {
        'n': f.name,
        't': f.type.name,
        'la': f.location.latitude,
        'lo': f.location.longitude,
        'p': f.phone,
        'a': f.address,
        's': f.source,
        'v': f.verified,
      };

  static Facility _fromJson(Map<String, dynamic> j) => Facility(
        name: j['n'] as String,
        type: FacilityType.values.byName(j['t'] as String),
        location: LatLng((j['la'] as num).toDouble(), (j['lo'] as num).toDouble()),
        phone: j['p'] as String?,
        address: j['a'] as String?,
        source: (j['s'] as String?) ?? 'OpenStreetMap',
        verified: j['v'] == true,
      );

  static Future<FacilityResult?> _readCache(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(key);
      if (s == null) return null;
      final m = jsonDecode(s) as Map<String, dynamic>;
      final items = (m['items'] as List)
          .map((e) => _fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return FacilityResult(items,
          fromCache: true,
          fetchedAt: DateTime.tryParse(m['time'] as String? ?? ''));
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeCache(String key, List<Facility> items) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          key,
          jsonEncode({
            'time': DateTime.now().toIso8601String(),
            'items': items.map(_toJson).toList(),
          }));
    } catch (_) {}
  }

  /// Ambil fasilitas lewat backend InaSafe (`GET /api/geo/facilities`).
  /// Backend yang menghubungi OpenStreetMap, menyimpan cache di MySQL, dan
  /// menambahkan fasilitas terverifikasi dari database admin. Mengembalikan null
  /// bila backend belum diatur / tidak bisa dijangkau.
  static Future<FacilityResult?> _fromBackend(
      http.Client c, double lat, double lng, int radius, bool force) async {
    if (!ApiClient.hasConfiguredBaseUrl) return null;
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/geo/facilities'
          '?lat=$lat&lng=$lng&radius=$radius${force ? '&refresh=1' : ''}');
      // Backend boleh memakai waktu lebih lama (mencoba beberapa server OSM).
      final res = await c
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) throw Exception('backend HTTP ${res.statusCode}');
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is! Map || j['items'] is! List) throw Exception('format backend tidak dikenali');
      final items = <Facility>[];
      for (final e in (j['items'] as List)) {
        if (e is! Map) continue;
        try {
          items.add(Facility(
            name: (e['name'] ?? '').toString(),
            type: FacilityType.values.byName(e['type'].toString()),
            location: LatLng((e['lat'] as num).toDouble(), (e['lng'] as num).toDouble()),
            phone: e['phone']?.toString(),
            address: e['address']?.toString(),
            source: (e['source'] ?? 'OpenStreetMap').toString(),
            verified: e['verified'] == true,
          ));
        } catch (_) {/* lewati entri rusak */}
      }
      return FacilityResult(items,
          fromCache: j['cached'] == true,
          fetchedAt: DateTime.tryParse('${j['fetched_at']}')?.toLocal() ?? DateTime.now(),
          failed: j['stale'] == true);
    } catch (e) {
      lastError = 'Backend: $e';
      debugPrint('Backend fasilitas gagal: $e');
      return null;
    }
  }

  /// Ambil fasilitas sekitar [lat],[lng]. Memakai cache bila masih segar (24 jam)
  /// kecuali [forceRefresh]. Jika jaringan gagal, server cadangan dicoba, lalu
  /// cache lama dipakai dan `failed` bernilai true.
  static Future<FacilityResult> nearby(double lat, double lng,
      {bool forceRefresh = false,
      int radius = radiusM,
      http.Client? client}) async {
    final key = cacheKey(lat, lng, radius: radius);
    final cached = await _readCache(key);
    if (!forceRefresh &&
        cached != null &&
        cached.fetchedAt != null &&
        DateTime.now().difference(cached.fetchedAt!) < cacheTtl) {
      return cached;
    }
    final c = client ?? http.Client();
    try {
      // 1) Lewat backend InaSafe bila server sudah diatur (paling andal di HP).
      final viaBackend = await _fromBackend(c, lat, lng, radius, forceRefresh);
      if (viaBackend != null && (viaBackend.items.isNotEmpty || !viaBackend.failed)) {
        FacilityService.lastError = null;
        if (viaBackend.items.isNotEmpty) await _writeCache(key, viaBackend.items);
        return viaBackend;
      }
      // 2) Langsung ke Overpass, dengan beberapa server cadangan.
      Object? lastErr;
      for (final ep in const [endpoint, mirrorEndpoint, ...extraMirrors]) {
        try {
          final res = await c
              .post(
                Uri.parse(ep),
                headers: {
                  // Overpass meminta identitas aplikasi yang jelas.
                  'User-Agent': 'InaSafe/5 (aplikasi siaga bencana)',
                  'Content-Type': 'application/x-www-form-urlencoded',
                },
                body: {'data': buildQuery(lat, lng, radius: radius)},
              )
              .timeout(const Duration(seconds: 18));
          if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
          final items = parse(jsonDecode(utf8.decode(res.bodyBytes)));
          await _writeCache(key, items);
          FacilityService.lastError = null;
          return FacilityResult(items, fetchedAt: DateTime.now());
        } catch (e) {
          lastErr = e;
          FacilityService.lastError = '${Uri.parse(ep).host}: $e';
          debugPrint('Overpass ($ep) gagal: $e');
        }
      }
      throw lastErr ?? Exception('Overpass gagal');
    } catch (e) {
      if (cached != null) {
        return FacilityResult(cached.items,
            fromCache: true, fetchedAt: cached.fetchedAt, failed: true);
      }
      return const FacilityResult([], failed: true);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Hapus semua cache fasilitas (dipakai "Hapus semua data lokal").
  static Future<void> clearCache() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(_kPrefix)).toList()) {
      await p.remove(k);
    }
  }
}
