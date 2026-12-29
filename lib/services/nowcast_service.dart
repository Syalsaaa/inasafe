import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'package:xml/xml.dart';
import 'geocoding_service.dart' show normalizeRegionName;

/// Sumber: Peringatan Dini Cuaca (Nowcast) BMKG, format CAP.
/// https://data.bmkg.go.id/peringatan-dini-cuaca/
class WeatherAlert {
  final String title;
  final String link;
  final String description;
  final String published;
  const WeatherAlert({
    required this.title,
    required this.link,
    required this.description,
    required this.published,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'link': link,
        'description': description,
        'published': published,
      };

  factory WeatherAlert.fromJson(Map<String, dynamic> j) => WeatherAlert(
        title: (j['title'] ?? '').toString(),
        link: (j['link'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        published: (j['published'] ?? '').toString(),
      );
}

class CapDetail {
  final String event;
  final String headline;
  final String description;
  final String effective;
  final String expires;
  final String sender;
  final String web;

  /// Wilayah yang terdampak (areaDesc pada CAP).
  final String area;
  const CapDetail({
    required this.event,
    required this.headline,
    required this.description,
    required this.effective,
    required this.expires,
    required this.sender,
    required this.web,
    this.area = '',
  });
}

String _https(String u) =>
    u.startsWith('http://') ? u.replaceFirst('http://', 'https://') : u;

class NowcastService {
  static const feedUrl = 'https://www.bmkg.go.id/alerts/nowcast/id';

  static Future<List<WeatherAlert>> list() async {
    final res = await http
        .get(Uri.parse(feedUrl))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final doc = XmlDocument.parse(utf8.decode(res.bodyBytes));
    String t(XmlElement e, String n) =>
        e.getElement(n)?.innerText.trim() ?? '';
    return doc
        .findAllElements('item')
        .map((e) => WeatherAlert(
              title: t(e, 'title'),
              link: _https(t(e, 'link')),
              description: t(e, 'description'),
              published: t(e, 'pubDate'),
            ))
        .where((a) => a.title.isNotEmpty)
        .toList();
  }

  static Future<CapDetail> detail(String url) async {
    final res = await http
        .get(Uri.parse(_https(url)))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final doc = XmlDocument.parse(utf8.decode(res.bodyBytes));
    String t(String n) =>
        doc.findAllElements(n).firstOrNull?.innerText.trim() ?? '';
    return CapDetail(
      event: t('event'),
      headline: t('headline'),
      description: t('description'),
      effective: t('effective'),
      expires: t('expires'),
      sender: t('senderName'),
      web: _https(t('web')),
      area: t('areaDesc'),
    );
  }
}

/// Kata kunci untuk menyaring peringatan dini cuaca BMKG (nowcast) ke jenis
/// bencana. Nowcast BMKG pada dasarnya peringatan cuaca ekstrem (hujan lebat,
/// petir, angin kencang), jadi kata "banjir"/"longsor"/"kebakaran" memang tidak
/// selalu muncul. Hasil kosong BUKAN jaminan aman.
const hazardKeywords = <DisasterType, List<String>>{
  DisasterType.banjir: ['banjir', 'genangan'],
  DisasterType.longsor: ['longsor', 'tanah bergerak'],
  DisasterType.kebakaran: ['kebakaran', 'karhutla', 'titik panas'],
};

class AlertRepository extends ChangeNotifier {
  static const _kCache = 'alert_cache';

  List<WeatherAlert> alerts = [];

  /// Ada data (baru ATAU tersimpan) yang bisa ditampilkan.
  bool loaded = false;
  bool loading = false;

  /// true bila datanya baru dimuat dari penyimpanan dan belum berhasil
  /// diperbarui dari BMKG sejak aplikasi dibuka.
  bool fromCache = false;
  String? error;

  /// Kapan data ini terakhir berhasil diambil dari BMKG.
  DateTime? lastUpdated;
  Timer? _timer;
  final Map<String, Future<CapDetail>> _details = {};

  /// Data bisa dipercaya sebagai kondisi terkini hanya bila pengambilan
  /// terakhir berhasil.
  bool get fresh => loaded && !fromCache && error == null;

  void start() {
    _bootstrap();
    _timer ??= Timer.periodic(const Duration(minutes: 10), (_) => refresh());
  }

  Future<void> _bootstrap() async {
    if (!loaded) await loadCache();
    await refresh();
  }

  /// Peringatan yang cocok dengan kata kunci jenis bencana.
  List<WeatherAlert> matching(DisasterType t) {
    final kw = hazardKeywords[t] ?? const [];
    return alerts.where((a) {
      final text = '${a.title} ${a.description}'.toLowerCase();
      return kw.any(text.contains);
    }).toList();
  }

  /// Peringatan yang menyebut salah satu nama wilayah (provinsi/kota/kecamatan
  /// hasil reverse geocoding). Pencocokan teks sederhana pada judul+deskripsi
  /// BMKG: hasil kosong BUKAN jaminan aman, hanya berarti tidak ada yang menyebut
  /// wilayahmu secara eksplisit.
  List<WeatherAlert> forRegions(Iterable<String?> names) {
    final keys = names
        .whereType<String>()
        .map(normalizeRegionName)
        .where((k) => k.length >= 3)
        .toSet();
    if (keys.isEmpty) return const [];
    return alerts.where((a) {
      final text = '${a.title} ${a.description}'.toLowerCase();
      return keys.any(text.contains);
    }).toList();
  }

  /// Detail CAP (wilayah, waktu berlaku), di-cache per tautan.
  Future<CapDetail> detail(String link) =>
      _details.putIfAbsent(link, () async {
        try {
          return await NowcastService.detail(link);
        } catch (_) {
          _details.remove(link);
          rethrow;
        }
      });

  Future<void> loadCache() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_kCache);
      if (s == null) return;
      final m = jsonDecode(s) as Map<String, dynamic>;
      alerts = (m['items'] as List)
          .map((e) => WeatherAlert.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      lastUpdated = DateTime.tryParse(m['time'] as String? ?? '');
      loaded = true;
      fromCache = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveCache() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _kCache,
          jsonEncode({
            'time': DateTime.now().toIso8601String(),
            'items': alerts.map((a) => a.toJson()).toList(),
          }));
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      alerts = await NowcastService.list();
      loaded = true;
      fromCache = false;
      lastUpdated = DateTime.now();
      await _saveCache();
    } catch (_) {
      error = 'Tidak dapat mengambil peringatan dini BMKG. Periksa koneksi internet.';
    }
    loading = false;
    notifyListeners();
  }

  /// Menghapus data tersimpan dan memuat ulang keadaan awal.
  Future<void> reset() async {
    alerts = [];
    loaded = false;
    fromCache = false;
    error = null;
    lastUpdated = null;
    _details.clear();
    notifyListeners();
  }

  /// Hanya untuk test: mengatur keadaan tanpa jaringan.
  @visibleForTesting
  void setStateForTest({
    List<WeatherAlert>? alerts,
    bool? loaded,
    bool? loading,
    bool? fromCache,
    String? error,
    DateTime? lastUpdated,
  }) {
    this.alerts = alerts ?? this.alerts;
    this.loaded = loaded ?? this.loaded;
    this.loading = loading ?? this.loading;
    this.fromCache = fromCache ?? this.fromCache;
    this.error = error;
    this.lastUpdated = lastUpdated ?? this.lastUpdated;
    notifyListeners();
  }
}

final alertRepo = AlertRepository();

/// Dipakai untuk membuka tab tertentu di layar Cuaca (0 cuaca, 1 udara, 2 peringatan).
final conditionTabNotifier = ValueNotifier<int>(0);
