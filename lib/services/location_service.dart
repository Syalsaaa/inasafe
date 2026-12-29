import 'dart:async';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:geolocator/geolocator.dart';
import 'location_controller.dart';

/// Alasan lokasi perangkat tidak bisa didapat.
enum LocationFailure {
  serviceOff,
  denied,
  deniedForever,
  manifestMissing,
  unavailable,
}

/// Hasil pengecekan / permintaan izin lokasi.
class PermissionOutcome {
  final LocationPermission permission;
  final bool manifestMissing;
  final bool requestInProgress;

  /// true bila `requestPermission()` langsung selesai sangat cepat (<350ms)
  /// dan masih `denied`, menandakan Android/OEM tidak menampilkan pop-up.
  final bool dialogSuppressed;

  const PermissionOutcome({
    required this.permission,
    this.manifestMissing = false,
    this.requestInProgress = false,
    this.dialogSuppressed = false,
  });

  bool get granted =>
      permission == LocationPermission.always ||
      permission == LocationPermission.whileInUse;
}

/// Hasil satu kali pengambilan lokasi asli perangkat (tanpa tebakan IP).
class LocationFix {
  final Position? position;
  final LocationFailure? failure;

  /// true bila berasal dari lokasi terakhir yang diketahui sistem OS HP.
  final bool lastKnown;
  const LocationFix({this.position, this.failure, this.lastKnown = false});
}

/// Lapisan pengambilan lokasi asli HP menggunakan Fused Location Android
/// (gabungan GPS, Wi-Fi, dan menara seluler), anti-macet dengan batas waktu
/// ketat dan pemantauan status layanan Lokasi HP.
class LocationService {
  static Future<PermissionOutcome> checkPermissionDetailed() async {
    try {
      final p = await Geolocator.checkPermission()
          .timeout(const Duration(seconds: 3));
      return PermissionOutcome(permission: p);
    } on PermissionDefinitionsNotFoundException {
      return const PermissionOutcome(
        permission: LocationPermission.denied,
        manifestMissing: true,
      );
    } catch (_) {
      return const PermissionOutcome(permission: LocationPermission.denied);
    }
  }

  static Future<PermissionOutcome> requestPermissionDetailed() async {
    final sw = Stopwatch()..start();
    try {
      final p = await Geolocator.requestPermission()
          .timeout(const Duration(seconds: 25));
      sw.stop();
      final suppressed = p == LocationPermission.denied &&
          sw.elapsedMilliseconds < 350;
      return PermissionOutcome(
        permission: p,
        dialogSuppressed: suppressed,
      );
    } on PermissionDefinitionsNotFoundException {
      return const PermissionOutcome(
        permission: LocationPermission.denied,
        manifestMissing: true,
      );
    } on PermissionRequestInProgressException {
      return const PermissionOutcome(
        permission: LocationPermission.denied,
        requestInProgress: true,
      );
    } catch (_) {
      return const PermissionOutcome(permission: LocationPermission.denied);
    }
  }

  static Future<LocationPermission> permission() async =>
      (await checkPermissionDetailed()).permission;

  static Future<LocationPermission> requestPermission() async =>
      (await requestPermissionDetailed()).permission;

  static Future<bool> serviceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled()
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      return false;
    }
  }

  /// Memantau perubahan saat pengguna menyalakan/mematikan Lokasi di HP.
  static Stream<ServiceStatus> serviceStatusStream() =>
      Geolocator.getServiceStatusStream();

  /// Ambil lokasi terakhir yang diketahui sistem OS HP (instan, bukan IP).
  static Future<Position?> getLastKnown() async {
    try {
      return await Geolocator.getLastKnownPosition()
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  /// Ambil lokasi perangkat saat ini secara langsung:
  /// 1. Cek/minta izin lokasi perangkat (mendeteksi jika AndroidManifest lupa izin).
  /// 2. Pastikan layanan Lokasi di HP menyala.
  /// 3. Fused Location akurat (GPS + Wi-Fi + seluler).
  /// 4. Fused Location seimbang (cepat di dalam ruangan).
  /// 5. Lokasi terakhir dari OS HP.
  /// 6. Fallback Android LocationManager untuk emulator / perangkat tertentu.
  static Future<LocationFix> acquire({bool requestPermission = true}) async {
    try {
      var res = await checkPermissionDetailed();
      if (res.manifestMissing) {
        return const LocationFix(failure: LocationFailure.manifestMissing);
      }
      if (res.permission == LocationPermission.denied && requestPermission) {
        res = await requestPermissionDetailed();
        if (res.manifestMissing) {
          return const LocationFix(failure: LocationFailure.manifestMissing);
        }
      }
      if (res.permission == LocationPermission.deniedForever) {
        return const LocationFix(failure: LocationFailure.deniedForever);
      }
      if (!res.granted) {
        return const LocationFix(failure: LocationFailure.denied);
      }

      if (!await serviceEnabled()) {
        return const LocationFix(failure: LocationFailure.serviceOff);
      }

      // Prioritas 1: Fused Location akurat (GPS + Wi-Fi + BTS).
      try {
        final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 6),
          ),
        ).timeout(const Duration(seconds: 7));
        return LocationFix(position: p);
      } catch (_) {}

      // Prioritas 2: Fused Location seimbang (Wi-Fi + BTS, cepat dalam ruangan).
      try {
        final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 4),
          ),
        ).timeout(const Duration(seconds: 5));
        return LocationFix(position: p);
      } catch (_) {}

      // Prioritas 3: Lokasi terakhir yang tersimpan di OS perangkat.
      final last = await getLastKnown();
      if (last != null) return LocationFix(position: last, lastKnown: true);

      // Prioritas 4 (Android): LocationManager bawaan (membantu di emulator/HP tertentu).
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          final lm = await Geolocator.getCurrentPosition(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.low,
              forceLocationManager: true,
              timeLimit: const Duration(seconds: 4),
            ),
          ).timeout(const Duration(seconds: 5));
          return LocationFix(position: lm);
        } catch (_) {}
      }

      return const LocationFix(failure: LocationFailure.unavailable);
    } on PermissionDefinitionsNotFoundException {
      return const LocationFix(failure: LocationFailure.manifestMissing);
    } catch (_) {
      return const LocationFix(failure: LocationFailure.unavailable);
    }
  }

  /// Aliran posisi selama aplikasi dibuka (tanpa layanan latar belakang).
  static Stream<Position> stream({int distanceFilterM = 30}) =>
      Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilterM,
        ),
      );

  static Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  /// Kompatibilitas dengan kode lama: mengembalikan lokasi dari sumber
  /// terpusat. Memicu pembaruan bila data lebih tua dari [maxAge].
  static Future<Position?> getCurrentPosition(
      {Duration maxAge = const Duration(minutes: 2)}) async {
    final c = locationController;
    final age =
        c.updatedAt == null ? null : DateTime.now().difference(c.updatedAt!);
    if (c.position == null || c.fromSaved || age == null || age > maxAge) {
      await c.refresh();
    }
    return c.position;
  }
}
