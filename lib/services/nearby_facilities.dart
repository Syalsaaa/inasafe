import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'facility_service.dart';
import 'location_controller.dart';

/// Fasilitas di sekitar lokasi pengguna saat ini, dipakai bersama oleh
/// Emergency Center, Fasilitas Darurat, Peta, dan Beranda. Dimuat saat pertama
/// dibutuhkan, lalu dimuat ulang otomatis bila pengguna berpindah >= 1 km.
class NearbyFacilitiesController extends ChangeNotifier {
  FacilityResult? result;
  bool loading = false;

  /// true bila radius diperluas (15 km) karena tidak ada rumah sakit dalam 5 km.
  bool widened = false;
  bool _listening = false;

  List<Facility> get items => result?.items ?? const [];
  bool get failed => result?.failed ?? false;

  void ensureLoaded() {
    if (!_listening) {
      _listening = true;
      locationController.moveEpoch.addListener(_onMove);
    }
    if (result == null && !loading) load();
  }

  void _onMove() {
    if (_listening) load();
  }

  /// Muat ulang dari posisi saat ini. Aman dipanggil berulang.
  Future<void> load({bool force = false}) async {
    final ll = locationController.latLng;
    if (ll == null || loading) return;
    loading = true;
    notifyListeners();
    try {
      var r = await FacilityService.nearby(ll.latitude, ll.longitude,
          forceRefresh: force);
      var wide = false;
      if (!r.failed && !r.items.any((f) => f.type == FacilityType.rumahSakit)) {
        final w = await FacilityService.nearby(ll.latitude, ll.longitude,
            radius: FacilityService.wideRadiusM, forceRefresh: force);
        if (w.items.isNotEmpty) {
          r = w;
          wide = true;
        }
      }
      result = r;
      widened = wide;
    } catch (_) {
      result = const FacilityResult([], failed: true);
    }
    loading = false;
    notifyListeners();
  }

  /// Daftar terurut dari yang terdekat ke posisi pengguna saat ini.
  List<NearbyFacility> ranked({Set<FacilityType>? types}) {
    final ll = locationController.latLng;
    if (ll == null) return const [];
    return FacilityService.rank(items, ll, types: types);
  }

  NearbyFacility? nearest(FacilityType t) {
    final ll = locationController.latLng;
    if (ll == null) return null;
    return FacilityService.nearestOf(items, ll, t);
  }

  @visibleForTesting
  void resetForTest() {
    result = null;
    loading = false;
    widened = false;
  }
}

final nearbyFacilities = NearbyFacilitiesController();
