import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/screens/profile_screen.dart';
import 'package:inasafe/services/profile_store.dart';
import 'package:inasafe/services/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _seed() => {
      'emergency_profile':
          jsonEncode({'name': 'Budi', 'bloodType': 'O', 'notes': 'alergi'}),
      'personal_contacts': [
        jsonEncode({'name': 'Ibu', 'phone': '08123456789'})
      ],
      'prep_checklist': ['Senter dan baterai cadangan'],
      'family_plan': jsonEncode({'meet_near': 'Lapangan RT'}),
      'incident_reports': <String>[],
      'quake_cache': '{}',
      'alert_cache': '{}',
      'facility_cache_-6.20_106.85': '{}',
      'theme_mode': 'dark',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clearAllData mengosongkan profil, kontak, rencana, dan cache', () async {
    SharedPreferences.setMockInitialValues(_seed());
    expect((await ProfileStore.loadProfile()).name, 'Budi');
    expect(await ProfileStore.loadContacts(), hasLength(1));

    final before = localDataResetNotifier.value;
    await SettingsStore.clearAllData();

    final p = await ProfileStore.loadProfile();
    expect(p.name, isEmpty);
    expect(p.notes, isEmpty);
    expect(await ProfileStore.loadContacts(), isEmpty);
    expect(await ProfileStore.loadChecklist(), isEmpty);
    expect(await ProfileStore.loadPlan(), isEmpty);
    expect(await ProfileStore.loadPlans(), isEmpty);
    expect(profileNameNotifier.value, isEmpty);
    expect(localDataResetNotifier.value, before + 1);

    final prefs = await SharedPreferences.getInstance();
    for (final k in ['quake_cache', 'alert_cache', 'facility_cache_-6.20_106.85']) {
      expect(prefs.containsKey(k), isFalse, reason: k);
    }
    // Pengaturan tampilan bukan data pribadi: tidak ikut dihapus.
    expect(prefs.getString('theme_mode'), 'dark');
  });

  testWidgets('tab Profil kosong setelah hapus data dan tidak menyimpan data lama',
      (tester) async {
    SharedPreferences.setMockInitialValues(_seed());
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    TextField field(String label) => tester.widget<TextField>(
          find.byWidgetPredicate(
              (w) => w is TextField && w.decoration?.labelText == label),
        );
    expect(field('Nama lengkap').controller!.text, 'Budi');
    expect(find.text('Ibu'), findsOneWidget);

    await tester.runAsync(SettingsStore.clearAllData);
    await tester.pumpAndSettle();

    expect(field('Nama lengkap').controller!.text, isEmpty);
    expect(field('Catatan medis (alergi, penyakit)').controller!.text, isEmpty);
    expect(find.text('Ibu'), findsNothing);
    expect(find.textContaining('Belum ada kontak'), findsOneWidget);

    // Menyimpan setelah reset tidak boleh memunculkan data lama.
    final save = find.text('Simpan Profil');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final saved = await tester.runAsync(ProfileStore.loadProfile);
    expect(saved!.name, isEmpty);
    expect(saved.notes, isEmpty);
    expect(await tester.runAsync(ProfileStore.loadContacts), isEmpty);
  });
}
