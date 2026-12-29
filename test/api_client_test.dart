import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inasafe/services/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ApiClient.baseUrlOverride = 'http://10.0.2.2:4000';
    await ApiClient.setToken(null);
  });

  tearDown(() async {
    ApiClient.baseUrlOverride = null;
    await ApiClient.setToken(null);
  });

  group('ApiClient', () {
    test('menyertakan header Authorization Bearer saat token tersimpan', () async {
      await ApiClient.setToken('jwt-demo-token');
      String? capturedAuth;

      final res = await withClient(
        () => ApiClient.get('/api/auth/me'),
        (req) async {
          capturedAuth = req.headers['Authorization'];
          return http.Response(
            jsonEncode({'id': 'u-1', 'email': 'a@b.id', 'role': 'warga'}),
            200,
          );
        },
      );

      expect(capturedAuth, 'Bearer jwt-demo-token');
      expect((res as Map)['email'], 'a@b.id');
    });

    test('melempar ApiException dengan pesan server saat HTTP 401/403', () async {
      await expectLater(
        withClient(
          () => ApiClient.post('/api/auth/login', {'email': 'x@y.id', 'password': '000'}),
          (_) async => http.Response(
            jsonEncode({'error': 'Email atau kata sandi salah.'}),
            401,
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', 'Email atau kata sandi salah.'),
        ),
      );
    });

    test('menerjemahkan SocketException menjadi pesan jaringan yang jelas', () async {
      await expectLater(
        withClient(
          () => ApiClient.get('/api/reports/public'),
          (_) async => throw const SocketException('Connection refused'),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue)
              .having((e) => e.message, 'message', contains('10.0.2.2:4000')),
        ),
      );
    });

    test('checkHealth mengembalikan ok=true saat /api/health sehat', () async {
      final h = await withClient(
        () => ApiClient.checkHealth(),
        (req) async {
          expect(req.url.path, '/api/health');
          return http.Response(
            jsonEncode({
              'ok': true,
              'service': 'InaSafe v6.1 Fullstack API',
              'time': '2026-12-17T07:00:00.000Z',
            }),
            200,
          );
        },
      );

      expect(h.ok, isTrue);
      expect(h.service, 'InaSafe v6.1 Fullstack API');
      expect(h.statusCode, 200);
    });

    test('checkHealth mengembalikan ok=false saat server tidak terjangkau', () async {
      final h = await withClient(
        () => ApiClient.checkHealth(),
        (_) async => throw const SocketException('Network unreachable'),
      );

      expect(h.ok, isFalse);
      expect(h.message, contains('10.0.2.2:4000'));
    });

    test('setRuntimeBaseUrl menyimpan URL runtime dan resolveAssetUrl memformat path uploads', () async {
      ApiClient.baseUrlOverride = null;
      await ApiClient.setRuntimeBaseUrl('http://192.168.1.50:4000/');
      expect(ApiClient.baseUrl, 'http://192.168.1.50:4000');
      expect(
        ApiClient.resolveAssetUrl('/uploads/reports/rep-1/1.jpg'),
        'http://192.168.1.50:4000/uploads/reports/rep-1/1.jpg',
      );
      expect(
        ApiClient.resolveAssetUrl('https://cdn.example.com/a.jpg'),
        'https://cdn.example.com/a.jpg',
      );
      await ApiClient.setRuntimeBaseUrl(null);
      expect(ApiClient.runtimeBaseUrl, isNull);
    });
  });
}
