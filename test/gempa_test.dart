import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/gempa.dart';
import 'helpers.dart';

void main() {
  group('Gempa.fromJson', () {
    test('membaca semua kolom BMKG', () {
      final g = Gempa.fromJson(gempaJson());
      expect(g.magnitude, 5.6);
      expect(g.kedalaman, '10 km');
      expect(g.wilayah, contains('Bantul'));
      expect(g.lat, closeTo(-7.70, 1e-9));
      expect(g.lng, closeTo(110.20, 1e-9));
      expect(g.dateTime, isNotNull);
      expect(g.shakemapUrl, 'https://static.bmkg.go.id/20261211.mmi.jpg');
    });

    test('koordinat dari Lintang/Bujur bila Coordinates kosong', () {
      final j = gempaJson()..remove('Coordinates');
      final g = Gempa.fromJson(j);
      expect(g.lat, closeTo(-7.70, 1e-9)); // LS = negatif
      expect(g.lng, closeTo(110.20, 1e-9));
    });

    test('data rusak tidak melempar', () {
      final g = Gempa.fromJson({'Magnitude': 'abc'});
      expect(g.magnitude, 0);
      expect(g.lat, isNull);
      expect(g.shakemapUrl, isNull);
    });
  });

  group('Gempa.tsunami', () {
    test('"Tidak berpotensi tsunami" -> false', () {
      expect(sampleGempa(potensi: 'Tidak berpotensi tsunami').tsunami, isFalse);
    });
    test('"Berpotensi tsunami" -> true', () {
      expect(sampleGempa(potensi: 'Berpotensi tsunami').tsunami, isTrue);
    });
    test('huruf besar/kecil tidak berpengaruh', () {
      expect(sampleGempa(potensi: 'TIDAK BERPOTENSI TSUNAMI').tsunami, isFalse);
      expect(sampleGempa(potensi: 'berpotensi TSUNAMI').tsunami, isTrue);
    });
  });

  group('Gempa.shouldAlert', () {
    final now = DateTime.utc(2026, 12, 11, 10, 0);
    test('M di atas batas dan baru -> ya', () {
      expect(sampleGempa().shouldAlert(5.0, now: now), isTrue);
    });
    test('M di bawah batas -> tidak', () {
      expect(sampleGempa().shouldAlert(6.0, now: now), isFalse);
    });
    test('tsunami selalu ya walau M kecil', () {
      final g = Gempa.fromJson(
          gempaJson(potensi: 'Berpotensi tsunami', magnitude: '4.0'));
      expect(g.shouldAlert(6.0, now: now), isTrue);
    });
    test('gempa lama -> tidak', () {
      expect(sampleGempa().shouldAlert(5.0, now: now.add(const Duration(hours: 6))),
          isFalse);
    });
  });
}
