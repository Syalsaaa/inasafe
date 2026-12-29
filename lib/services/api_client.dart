import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

/// Pengecualian khusus komunikasi REST API dengan pesan ramah pengguna.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isNetworkError;

  const ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

/// Hasil pengecekan kesehatan server (`GET /api/health`).
class ServerHealthResult {
  final bool ok;
  final String message;
  final String? service;
  final int? statusCode;
  final int latencyMs;

  const ServerHealthResult({
    required this.ok,
    required this.message,
    this.service,
    this.statusCode,
    required this.latencyMs,
  });
}

/// Klien HTTP JWT untuk menghubungkan aplikasi Flutter ke server Node.js + MySQL
/// (`backend/src/server.js`) baik melalui `--dart-define=API_BASE_URL=...` maupun
/// pengaturan URL runtime di Layar Login / Pengaturan.
class ApiClient {
  static const _kToken = 'inasafe_api_jwt_v6';
  static const _kRuntimeUrl = 'inasafe_runtime_api_url_v6';
  static const Duration defaultTimeout = Duration(seconds: 12);

  static String? _token;
  static String? _runtimeBaseUrl;

  /// Override URL khusus untuk pengujian unit.
  static String? baseUrlOverride;

  /// URL server yang disimpan pengguna di perangkat (null jika memakai default).
  static String? get runtimeBaseUrl => _runtimeBaseUrl;

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String get baseUrl {
    if (baseUrlOverride != null) return _normalizeUrl(baseUrlOverride!);
    if (_runtimeBaseUrl != null && _runtimeBaseUrl!.isNotEmpty) {
      return _normalizeUrl(_runtimeBaseUrl!);
    }
    return _normalizeUrl(apiBaseUrl);
  }

  static bool get hasConfiguredBaseUrl => baseUrl.isNotEmpty;

  /// Mengubah path relatif seperti `/uploads/reports/...` menjadi URL lengkap.
  static String resolveAssetUrl(String pathOrUrl) {
    final clean = pathOrUrl.trim();
    if (clean.isEmpty) return clean;
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    if (clean.startsWith('/uploads/') && baseUrl.isNotEmpty) {
      return '$baseUrl$clean';
    }
    return clean;
  }

