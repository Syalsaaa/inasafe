import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Sumber: Open-Meteo (open-meteo.com). Kualitas udara: CAMS / Open-Meteo.

class Place {
  final String name;
  final double lat;
  final double lng;
  const Place(this.name, this.lat, this.lng);
}

class DayForecast {
  final DateTime date;
  final int code;
  final double tMax;
  final double tMin;
  final double rainMm;
  final int rainProb;
  const DayForecast({
    required this.date,
    required this.code,
    required this.tMax,
    required this.tMin,
    required this.rainMm,
    required this.rainProb,
  });

  Map<String, dynamic> toJson() => {
        'd': date.toIso8601String(),
        'c': code,
        'tx': tMax,
        'tn': tMin,
        'r': rainMm,
        'p': rainProb,
      };

  factory DayForecast.fromJson(Map<String, dynamic> j) => DayForecast(
        date: DateTime.parse(j['d'] as String),
        code: (j['c'] as num).toInt(),
        tMax: _d(j['tx']),
        tMin: _d(j['tn']),
        rainMm: _d(j['r']),
        rainProb: (j['p'] as num).toInt(),
      );
}

class WeatherData {
  final double temp;
  final double feels;
  final int humidity;
  final double windKmh;
  final int code;
  final double precipitation;
  final List<DayForecast> days;

  /// Kapan data ini diambil dari Open-Meteo, dan apakah ini salinan tersimpan
  /// (jaringan gagal) -- ditampilkan ke pengguna agar tidak dikira data terkini.
  final DateTime fetchedAt;
  final bool fromCache;
  const WeatherData({
    required this.temp,
    required this.feels,
    required this.humidity,
    required this.windKmh,
    required this.code,
    required this.precipitation,
    required this.days,
    required this.fetchedAt,
    this.fromCache = false,
  });

  WeatherData asCached() => WeatherData(
      temp: temp,
      feels: feels,
      humidity: humidity,
      windKmh: windKmh,
      code: code,
      precipitation: precipitation,
      days: days,
      fetchedAt: fetchedAt,
      fromCache: true);

  Map<String, dynamic> toJson() => {
        't': temp,
        'f': feels,
        'h': humidity,
        'w': windKmh,
        'c': code,
        'p': precipitation,
        'days': days.map((d) => d.toJson()).toList(),
        'at': fetchedAt.toIso8601String(),
      };

  factory WeatherData.fromJson(Map<String, dynamic> j) => WeatherData(
        temp: _d(j['t']),
        feels: _d(j['f']),
        humidity: (j['h'] as num).toInt(),
        windKmh: _d(j['w']),
        code: (j['c'] as num).toInt(),
        precipitation: _d(j['p']),
        days: (j['days'] as List)
            .map((e) => DayForecast.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        fetchedAt: DateTime.parse(j['at'] as String),
        fromCache: true,
      );
}

class AirData {
  final int? usAqi;
  final double? pm25;
  final double? pm10;
  final DateTime? fetchedAt;
  final bool fromCache;
  const AirData(
      {this.usAqi, this.pm25, this.pm10, this.fetchedAt, this.fromCache = false});

  Map<String, dynamic> toJson() => {
        'a': usAqi,
        'p25': pm25,
        'p10': pm10,
        'at': fetchedAt?.toIso8601String(),
      };

