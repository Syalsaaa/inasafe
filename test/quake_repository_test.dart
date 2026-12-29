import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inasafe/services/bmkg_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';

Future<http.Response> _ok(http.Request r) async {
  final f = r.url.pathSegments.last;
  return http.Response(f == 'autogempa.json' ? autogempaBody() : listBody(), 200);
}

Future<http.Response> _fail(http.Request r) async =>
    throw const SocketException('tidak ada jaringan');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('jaringan gagal -> memakai cache tersimpan', () async {
    SharedPreferences.setMockInitialValues({
      'quake_cache': jsonEncode({
        'latest': jsonDecode(autogempaBody()),
        'm5': jsonDecode(listBody()),
        'felt': jsonDecode(listBody()),
        'time': '2026-12-11T09:00:00.000',
      }),
    });
    final repo = QuakeRepository();
    await withClient(repo.refresh, _fail);
    expect(repo.latest, isNotNull);
    expect(repo.latest!.magnitude, 5.6);
    expect(repo.m5, hasLength(2));
    expect(repo.offline, isTrue);
    expect(repo.error, isNull, reason: 'ada cache, jadi bukan error');
    expect(repo.lastUpdated, DateTime.parse('2026-12-11T09:00:00.000'));
  });

  test('jaringan gagal dan tanpa cache -> error, bukan data kosong palsu', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = QuakeRepository();
    await withClient(repo.refresh, _fail);
    expect(repo.latest, isNull);
    expect(repo.error, isNotNull);
    expect(repo.offline, isTrue);
  });

  test('berhasil -> menyimpan cache yang dipakai saat gagal berikutnya', () async {
    SharedPreferences.setMockInitialValues({});
    final a = QuakeRepository();
    await withClient(a.refresh, _ok);
    expect(a.offline, isFalse);
    expect(a.latest, isNotNull);

    final b = QuakeRepository();
    await withClient(b.refresh, _fail);
    expect(b.latest?.magnitude, 5.6);
    expect(b.offline, isTrue);
  });

  test('gagal setelah berhasil -> data terakhir tetap ada', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = QuakeRepository();
    await withClient(repo.refresh, _ok);
    await withClient(repo.refresh, _fail);
    expect(repo.latest, isNotNull);
    expect(repo.offline, isTrue);
  });

  test('HTTP 500 diperlakukan sebagai gagal', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = QuakeRepository();
    await withClient(repo.refresh, (r) async => http.Response('x', 500));
    expect(repo.latest, isNull);
    expect(repo.error, isNotNull);
  });
}