  static Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString(_kToken);
    final savedUrl = p.getString(_kRuntimeUrl);
    _runtimeBaseUrl =
        (savedUrl != null && savedUrl.trim().isNotEmpty) ? _normalizeUrl(savedUrl) : null;
  }

  static Future<void> setRuntimeBaseUrl(String? url) async {
    final normalized = url == null ? '' : _normalizeUrl(url);
    final p = await SharedPreferences.getInstance();
    if (normalized.isEmpty) {
      _runtimeBaseUrl = null;
      await p.remove(_kRuntimeUrl);
    } else {
      _runtimeBaseUrl = normalized;
      await p.setString(_kRuntimeUrl, normalized);
    }
  }

  static String? get token => _token;

  static Future<void> setToken(String? t) async {
    _token = t;
    final p = await SharedPreferences.getInstance();
    if (t == null || t.isEmpty) {
      await p.remove(_kToken);
    } else {
      await p.setString(_kToken, t);
    }
  }

  static Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  static Uri _uri(String path, {String? overrideBase}) {
    final base = overrideBase != null ? _normalizeUrl(overrideBase) : baseUrl;
    if (base.isEmpty) {
      throw const ApiException(
        'Alamat server backend belum diatur. Isi URL server di Layar Login '
        'atau Pengaturan -> Koneksi Server (mis. http://10.0.2.2:4000 untuk emulator).',
        isNetworkError: true,
      );
    }
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$cleanPath');
  }

  static String _networkHelpMessage(String reason, {String? targetUrl}) {
    final target = (targetUrl ?? baseUrl).isEmpty ? '(belum diatur)' : (targetUrl ?? baseUrl);
    return '$reason ($target). Pastikan MySQL XAMPP & server backend berjalan '
        '(npm start), emulator Android memakai http://10.0.2.2:4000, '
        'HP fisik memakai IP Wi-Fi laptop yang sama, dan firewall port 4000 terbuka.';
  }

  static dynamic _decode(http.Response res) {
    dynamic body;
    if (res.body.isNotEmpty) {
      try {
        body = jsonDecode(res.body);
      } on FormatException {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          throw const ApiException(
            'Respons server bukan format JSON yang valid.',
          );
        }
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final msg = (body is Map && body['error'] != null)
        ? body['error'].toString()
        : 'Server mengembalikan kesalahan (HTTP ${res.statusCode}).';
    throw ApiException(msg, statusCode: res.statusCode);
  }

  static Future<dynamic> _run(Future<http.Response> Function() call) async {
    try {
      final res = await call().timeout(defaultTimeout);
      return _decode(res);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        _networkHelpMessage('Koneksi ke server melebihi batas waktu'),
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        _networkHelpMessage('Server backend tidak dapat dijangkau'),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        _networkHelpMessage('Gagal menghubungi server (${e.message})'),
        isNetworkError: true,
      );
    } on FormatException {
      throw const ApiException(
        'Alamat server atau format data server tidak valid.',
        isNetworkError: true,
      );
    }
  }

  static Future<dynamic> get(String path) =>
      _run(() => http.get(_uri(path), headers: _headers()));

  static Future<dynamic> post(String path, Map<String, dynamic> data) => _run(
        () => http.post(
          _uri(path),
          headers: _headers(),
          body: jsonEncode(data),
        ),
      );

  static Future<dynamic> patch(String path, Map<String, dynamic> data) => _run(
        () => http.patch(
          _uri(path),
          headers: _headers(),
          body: jsonEncode(data),
        ),
      );

  static Future<dynamic> delete(String path) =>
      _run(() => http.delete(_uri(path), headers: _headers()));

  /// Menguji konektivitas ke endpoint `GET /api/health` pada backend REST API.
  static Future<ServerHealthResult> checkHealth({String? targetBaseUrl}) async {
    final sw = Stopwatch()..start();
    final effectiveBase = targetBaseUrl != null
        ? _normalizeUrl(targetBaseUrl)
        : baseUrl;
    try {
      final res = await http
          .get(
            _uri('/api/health', overrideBase: effectiveBase),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      sw.stop();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = res.body.isNotEmpty ? jsonDecode(res.body) : const {};
        final ok = body is Map && body['ok'] == true;
        final svc = body is Map ? body['service']?.toString() : null;
        final dbName = body is Map ? body['db_name']?.toString() : null;
        final dbTag = (dbName != null && dbName.isNotEmpty) ? ' • DB: $dbName' : '';
        return ServerHealthResult(
          ok: ok,
          service: svc,
          statusCode: res.statusCode,
          latencyMs: sw.elapsedMilliseconds,
          message: ok
              ? 'Terhubung ke ${svc ?? "InaSafe API"}$dbTag (${sw.elapsedMilliseconds} ms).'
              : 'Server merespons HTTP ${res.statusCode}, tetapi status kesehatan tidak sesuai.',
        );
      }
      return ServerHealthResult(
        ok: false,
        statusCode: res.statusCode,
        latencyMs: sw.elapsedMilliseconds,
        message: 'Server merespons error HTTP ${res.statusCode}.',
      );
    } on ApiException catch (e) {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: e.message,
      );
    } on TimeoutException {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: _networkHelpMessage(
          'Timeout saat memeriksa /api/health',
          targetUrl: effectiveBase,
        ),
      );
    } on SocketException {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: _networkHelpMessage(
          'Tidak dapat terhubung ke /api/health',
          targetUrl: effectiveBase,
        ),
      );
    } on http.ClientException catch (e) {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: _networkHelpMessage(
          'Koneksi gagal (${e.message})',
          targetUrl: effectiveBase,
        ),
      );
    } catch (e) {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: 'Gagal memeriksa server: $e',
      );
    }
  }
}
