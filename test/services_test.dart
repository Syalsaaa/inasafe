import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inasafe/models/models.dart';
import 'package:inasafe/services/api_client.dart';
import 'package:inasafe/services/facility_service.dart';
import 'package:inasafe/services/quake_notifier.dart';
import 'package:inasafe/services/remote_reports.dart';
import 'package:inasafe/services/settings_store.dart';
import 'package:inasafe/services/sms_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SmsService', () {
    const body = 'DARURAT (Gempa)\nNama: Budi Santoso\nLokasi: https://maps.google.com/?q=1,2';
    test('Android memakai ? dan spasi jadi %20 (bukan +)', () {
      final u = SmsService.buildUri('0812,0813', body,
          platform: TargetPlatform.android);
      expect(u.toString(), startsWith('sms:0812,0813?body='));
      expect(u.toString(), contains('Budi%20Santoso'));
      expect(u.toString(), isNot(contains('+')));
    });
    test('iOS memakai & sebagai pemisah', () {
      final u = SmsService.buildUri('0812', body, platform: TargetPlatform.iOS);
      expect(u.toString(), startsWith('sms:0812&body='));
    });
    test('isi pesan bisa dibaca kembali utuh', () {
      final u = SmsService.buildUri('0812', body, platform: TargetPlatform.android);
      final enc = u.toString().split('body=').last;
      expect(Uri.decodeComponent(enc), body);
    });
    test('pesan terlalu panjang diganti versi ringkas', () {
      final long = 'x' * (SmsService.maxBodyLength + 1);
      expect(SmsService.pickBody(long, 'ringkas'), 'ringkas');
      expect(SmsService.pickBody('pendek', 'ringkas'), 'pendek');
    });
  });

  group('FacilityService.parse', () {
    test('mengklasifikasi tipe, memakai center untuk way, dan membuang yang tak dikenal', () {
      final items = FacilityService.parse({
        'elements': [
          {'type': 'node', 'lat': -6.2, 'lon': 106.8, 'tags': {'amenity': 'hospital', 'name': 'RSUD Contoh', 'phone': '021123'}},
          {'type': 'way', 'center': {'lat': -6.21, 'lon': 106.81}, 'tags': {'amenity': 'clinic', 'name': 'Puskesmas Kecamatan X'}},
          {'type': 'node', 'lat': -6.22, 'lon': 106.82, 'tags': {'amenity': 'clinic', 'name': 'Klinik Swasta'}},
          {'type': 'node', 'lat': -6.23, 'lon': 106.83, 'tags': {'amenity': 'fire_station'}},
          {'type': 'node', 'lat': -6.24, 'lon': 106.84, 'tags': {'office': 'government', 'name': 'Kantor BPBD Kota'}},
          {'type': 'node', 'lat': -6.25, 'lon': 106.85, 'tags': {'emergency': 'assembly_point', 'name': 'Lapangan'}},
          {'type': 'node', 'tags': {'amenity': 'hospital'}},
        ]
      });
      expect(items.map((e) => e.type), [
        FacilityType.rumahSakit,
        FacilityType.puskesmas,
        FacilityType.klinik,
        FacilityType.damkar,
        FacilityType.bpbd,
        FacilityType.evakuasi,
      ]);
      expect(items.first.phone, '021123');
      expect(items[3].name, FacilityType.damkar.label, reason: 'tanpa nama OSM -> label jenis');
      expect(items.every((f) => !f.verified), isTrue);
    });
  });

  group('FacilityService.nearby (cache)', () {
    final osm = jsonEncode({
      'elements': [
        {'type': 'node', 'lat': -6.2, 'lon': 106.8, 'tags': {'amenity': 'hospital', 'name': 'RSUD Contoh'}}
      ]
    });

    test('hasil disimpan; jaringan gagal -> pakai cache dan failed=true', () async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      final r1 = await withClient(
          () => FacilityService.nearby(-6.2088, 106.8456, forceRefresh: true),
          (req) async {
        calls++;
        expect(req.url.host, 'overpass-api.de');
        return http.Response(osm, 200);
      });
      expect(r1.items, hasLength(1));
      expect(r1.failed, isFalse);

      final r2 = await withClient(
          () => FacilityService.nearby(-6.2088, 106.8456, forceRefresh: true),
          (req) async => throw Exception('offline'));
      expect(r2.items, hasLength(1));
      expect(r2.fromCache, isTrue);
      expect(r2.failed, isTrue);

      // Cache masih segar: tidak memanggil jaringan sama sekali.
      final before = calls;
      final r3 = await withClient(
          () => FacilityService.nearby(-6.2088, 106.8456),
          (req) async {
        calls++;
        return http.Response(osm, 200);
      });
      expect(calls, before);
      expect(r3.fromCache, isTrue);
      expect(r3.failed, isFalse);
    });

    test('lewat backend InaSafe: fasilitas database admin ikut terbaca', () async {
      SharedPreferences.setMockInitialValues({});
      ApiClient.baseUrlOverride = 'http://192.168.1.10:4000';
      addTearDown(() => ApiClient.baseUrlOverride = null);
      final r = await withClient(
          () => FacilityService.nearby(0.5071, 101.4478, forceRefresh: true),
          (req) async {
        expect(req.url.host, '192.168.1.10');
        expect(req.url.path, '/api/geo/facilities');
        return http.Response(
            jsonEncode({
              'items': [
                {
                  'name': 'BPBD Provinsi Riau',
                  'type': 'bpbd',
                  'lat': 0.5071,
                  'lng': 101.4478,
                  'phone': '0761-857000',
                  'address': null,
                  'source': 'Database InaSafe (admin)',
                  'verified': true,
                }
              ],
              'cached': false,
              'stale': false,
              'fetched_at': '2026-12-18T04:00:00.000Z',
            }),
            200);
      });
      expect(r.items, hasLength(1));
      expect(r.items.single.type, FacilityType.bpbd);
      expect(r.items.single.verified, isTrue);
      expect(r.failed, isFalse);
    });

    test('gagal tanpa cache -> daftar kosong dengan failed=true', () async {
      SharedPreferences.setMockInitialValues({});
      final r = await withClient(
          () => FacilityService.nearby(1.0, 100.0), (req) async => http.Response('', 429));
      expect(r.items, isEmpty);
      expect(r.failed, isTrue);
    });

    test('query memuat radius 5 km dan koordinat', () {
      final q = FacilityService.buildQuery(-6.2, 106.8);
      expect(q, contains('around:5000,-6.2,106.8'));
    });
  });

  group('QuakeNotifier.checkAndNotify', () {
    // Gempa uji dibuat "baru" relatif terhadap jam saat ini.
    String bodyNow({String potensi = 'Tidak berpotensi tsunami', String mag = '5.6'}) {
      final j = gempaJson(
          potensi: potensi,
          magnitude: mag,
          dateTime: DateTime.now().toUtc().toIso8601String());
      return jsonEncode({'Infogempa': {'gempa': j}});
    }

    test('tidak ada notifikasi ganda untuk gempa yang sama', () async {
      SharedPreferences.setMockInitialValues(
          {'quake_notif_enabled': true, 'quake_notif_min_mag': 5.0});
      var shown = 0;
      for (var i = 0; i < 3; i++) {
        final ok = await withClient(
            () => QuakeNotifier.checkAndNotify(show: (g) async => shown++),
            (r) async => http.Response(bodyNow(), 200));
        expect(ok, isTrue);
      }
      expect(shown, 1);
    });

    test('dinonaktifkan -> tidak memanggil jaringan atau notifikasi', () async {
      SharedPreferences.setMockInitialValues({'quake_notif_enabled': false});
      var shown = 0;
      var net = 0;
      await withClient(
          () => QuakeNotifier.checkAndNotify(show: (g) async => shown++),
          (r) async {
        net++;
        return http.Response(bodyNow(), 200);
      });
      expect(shown, 0);
      expect(net, 0);
    });

    test('batas magnitudo dihormati; tsunami selalu diberitahukan', () async {
      SharedPreferences.setMockInitialValues(
          {'quake_notif_enabled': true, 'quake_notif_min_mag': 6.0});
      var shown = 0;
      await withClient(
          () => QuakeNotifier.checkAndNotify(show: (g) async => shown++),
          (r) async => http.Response(bodyNow(mag: '5.6'), 200));
      expect(shown, 0);
      await withClient(
          () => QuakeNotifier.checkAndNotify(show: (g) async => shown++),
          (r) async => http.Response(
              bodyNow(mag: '4.5', potensi: 'Berpotensi tsunami'), 200));
      expect(shown, 1);
    });

    test('jaringan gagal -> false agar dicoba ulang', () async {
      SharedPreferences.setMockInitialValues({'quake_notif_enabled': true});
      final ok = await withClient(
          () => QuakeNotifier.checkAndNotify(show: (g) async {}),
          (r) async => throw Exception('offline'));
      expect(ok, isFalse);
    });

    test('kunci anti-ganda dibagi dengan dialog di aplikasi', () async {
      SharedPreferences.setMockInitialValues({'quake_notif_enabled': true});
      final g = sampleGempa();
      await SettingsStore.setLastQuakeAlert(g.alertKey);
      var shown = 0;
      final j = gempaJson(dateTime: g.dateTime!.toIso8601String());
      await withClient(
          () => QuakeNotifier.checkAndNotify(show: (x) async => shown++),
          (r) async => http.Response(
              jsonEncode({'Infogempa': {'gempa': j}}), 200));
      expect(shown, 0);
    });
  });

  test('RemoteReports.newId menghasilkan UUID v4 yang valid dan unik', () {
    final re = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    final ids = {for (var i = 0; i < 200; i++) RemoteReports.newId()};
    expect(ids, hasLength(200));
    expect(ids.every(re.hasMatch), isTrue);
  });

  test('IncidentReport membaca photo_urls dan tidak memuat nama pelapor dari view publik', () {
    final r = IncidentReport.fromSupabase({
      'id': 'a',
      'disaster_type_id': 1,
      'location_text': 'Jl. X',
      'description': 'Air naik setinggi lutut',
      'created_at': '2026-12-11T10:00:00Z',
      'status': 'terverifikasi',
      'photo_urls': ['u/a/1.jpg'],
    });
    expect(r.photoPaths, ['u/a/1.jpg']);
    expect(r.reporterName, isNull);
    expect(IncidentReport.fromJson(r.toJson()).photoPaths, ['u/a/1.jpg']);
  });
}
