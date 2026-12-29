import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/models.dart';
import 'package:inasafe/services/facility_service.dart';
import 'package:inasafe/services/geocoding_service.dart';
import 'package:inasafe/services/report_status_watcher.dart';
import 'package:inasafe/widgets/facility_widgets.dart';
import 'package:inasafe/widgets/illustrations.dart';
import 'package:latlong2/latlong.dart';

IncidentReport _r(String id, ReportStatus s) => IncidentReport(
    id: id,
    type: DisasterType.banjir,
    locationText: 'x',
    description: 'deskripsi uji',
    time: DateTime(2026, 12, 1),
    status: s);

void main() {
  group('PlaceInfo / normalizeRegionName', () {
    test('fromNominatim mengambil provinsi, kota, kecamatan', () {
      final p = PlaceInfo.fromNominatim({
        'address': {
          'state': 'Jawa Barat',
          'city': 'Bandung',
          'suburb': 'Coblong',
        }
      });
      expect(p!.province, 'Jawa Barat');
      expect(p.city, 'Bandung');
      expect(p.district, 'Coblong');
    });

    test('alamat kosong / format salah -> null', () {
      expect(PlaceInfo.fromNominatim({'address': {}}), isNull);
      expect(PlaceInfo.fromNominatim('bukan map'), isNull);
    });

    test('normalizeRegionName membuang awalan administratif', () {
      expect(normalizeRegionName('Kota Bandung'), 'bandung');
      expect(normalizeRegionName('Kabupaten Bantul'), 'bantul');
      expect(normalizeRegionName('Daerah Khusus Ibukota Jakarta'), 'jakarta');
    });
  });

  group('FacilityService', () {
    test('dialable hanya menerima nomor yang masuk akal', () {
      expect(FacilityService.dialable(null), isNull);
      expect(FacilityService.dialable('12'), isNull);
      expect(FacilityService.dialable('+62 21 123 456'), '+6221123456');
      expect(FacilityService.dialable('021123456; 021999999'), '021123456');
    });

    test('rank mengurutkan dari yang terdekat dan menyaring jenis', () {
      const user = LatLng(-6.2, 106.8);
      final far = Facility(
          name: 'Jauh',
          type: FacilityType.rumahSakit,
          location: const LatLng(-6.3, 106.8));
      final near = Facility(
          name: 'Dekat',
          type: FacilityType.rumahSakit,
          location: const LatLng(-6.201, 106.8));
      final dam = Facility(
          name: 'Damkar',
          type: FacilityType.damkar,
          location: const LatLng(-6.2005, 106.8));
      final r = FacilityService.rank([far, near, dam], user);
      expect(r.map((e) => e.facility.name), ['Damkar', 'Dekat', 'Jauh']);
      final h = FacilityService.rank([far, near, dam], user,
          types: {FacilityType.rumahSakit});
      expect(h.map((e) => e.facility.name), ['Dekat', 'Jauh']);
      expect(FacilityService.nearestOf([far, near], user, FacilityType.klinik),
          isNull);
    });

    test('classify: klinik biasa -> klinik, puskesmas dari nama', () {
      expect(FacilityService.classify({'amenity': 'clinic', 'name': 'Klinik A'}),
          FacilityType.klinik);
      expect(
          FacilityService.classify(
              {'amenity': 'clinic', 'name': 'Puskesmas Z'}),
          FacilityType.puskesmas);
      expect(FacilityService.classify({'shop': 'bakery'}), isNull);
    });

    test('buildQuery memakai radius yang diminta', () {
      expect(FacilityService.buildQuery(-6.2, 106.8, radius: 15000),
          contains('around:15000,-6.2,106.8'));
    });
  });

  group('ReportStatusWatcher.changedReports', () {
    test('hanya laporan yang statusnya berubah menjadi final', () {
      final changed = ReportStatusWatcher.changedReports({
        'a': 'menunggu',
        'b': 'menunggu',
        'c': 'terverifikasi',
      }, [
        _r('a', ReportStatus.terverifikasi),
        _r('b', ReportStatus.menunggu),
        _r('c', ReportStatus.terverifikasi),
        _r('d', ReportStatus.ditolak), // baru terlihat: tidak diberitahukan
      ]);
      expect(changed.map((e) => e.id), ['a']);
    });
  });

  group('IncidentReport', () {
    test('toJson/fromJson mempertahankan waktu kejadian dan info tambahan', () {
      final r = IncidentReport(
          id: '1',
          type: DisasterType.longsor,
          locationText: 'Desa X',
          description: 'Tanah longsor menutup jalan',
          time: DateTime(2026, 12, 1, 10),
          incidentAt: DateTime(2026, 12, 1, 8),
          extraInfo: '2 rumah tertimpa');
      final back = IncidentReport.fromJson(r.toJson());
      expect(back.incidentAt, DateTime(2026, 12, 1, 8));
      expect(back.extraInfo, '2 rumah tertimpa');
      expect(back.occurredAt, DateTime(2026, 12, 1, 8));
    });
  });

  group('Widget', () {
    testWidgets('FacilityTile menampilkan tombol telepon hanya bila nomor valid',
        (tester) async {
      Widget wrap(String? phone) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FacilityTile(
                  item: NearbyFacility(
                      Facility(
                          name: 'RS Uji',
                          type: FacilityType.rumahSakit,
                          location: const LatLng(-6.2, 106.8),
                          phone: phone),
                      850),
                ),
              ),
            ),
          );
      await tester.pumpWidget(wrap(null));
      expect(find.text('Telepon'), findsNothing);
      expect(find.text('Navigasi'), findsOneWidget);
      expect(find.text('850 m'), findsWidgets);
      await tester.pumpWidget(wrap('021123456'));
      expect(find.text('Telepon'), findsOneWidget);
    });

    testWidgets('EmptyState menampilkan judul dan pesan', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: EmptyState(
                kind: IllustrationKind.family,
                title: 'Belum ada rencana',
                message: 'Ketuk tombol')),
      ));
      expect(find.text('Belum ada rencana'), findsOneWidget);
      expect(find.text('Ketuk tombol'), findsOneWidget);
    });
  });
}
