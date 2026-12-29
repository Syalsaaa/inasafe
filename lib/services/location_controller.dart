import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'geocoding_service.dart';
import 'location_service.dart';

enum LocationStatus {
  /// Belum pernah dicoba.
  idle,
  loading,
  ready,

  /// Layanan Lokasi di HP mati.
  serviceOff,
  denied,
  deniedForever,

  /// Izin ACCESS_FINE_LOCATION belum ada di AndroidManifest.xml.
  manifestMissing,

  /// Lokasi menyala dan diizinkan, tetapi belum terkunci / waktu habis.
  unavailable,

  /// Pengguna mematikan fitur lokasi di Pengaturan InaSafe.
  disabledByUser,
}

/// SATU sumber lokasi asli perangkat untuk seluruh aplikasi (Beranda, Cuaca,
/// Udara, Peringatan, Peta, Fasilitas, Lapor, Emergency).
class LocationController extends ChangeNotifier {
  static const _kEnabled = 'loc_enabled';
  static const _kAsked = 'loc_asked';
  static const _kLegacyLast = 'loc_last'; // bersihkan sisa cache IP Jakarta v5.2
  static const _kLast = 'loc_last_v53';

  /// Jarak minimum (m) dari titik acuan sebelum data bergantung-lokasi dimuat ulang.
  static const moveThresholdM = 1000.0;

  LocationStatus status = LocationStatus.idle;
  Position? position;
  PlaceInfo? place;
  DateTime? updatedAt;

  /// Posisi dari lokasi terakhir sistem OS HP, bukan pembacaan baru.
  bool lastKnown = false;

  /// Posisi dimuat dari penyimpanan lokal (belum ada pembacaan baru sejak dibuka).
  bool fromSaved = false;

  bool geocoding = false;
  bool geocodeFailed = false;
  bool enabled = true;

  /// Naik setiap kali lokasi berpindah >= [moveThresholdM] dari titik acuan.
  final ValueNotifier<int> moveEpoch = ValueNotifier<int>(0);

  StreamSubscription<Position>? _sub;
  StreamSubscription<ServiceStatus>? _svcSub;
  Position? _anchor;
  Position? _geoPos;
  bool _refreshing = false;
  int _geoSeq = 0;

  bool get hasLocation => position != null;
  bool get isLive => hasLocation && !fromSaved && !lastKnown;
  LatLng? get latLng =>
      position == null ? null : LatLng(position!.latitude, position!.longitude);

  /// Teks wilayah untuk ditampilkan; koordinat bila nama belum ada.
  String get label {
    if (position == null) return 'Lokasi belum tersedia';
    final p = place;
    if (p != null && !p.isEmpty) return p.full;
    return coordsText;
  }

