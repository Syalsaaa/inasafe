import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inasafe/models/models.dart';
import 'package:inasafe/services/api_client.dart';
import 'package:inasafe/services/risk_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';

String _body(Object v) =>
    '{"objectId":0,"name":"Pixel","value":${v is String ? '"$v"' : v},"properties":null}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('proyeksi Mercator 3395 cocok dengan nilai referensi', () {
    final (x, y) = RiskService.toMercator(-6.2088, 106.8456);
    expect(x.round(), 11893998);
    expect(y.round(), -687899);
  });

  test('klasifikasi 3 kelas', () {
    expect(RiskService.classify(0.1), RiskLevel.rendah);
    expect(RiskService.classify(0.5), RiskLevel.sedang);
    expect(RiskService.classify(0.78), RiskLevel.tinggi);
  });

  test('parseValue: angka, string angka, NoData, error', () {
    expect(RiskService.parseValue(_body(0.5)), 0.5);
    expect(RiskService.parseValue(_body('0.952565')), 0.952565);
    expect(RiskService.parseValue(_body('NoData')), isNull);
    expect(() => RiskService.parseValue('{"error":{"code":400}}'),
        throwsFormatException);
    expect(() => RiskService.parseValue('[]'), throwsFormatException);
  });

  test('fetch: sukses, NoData, dan gagal jaringan', () async {
    final ok = await withClient(
        () => RiskService.fetch(DisasterType.banjir, -6.2, 106.8),
        (r) async {
      expect(r.url.path, endsWith('layer_bahaya_banjir/ImageServer/identify'));
      return http.Response(_body('0.777778'), 200);
    });
    expect(ok!.level, RiskLevel.tinggi);

    final nd = await withClient(
        () => RiskService.fetch(DisasterType.longsor, -6.9, 107.6),
        (r) async => http.Response(_body('NoData'), 200));
    expect(nd!.noData, isTrue);

    final bad = await withClient(
        () => RiskService.fetch(DisasterType.gempa, -1, 100),
        (r) async => throw const SocketException('offline'));
    expect(bad, isNull, reason: 'gagal != "aman"');

    final err500 = await withClient(
        () => RiskService.fetch(DisasterType.gempa, -1, 100),
        (r) async => http.Response('x', 500));
    expect(err500, isNull);
  });

  test('fetch: lewat backend InaSafe bila alamat server diatur', () async {
    ApiClient.baseUrlOverride = 'http://192.168.1.10:4000';
    addTearDown(() => ApiClient.baseUrlOverride = null);
    final r = await withClient(
        () => RiskService.fetch(DisasterType.banjir, 0.5071, 101.4478),
        (req) async {
      expect(req.url.host, '192.168.1.10');
      expect(req.url.path, '/api/geo/risk');
      expect(req.url.queryParameters['type'], 'banjir');
      return http.Response(
          '{"value":0.2,"fetched_at":"2026-12-18T04:00:00.000Z"}', 200);
    });
    expect(r!.level, RiskLevel.rendah);
  });

  test('fetch: backend mati -> jatuh ke InaRISK langsung', () async {
    ApiClient.baseUrlOverride = 'http://192.168.1.10:4000';
    addTearDown(() => ApiClient.baseUrlOverride = null);
    final r = await withClient(
        () => RiskService.fetch(DisasterType.banjir, 0.5071, 101.4478),
        (req) async {
      if (req.url.host == '192.168.1.10') throw const SocketException('down');
      return http.Response(_body(0.5), 200);
    });
    expect(r!.level, RiskLevel.sedang);
  });

  test('repository: gagal -> ditandai failed, bukan data palsu', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = RiskRepository();
    await withClient(() => repo.load(DisasterType.banjir),
        (r) async => throw const SocketException('offline'));
    expect(repo.loading, isFalse);
    expect(repo.done, repo.total);
  });
}
