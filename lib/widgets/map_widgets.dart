import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';

/// Konfigurasi peta bersama (Peta Risiko, pemilih lokasi, detail laporan admin).
///
/// ANALISIS MASALAH "peta berubah jadi kotak-kotak persegi saat di-zoom":
/// kode lama membuat `FlutterMap` tanpa batas zoom, tanpa batas kamera, dan
/// dengan rotasi gestur aktif. Akibatnya:
///  1. Zoom berlebih: server OSM hanya punya tile sampai z19. Di atas itu (atau
///     saat tile z lebih tinggi gagal/lambat dimuat), flutter_map memperbesar
///     tile lama sehingga tampak sebagai kotak-kotak piksel besar.
///  2. Rotasi tak sengaja: pinch-zoom dua jari ikut memutar peta, sehingga
///     grid tile terlihat sebagai persegi miring/terdistorsi.
///  3. Tile gagal (jaringan lemah / OSM membatasi) menjadi persegi kosong tanpa
///     pemberitahuan, dan seluruh FlutterMap ikut dibangun ulang setiap progres
///     InaRISK (ListenableBuilder membungkus peta), sehingga tile berkedip.
/// Perbaikan: minZoom/maxZoom, kamera dibatasi, rotasi dimatikan, tile layer
/// satu konfigurasi (dengan buffer dan fade-in), pemberitahuan bila tile gagal,
/// dan hanya lapisan penanda yang dibangun ulang (bukan petanya).
/// Catatan: penyebab ini disimpulkan dari kode dan perilaku flutter_map; tidak
/// bisa direproduksi di lingkungan pengembangan tanpa perangkat.
const double kMapMinZoom = 3;
const double kMapMaxZoom = 18;

/// Batas kamera (Indonesia + sekitarnya).
final LatLngBounds kIndonesiaBounds =
LatLngBounds(const LatLng(-16, 92), const LatLng(10, 145));

const LatLng kIndonesiaCenter = LatLng(-2.5, 118);

/// true bila [p] berada di dalam batas kamera Indonesia.
bool isInIndonesiaBounds(LatLng p) => kIndonesiaBounds.contains(p);

/// Pastikan titik tidak keluar dari [kIndonesiaBounds].
///
/// PERBAIKAN error `MapCamera is no longer within the cameraConstraint`:
/// lokasi perangkat/emulator bisa berada di luar Indonesia (mis. Mountain View,
/// California). Jika dipakai langsung sebagai `initialCenter`, kamera awal
/// melanggar `cameraConstraint` dan assertion flutter_map gagal. Titik di luar
/// batas diganti dengan pusat Indonesia.
LatLng clampToIndonesia(LatLng? p) {
  if (p == null) return kIndonesiaCenter;
  if (p.latitude.isNaN || p.longitude.isNaN) return kIndonesiaCenter;
  return isInIndonesiaBounds(p) ? p : kIndonesiaCenter;
}

/// Zoom aman: bila titik asli di luar Indonesia, tampilkan seluruh negeri.
double _safeZoom(LatLng? p, double zoom) {
  final inside = p != null && isInIndonesiaBounds(p);
  final z = inside ? zoom : 5.0;
  return z.clamp(kMapMinZoom, kMapMaxZoom).toDouble();
}

/// true selama beberapa detik setelah tile gagal dimuat berulang kali.
final ValueNotifier<bool> mapTilesFailing = ValueNotifier<bool>(false);
int _errorCount = 0;
Timer? _decay;

void _onTileError(Object error) {
  _errorCount++;
  if (_errorCount >= 3 && !mapTilesFailing.value) mapTilesFailing.value = true;
  _decay?.cancel();
  _decay = Timer(const Duration(seconds: 15), () {
    _errorCount = 0;
    mapTilesFailing.value = false;
  });
}

/// Pindahkan kamera dengan aman: bila [target] di luar Indonesia, kamera
/// ditampilkan di pusat Indonesia (bukan menempel di tepi batas).
void moveMapSafely(MapController c, LatLng target, double zoom) {
  if (isInIndonesiaBounds(target)) {
    c.move(target, zoom.clamp(kMapMinZoom, kMapMaxZoom).toDouble());
  } else {
    c.move(kIndonesiaCenter, 5);
  }
}

MapOptions inaMapOptions({
  LatLng? center,
  double zoom = 5,
  void Function(TapPosition, LatLng)? onTap,
  bool interactive = true,
  VoidCallback? onReady,
}) =>
    MapOptions(
      initialCenter: clampToIndonesia(center),
      initialZoom: _safeZoom(center, zoom),
      minZoom: kMapMinZoom,
      maxZoom: kMapMaxZoom,
      cameraConstraint: CameraConstraint.containCenter(bounds: kIndonesiaBounds),
      interactionOptions: InteractionOptions(
        flags: interactive
            ? InteractiveFlag.all & ~InteractiveFlag.rotate
            : InteractiveFlag.none,
      ),
      onTap: onTap,
      onMapReady: onReady,
    );

/// Tile OpenStreetMap resmi (tile.openstreetmap.org) dengan User-Agent aplikasi
/// sesuai kebijakan penggunaan tile OSM. Untuk produksi trafik besar, ganti ke
/// penyedia tile berbayar / hosting sendiri (kebijakan OSM melarang beban berat).
Widget inaTileLayer() => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: appPackageName,
  maxNativeZoom: 19,
  maxZoom: kMapMaxZoom,
  keepBuffer: 2,
  panBuffer: 1,
  tileDisplay: const TileDisplay.fadeIn(duration: Duration(milliseconds: 150)),
  evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
  errorTileCallback: (tile, error, stackTrace) => _onTileError(error),
);

/// Atribusi OpenStreetMap (wajib) + sumber data lain.
Widget inaAttribution([List<String> extra = const []]) => RichAttributionWidget(
  attributions: [
    TextSourceAttribution(
      '© OpenStreetMap contributors',
      onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'),
          mode: LaunchMode.externalApplication),
    ),
    for (final e in extra) TextSourceAttribution(e),
  ],
);

/// Titik biru lokasi pengguna.
Marker userMarker(LatLng p) => Marker(
  point: p,
  width: 28,
  height: 28,
  child: Container(
    decoration: BoxDecoration(
      color: const Color(0xFF1E88E5),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)],
    ),
  ),
);

/// Pin merah untuk titik yang dipilih (lokasi kejadian).
Marker pinMarker(LatLng p, {Color color = const Color(0xFFD32F2F)}) => Marker(
  point: p,
  width: 44,
  height: 44,
  alignment: Alignment.topCenter,
  child: Icon(Icons.location_on, size: 44, color: color),
);

/// Banner kecil "peta gagal dimuat" (taruh di Stack di atas peta).
class MapTileErrorBanner extends StatelessWidget {
  const MapTileErrorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: mapTilesFailing,
      builder: (context, failing, _) {
        if (!failing) return const SizedBox.shrink();
        return Material(
          color: const Color(0xFF7A4B00),
          borderRadius: BorderRadius.circular(12),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                    'Sebagian peta belum termuat (internet lemah atau server '
                        'peta sibuk). Area kosong bukan berarti tidak ada daratan.',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ]),
          ),
        );
      },
    );
  }
}