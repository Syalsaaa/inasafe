/// Data gempa dari BMKG (data.bmkg.go.id). Wajib mencantumkan BMKG sebagai sumber.
class Gempa {
  final String tanggal;
  final String jam;
  final DateTime? dateTime;
  final double magnitude;
  final String kedalaman;
  final String wilayah;
  final String potensi;
  final String dirasakan;
  final String shakemap;
  final double? lat;
  final double? lng;

  const Gempa({
    required this.tanggal,
    required this.jam,
    required this.dateTime,
    required this.magnitude,
    required this.kedalaman,
    required this.wilayah,
    required this.potensi,
    required this.dirasakan,
    required this.shakemap,
    required this.lat,
    required this.lng,
  });

  bool get tsunami {
    final p = potensi.toLowerCase();
    return p.contains('berpotensi tsunami') && !p.contains('tidak berpotensi');
  }

  /// Kunci unik gempa ini untuk mencegah peringatan ganda (dipakai bersama oleh
  /// dialog di aplikasi dan notifikasi latar belakang).
  String get alertKey =>
      '$tanggal|$jam|$magnitude|${lat ?? ''}|${lng ?? ''}|$wilayah';

  /// Gempa baru (dalam [maxAge]) yang layak diberitahukan: magnitudo di atas
  /// batas pengguna, atau berpotensi tsunami.
  bool shouldAlert(double minMagnitude,
      {Duration maxAge = const Duration(minutes: 180), DateTime? now}) {
    final t = dateTime;
    if (t == null) return false;
    final age = (now ?? DateTime.now()).toUtc().difference(t.toUtc()).abs();
    return age < maxAge && (magnitude >= minMagnitude || tsunami);
  }

  String? get shakemapUrl =>
      shakemap.isEmpty ? null : 'https://static.bmkg.go.id/$shakemap';

  factory Gempa.fromJson(Map<String, dynamic> j) {
    String s(dynamic v) => v?.toString() ?? '';

    String? coord;
    if (j['Coordinates'] != null) {
      coord = j['Coordinates'].toString();
    } else if (j['point'] is Map &&
        (j['point'] as Map)['coordinates'] != null) {
      coord = (j['point'] as Map)['coordinates'].toString();
    }

    double? lat;
    double? lng;
    if (coord != null) {
      final p = coord.split(',');
      if (p.length >= 2) {
        lat = double.tryParse(p[0].trim());
        lng = double.tryParse(p[1].trim());
      }
    }
    lat ??= _deg(s(j['Lintang']), 'LS');
    lng ??= _deg(s(j['Bujur']), 'BB');

    return Gempa(
      tanggal: s(j['Tanggal']),
      jam: s(j['Jam']),
      dateTime: DateTime.tryParse(s(j['DateTime'])),
      magnitude: double.tryParse(s(j['Magnitude'])) ?? 0,
      kedalaman: s(j['Kedalaman']),
      wilayah: s(j['Wilayah']),
      potensi: s(j['Potensi']),
      dirasakan: s(j['Dirasakan']),
      shakemap: s(j['Shakemap']),
      lat: lat,
      lng: lng,
    );
  }
}

/// Contoh: "7.45 LS" -> -7.45 ; "110.2 BT" -> 110.2
double? _deg(String v, String negSuffix) {
  final parts = v.trim().split(' ');
  if (parts.isEmpty) return null;
  final n = double.tryParse(parts.first);
  if (n == null) return null;
  return v.toUpperCase().contains(negSuffix) ? -n : n;
}
