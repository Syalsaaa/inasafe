import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/family_plan.dart';
import 'package:inasafe/services/profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rencana lama (satu map) dimigrasi menjadi daftar', () async {
    SharedPreferences.setMockInitialValues({
      'family_plan': jsonEncode({'meet_near': 'Lapangan RT'}),
    });
    final l = await ProfileStore.loadPlans();
    expect(l, hasLength(1));
    expect(l.first.values['meet_near'], 'Lapangan RT');
    expect((await ProfileStore.loadPlans()), hasLength(1), reason: 'tidak ganda');
  });

  test('simpan, ubah, hapus', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await ProfileStore.loadPlans(), isEmpty);
    final p = FamilyPlan(
        id: 'a',
        title: 'Rumah',
        updatedAt: DateTime(2026, 12, 1),
        values: const {'route': 'Naik ke bukit'});
    await ProfileStore.upsertPlan(p);
    await ProfileStore.upsertPlan(FamilyPlan(
        id: 'b',
        title: 'Kos',
        updatedAt: DateTime(2026, 12, 2),
        values: const {}));
    var l = await ProfileStore.loadPlans();
    expect(l.map((e) => e.id), ['b', 'a'], reason: 'terbaru di atas');
    await ProfileStore.upsertPlan(p.copyWith(title: 'Rumah Bandung'));
    l = await ProfileStore.loadPlans();
    expect(l, hasLength(2));
    expect(l.firstWhere((e) => e.id == 'a').title, 'Rumah Bandung');
    await ProfileStore.deletePlan('a');
    expect((await ProfileStore.loadPlans()).single.id, 'b');
  });

  test('teks bagikan memuat judul dan hanya isian yang terisi', () {
    final t = FamilyPlan(
            id: 'x',
            title: 'Rumah',
            updatedAt: DateTime(2026),
            values: const {'meet_near': 'Lapangan', 'route': ''})
        .toShareText();
    expect(t, contains('Rumah'));
    expect(t, contains('Titik kumpul dekat rumah: Lapangan'));
    expect(t, isNot(contains('Jalur evakuasi')));
  });
}