  factory AirData.fromJson(Map<String, dynamic> j) => AirData(
        usAqi: (j['a'] as num?)?.toInt(),
        pm25: (j['p25'] as num?)?.toDouble(),
        pm10: (j['p10'] as num?)?.toDouble(),
        fetchedAt: DateTime.tryParse((j['at'] ?? '') as String),
        fromCache: true,
      );
}

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;

class WeatherService {
  static Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final res = await http.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<WeatherData> fetchWeather(double lat, double lng) async {
    final j = await _getJson(Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$lat',
      'longitude': '$lng',
      'current':
          'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m',
      'daily':
          'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '7',
    }));
    final c = j['current'] as Map<String, dynamic>;
    final d = j['daily'] as Map<String, dynamic>;
    final times = (d['time'] as List).cast<String>();
    final codes = d['weather_code'] as List;
    final tmax = d['temperature_2m_max'] as List;
    final tmin = d['temperature_2m_min'] as List;
    final rain = d['precipitation_sum'] as List;
    final prob = d['precipitation_probability_max'] as List;
    final days = <DayForecast>[
      for (var i = 0; i < times.length; i++)
        DayForecast(
          date: DateTime.parse(times[i]),
          code: (codes[i] as num?)?.toInt() ?? 0,
          tMax: _d(tmax[i]),
          tMin: _d(tmin[i]),
          rainMm: _d(rain[i]),
          rainProb: (prob[i] as num?)?.toInt() ?? 0,
        ),
    ];
    return WeatherData(
      temp: _d(c['temperature_2m']),
      feels: _d(c['apparent_temperature']),
      humidity: (c['relative_humidity_2m'] as num?)?.toInt() ?? 0,
      windKmh: _d(c['wind_speed_10m']),
      code: (c['weather_code'] as num?)?.toInt() ?? 0,
      precipitation: _d(c['precipitation']),
      days: days,
      fetchedAt: DateTime.now(),
    );
  }

  static Future<AirData> fetchAir(double lat, double lng) async {
    final j = await _getJson(
        Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
      'latitude': '$lat',
      'longitude': '$lng',
      'current': 'us_aqi,pm2_5,pm10',
      'timezone': 'auto',
    }));
    final c = j['current'] as Map<String, dynamic>;
    return AirData(
      usAqi: (c['us_aqi'] as num?)?.round(),
      pm25: (c['pm2_5'] as num?)?.toDouble(),
      pm10: (c['pm10'] as num?)?.toDouble(),
      fetchedAt: DateTime.now(),
    );
  }

  // ---- Cache: dipakai HANYA bila jaringan gagal, dan selalu diberi label. ----
  static const _kW = 'weather_cache';
  static const _kA = 'air_cache';
  static const maxCacheAge = Duration(hours: 12);

  static bool _near(Map<String, dynamic> m, double lat, double lng) =>
      ((m['lat'] as num).toDouble() - lat).abs() < 0.1 &&
      ((m['lng'] as num).toDouble() - lng).abs() < 0.1;

  /// Cuaca untuk koordinat: jaringan dulu; bila gagal, salinan tersimpan
  /// (<12 jam, lokasi berdekatan) berlabel fromCache; bila tidak ada, lempar error.
  static Future<WeatherData> weather(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final w = await fetchWeather(lat, lng);
      await prefs.setString(
          _kW, jsonEncode({'lat': lat, 'lng': lng, 'data': w.toJson()}));
      return w;
    } catch (_) {
      final cached = _readCache(prefs.getString(_kW), lat, lng,
          (j) => WeatherData.fromJson(j), (w) => w.fetchedAt);
      if (cached != null) return cached;
      rethrow;
    }
  }

  static Future<AirData> air(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final a = await fetchAir(lat, lng);
      await prefs.setString(
          _kA, jsonEncode({'lat': lat, 'lng': lng, 'data': a.toJson()}));
      return a;
    } catch (_) {
      final cached = _readCache(prefs.getString(_kA), lat, lng,
          (j) => AirData.fromJson(j), (a) => a.fetchedAt);
      if (cached != null) return cached;
      rethrow;
    }
  }

  static T? _readCache<T>(String? raw, double lat, double lng,
      T Function(Map<String, dynamic>) parse, DateTime? Function(T) at) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      if (!_near(m, lat, lng)) return null;
      final v = parse(Map<String, dynamic>.from(m['data'] as Map));
      final t = at(v);
      if (t == null || DateTime.now().difference(t) > maxCacheAge) return null;
      return v;
    } catch (_) {
      return null;
    }
  }
}

// ---------------------------------------------------------------------
// Pemetaan kode cuaca WMO -> teks & ikon
// ---------------------------------------------------------------------
class WeatherInfo {
  final String label;
  final IconData icon;
  const WeatherInfo(this.label, this.icon);
}

WeatherInfo weatherInfo(int code) {
  if (code == 0) return const WeatherInfo('Cerah', Icons.wb_sunny);
  if (code == 1) return const WeatherInfo('Cerah berawan', Icons.wb_sunny);
  if (code == 2) return const WeatherInfo('Berawan sebagian', Icons.wb_cloudy);
  if (code == 3) return const WeatherInfo('Mendung', Icons.cloud);
  if (code == 45 || code == 48) {
    return const WeatherInfo('Berkabut', Icons.blur_on);
  }
  if (code >= 51 && code <= 57) {
    return const WeatherInfo('Gerimis', Icons.grain);
  }
  if (code == 61 || code == 80) {
    return const WeatherInfo('Hujan ringan', Icons.umbrella);
  }
  if (code == 63 || code == 81) {
    return const WeatherInfo('Hujan sedang', Icons.umbrella);
  }
  if (code == 65 || code == 82 || (code >= 66 && code <= 67)) {
    return const WeatherInfo('Hujan lebat', Icons.umbrella);
  }
  if (code >= 95) {
    return const WeatherInfo('Badai petir', Icons.thunderstorm);
  }
  return const WeatherInfo('Berawan', Icons.cloud);
}

