import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/models.dart';
import 'package:inasafe/screens/bencana_screen.dart';
import 'package:inasafe/services/bmkg_service.dart';
import 'package:inasafe/services/nowcast_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';

Future<void> _show(WidgetTester t, DisasterType type) async {
  disasterSelectedNotifier.value = type;
  await t.pumpWidget(const MaterialApp(home: BencanaScreen()));
  await t.pumpAndSettle();
}

/// Kartu status (Card) yang memuat [text].
Card _cardOf(WidgetTester t, String text) =>
    t.widget<Card>(find.ancestor(of: find.text(text), matching: find.byType(Card)).first);

Color _tint(Color c) => c.withValues(alpha: 0.12);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    quakeRepo.resetForTest();
    await alertRepo.reset();
  });

  testWidgets('kartu tsunami hijau dari data cache (offline)', (t) async {
    quakeRepo.setStateForTest(
      latest: sampleGempa(potensi: 'Tidak berpotensi tsunami'),
      offline: true,
      lastUpdated: DateTime(2026, 12, 11, 9, 5),
    );
    await _show(t, DisasterType.tsunami);

    final title = 'Gempa terbaru tidak berpotensi tsunami';
    expect(find.text(title), findsOneWidget);
    expect(_cardOf(t, title).color, _tint(Colors.green));
    expect(find.textContaining('Data lama yang tersimpan'), findsOneWidget);
    expect(find.textContaining('09:05'), findsOneWidget);
  });

  testWidgets('kartu tsunami merah bila berpotensi tsunami', (t) async {
    quakeRepo.setStateForTest(
        latest: sampleGempa(potensi: 'Berpotensi tsunami'), offline: false);
    await _show(t, DisasterType.tsunami);
    expect(_cardOf(t, 'Gempa terbaru berpotensi tsunami').color, _tint(Colors.red));
  });

  testWidgets('tsunami tanpa data sama sekali -> abu-abu "belum bisa dicek"', (t) async {
    await _show(t, DisasterType.tsunami);
    expect(find.text('Status tsunami belum bisa dicek'), findsOneWidget);
    expect(_cardOf(t, 'Status tsunami belum bisa dicek').color, _tint(Colors.grey));
  });

  testWidgets('kartu banjir abu-abu saat peringatan gagal dimuat', (t) async {
    alertRepo.setStateForTest(loaded: false, error: 'Tidak dapat mengambil');
    await _show(t, DisasterType.banjir);

    expect(find.text('Peringatan Banjir belum bisa dicek'), findsOneWidget);
    expect(_cardOf(t, 'Peringatan Banjir belum bisa dicek').color, _tint(Colors.grey));
    expect(find.textContaining('Tidak ada peringatan'), findsNothing);
  });

  testWidgets('longsor dan kebakaran juga abu-abu saat gagal', (t) async {
    alertRepo.setStateForTest(loaded: false, error: 'gagal');
    for (final (type, name) in [
      (DisasterType.longsor, 'Longsor'),
      (DisasterType.kebakaran, 'Kebakaran'),
    ]) {
      await _show(t, type);
      expect(find.text('Peringatan $name belum bisa dicek'), findsOneWidget);
      expect(find.textContaining('Tidak ada peringatan'), findsNothing);
    }
  });

  testWidgets('data lama tanpa kecocokan tidak boleh bilang "tidak ada peringatan"',
      (t) async {
    // Pernah dimuat, lalu pembaruan gagal.
    alertRepo.setStateForTest(
        loaded: true,
        alerts: const [],
        error: 'gagal',
        lastUpdated: DateTime(2026, 12, 11, 8, 30));
    await _show(t, DisasterType.banjir);
    expect(find.text('Peringatan Banjir belum bisa dicek'), findsOneWidget);
    expect(find.textContaining('08:30'), findsOneWidget);
    expect(find.textContaining('Tidak ada peringatan'), findsNothing);
  });

  testWidgets('data segar tanpa kecocokan -> hijau', (t) async {
    alertRepo.setStateForTest(
        loaded: true,
        alerts: const [],
        fromCache: false,
        lastUpdated: DateTime(2026, 12, 11, 8, 30));
    await _show(t, DisasterType.banjir);
    const title = 'Tidak ada peringatan dini BMKG terkait Banjir saat ini';
    expect(_cardOf(t, title).color, _tint(Colors.green));
  });

  test('filter kata kunci memisahkan banjir/longsor/kebakaran', () {
    const a = WeatherAlert(
        title: 'Potensi banjir di Jakarta Utara',
        link: 'https://x/1',
        description: 'hujan lebat',
        published: '');
    const b = WeatherAlert(
        title: 'Hujan Lebat di Bandung',
        link: 'https://x/2',
        description: 'waspada tanah longsor',
        published: '');
    const c = WeatherAlert(
        title: 'Angin kencang', link: 'https://x/3', description: '', published: '');
    alertRepo.setStateForTest(loaded: true, alerts: [a, b, c]);
    expect(alertRepo.matching(DisasterType.banjir), [a]);
    expect(alertRepo.matching(DisasterType.longsor), [b]);
    expect(alertRepo.matching(DisasterType.kebakaran), isEmpty);
  });
}