  String get coordsText => position == null
      ? '-'
      : '${position!.latitude.toStringAsFixed(5)}, ${position!.longitude.toStringAsFixed(5)}';

  Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool(_kEnabled) ?? true;
      // Hapus cache lama (jika sebelumnya pernah menyimpan lokasi IP Jakarta).
      if (p.containsKey(_kLegacyLast)) {
        await p.remove(_kLegacyLast);
      }
      final raw = p.getString(_kLast);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final lat = (m['lat'] as num).toDouble();
        final lng = (m['lng'] as num).toDouble();
        final t = DateTime.tryParse((m['t'] ?? '').toString());
        position = Position(
          latitude: lat,
          longitude: lng,
          timestamp: t ?? DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
        updatedAt = t;
        fromSaved = true;
        if (m['place'] is Map) {
          place =
              PlaceInfo.fromJson(Map<String, dynamic>.from(m['place'] as Map));
        }
      }
    } catch (_) {}
    if (!enabled) status = LocationStatus.disabledByUser;
    notifyListeners();
  }

  Future<bool> hasAsked() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kAsked) ?? false;
  }

  Future<void> markAsked() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAsked, true);
  }

  /// Izin sudah diberikan (tanpa memunculkan dialog sistem).
  Future<bool> permissionGranted() async {
    final perm = await LocationService.permission();
    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  }

  Future<void> setEnabled(bool v, {bool autoRefresh = true}) async {
    enabled = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kEnabled, v);
    if (!v) {
      await stopTracking();
      status = LocationStatus.disabledByUser;
      notifyListeners();
    } else {
      status = LocationStatus.idle;
      notifyListeners();
      if (autoRefresh) {
        await refresh(requestPermission: true);
        await startTracking();
      }
    }
  }

  /// Perbarui status lokasi dan beri tahu UI.
  void setStatus(LocationStatus s) {
    status = s;
    notifyListeners();
  }

  /// Memantau tombol Lokasi di HP: begitu dinyalakan, langsung ambil posisi HP.
  void watchServiceStatus() {
    if (_svcSub != null) return;
    try {
      _svcSub = LocationService.serviceStatusStream().listen(
        (s) {
          if (!enabled) return;
          if (s == ServiceStatus.enabled) {
            unawaited(refresh(requestPermission: false)
                .then((_) => startTracking()));
          } else {
            unawaited(stopTracking());
            status = LocationStatus.serviceOff;
            notifyListeners();
          }
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      _svcSub = null;
    }
  }

  Future<void> stopWatchingServiceStatus() async {
    await _svcSub?.cancel();
    _svcSub = null;
  }

  /// Ambil lokasi asli perangkat. Aman dipanggil berulang & dijamin tidak macet.
  Future<void> refresh({bool requestPermission = true}) async {
    if (!enabled) {
      status = LocationStatus.disabledByUser;
      notifyListeners();
      return;
    }
    if (_refreshing) return;
    _refreshing = true;
    final hadPosition = position != null;
    status = LocationStatus.loading;
    notifyListeners();
    try {
      // Pratinjau cepat dari lokasi terakhir OS HP (bukan IP) jika izin aktif.
      if (position == null && await permissionGranted()) {
        final quick = await LocationService.getLastKnown();
        if (quick != null) {
          _apply(quick, lastKnown: true);
        }
      }
      final fix = await LocationService.acquire(
        requestPermission: requestPermission,
      ).timeout(
        const Duration(seconds: 22),
        onTimeout: () => const LocationFix(failure: LocationFailure.unavailable),
      );
      if (fix.position != null) {
        status = LocationStatus.ready;
        _apply(fix.position!, lastKnown: fix.lastKnown);
      } else {
        status = switch (fix.failure) {
          LocationFailure.serviceOff => LocationStatus.serviceOff,
          LocationFailure.denied => LocationStatus.denied,
          LocationFailure.deniedForever => LocationStatus.deniedForever,
          LocationFailure.manifestMissing => LocationStatus.manifestMissing,
          _ => LocationStatus.unavailable,
        };
        if (!hadPosition && position == null) position = null;
      }
    } catch (_) {
      status =
          position != null ? LocationStatus.ready : LocationStatus.unavailable;
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  /// Tetapkan lokasi manual dari peta (hanya bila pengguna memilih sendiri).
  Future<void> setManual(LatLng point, {PlaceInfo? placeInfo}) async {
    final now = DateTime.now();
    final p = Position(
      latitude: point.latitude,
      longitude: point.longitude,
      timestamp: now,
      accuracy: 50,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    _geoPos = null;
    place = placeInfo;
    status = LocationStatus.ready;
    _apply(p, lastKnown: false);
  }

  Future<void> startTracking() async {
    if (!enabled || _sub != null) return;
    if (!await permissionGranted() || !await LocationService.serviceEnabled()) {
      return;
    }
    try {
      _sub = LocationService.stream().listen(
        (p) {
          status = LocationStatus.ready;
          _apply(p, lastKnown: false);
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      _sub = null;
    }
  }

  Future<void> stopTracking() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _apply(Position p, {required bool lastKnown}) {
    position = p;
    this.lastKnown = lastKnown;
    fromSaved = false;
    updatedAt = lastKnown ? p.timestamp : DateTime.now();

    final anchor = _anchor;
    if (anchor == null || _dist(anchor, p) >= moveThresholdM) {
      _anchor = p;
      moveEpoch.value++;
    }
    notifyListeners();

    // Reverse geocoding berjalan di latar belakang agar spinner langsung berhenti.
    final g = _geoPos;
    if (place == null || g == null || _dist(g, p) >= 500) {
      unawaited(_geocode(p));
    } else {
      unawaited(_save());
    }
  }

  Future<void> _geocode(Position p) async {
    final seq = ++_geoSeq;
    geocoding = true;
    notifyListeners();
    try {
      final info = await GeocodingService.reverse(p.latitude, p.longitude);
      if (seq != _geoSeq) return;
      if (info != null) {
        place = info;
        geocodeFailed = false;
        _geoPos = p;
      } else {
        geocodeFailed = true;
        final g = _geoPos;
        if (g != null && _dist(g, p) >= 3000) place = null;
      }
      await _save();
    } catch (_) {
      if (seq == _geoSeq) geocodeFailed = true;
    } finally {
      if (seq == _geoSeq) {
        geocoding = false;
        notifyListeners();
      }
    }
  }

  Future<void> _save() async {
    final p = position;
    if (p == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _kLast,
          jsonEncode({
            'lat': p.latitude,
            'lng': p.longitude,
            't': (updatedAt ?? DateTime.now()).toIso8601String(),
            'place': place?.toJson(),
          }));
    } catch (_) {}
  }

  double _dist(Position a, Position b) =>
      Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude);

  /// Hapus lokasi tersimpan ("Hapus semua data lokal").
  Future<void> clearSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLast);
    await prefs.remove(_kLegacyLast);
    position = null;
    place = null;
    updatedAt = null;
    fromSaved = false;
    lastKnown = false;
    _anchor = null;
    _geoPos = null;
    GeocodingService.clearCache();
    status = enabled ? LocationStatus.idle : LocationStatus.disabledByUser;
    notifyListeners();
  }

  /// Hanya untuk test.
  @visibleForTesting
  void setForTest({
    Position? position,
    PlaceInfo? place,
    LocationStatus? status,
    bool? enabled,
  }) {
    this.position = position;
    this.place = place;
    if (status != null) this.status = status;
    if (enabled != null) this.enabled = enabled;
    updatedAt = position == null ? null : DateTime.now();
    notifyListeners();
  }
}

final locationController = LocationController();