// ---------------------------------------------------------------------
// Klasifikasi curah hujan harian (mm/hari)
// ---------------------------------------------------------------------
String rainLabel(double mm) {
  if (mm < 1) return 'Tidak hujan';
  if (mm < 5) return 'Hujan sangat ringan';
  if (mm < 20) return 'Hujan ringan';
  if (mm < 50) return 'Hujan sedang';
  if (mm < 100) return 'Hujan lebat';
  if (mm < 150) return 'Hujan sangat lebat';
  return 'Hujan ekstrem';
}

class RainIndicator {
  final int level;
  final String title;
  final String text;
  final Color color;
  const RainIndicator(this.level, this.title, this.text, this.color);
}

/// Indikator sederhana dari prakiraan hujan 3 hari. BUKAN prakiraan banjir resmi.
RainIndicator rainIndicator(List<DayForecast> days) {
  var maxRain = 0.0;
  for (final d in days.take(3)) {
    if (d.rainMm > maxRain) maxRain = d.rainMm;
  }
  if (maxRain >= 100) {
    return RainIndicator(
        3,
        'Siaga hujan sangat lebat',
        'Hujan sangat lebat/ekstrem diperkirakan (hingga ${maxRain.toStringAsFixed(0)} mm/hari). '
            'Waspadai banjir dan longsor. Ikuti arahan BPBD dan peringatan resmi BMKG.',
        Colors.red);
  }
  if (maxRain >= 50) {
    return RainIndicator(
        2,
        'Waspada hujan lebat',
        'Hujan lebat diperkirakan (hingga ${maxRain.toStringAsFixed(0)} mm/hari). '
            'Waspadai genangan dan banjir di daerah rawan, siapkan tas siaga.',
        Colors.deepOrange);
  }
  if (maxRain >= 20) {
    return RainIndicator(
        1,
        'Perhatian hujan sedang',
        'Hujan sedang diperkirakan (hingga ${maxRain.toStringAsFixed(0)} mm/hari). '
            'Pantau perkembangan cuaca.',
        Colors.amber.shade800);
  }
  return RainIndicator(0, 'Tidak ada hujan lebat diprakirakan',
      'Prakiraan 3 hari ke depan tidak menunjukkan hujan lebat. Prakiraan bisa meleset, tetap pantau BMKG.',
      Colors.green);
}

// ---------------------------------------------------------------------
// Kategori AQI (skala US AQI)
// ---------------------------------------------------------------------
class AqiInfo {
  final String label;
  final Color color;
  final String advice;
  const AqiInfo(this.label, this.color, this.advice);
}

AqiInfo aqiInfo(int v) {
  if (v <= 50) {
    return const AqiInfo('Baik', Color(0xFF2E7D32),
        'Kualitas udara baik. Aman untuk beraktivitas di luar ruangan.');
  }
  if (v <= 100) {
    return AqiInfo('Sedang', Colors.amber.shade800,
        'Dapat diterima. Kelompok yang sangat sensitif sebaiknya mengurangi aktivitas berat di luar.');
  }
  if (v <= 150) {
    return const AqiInfo('Tidak sehat bagi kelompok sensitif', Colors.orange,
        'Anak-anak, lansia, dan penderita asma/jantung sebaiknya membatasi aktivitas di luar. Pertimbangkan memakai masker.');
  }
  if (v <= 200) {
    return const AqiInfo('Tidak sehat', Colors.red,
        'Kurangi aktivitas di luar ruangan. Gunakan masker (N95/KN95 bila ada) saat keluar.');
  }
  if (v <= 300) {
    return const AqiInfo('Sangat tidak sehat', Color(0xFF8E24AA),
        'Hindari aktivitas di luar ruangan. Tutup jendela, gunakan masker bila harus keluar.');
  }
  return const AqiInfo('Berbahaya', Color(0xFF7B1F1F),
      'Tetap di dalam ruangan dengan jendela tertutup. Cari bantuan medis bila sesak napas.');
}
