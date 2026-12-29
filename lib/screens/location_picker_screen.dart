import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/location_controller.dart';
import '../widgets/map_widgets.dart';
import '../widgets/ui.dart';

/// Pilih titik di peta (mis. lokasi kejadian yang berbeda dari posisi pengguna).
/// Mengembalikan [LatLng] yang dipilih lewat Navigator.pop.
class LocationPickerScreen extends StatefulWidget {
  final LatLng? initial;
  final String title;
  const LocationPickerScreen(
      {super.key, this.initial, this.title = 'Pilih lokasi kejadian'});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _controller = MapController();
  LatLng? _picked;
  late final MapOptions _options;

  @override
  void initState() {
    super.initState();
    _picked = widget.initial;
    final start = widget.initial ?? locationController.latLng;
    _options = inaMapOptions(
      center: start ?? kIndonesiaCenter,
      zoom: start != null ? 15 : 5,
      onTap: (_, p) => setState(() => _picked = p),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = locationController.latLng;
    return Scaffold(
      appBar: GradientAppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            FlutterMap(
              mapController: _controller,
              options: _options,
              children: [
                inaTileLayer(),
                MarkerLayer(markers: [
                  if (me != null) userMarker(me),
                  if (_picked != null) pinMarker(_picked!),
                ]),
                inaAttribution(),
              ],
            ),
            const Positioned(
                top: 8, left: 12, right: 12, child: MapTileErrorBanner()),
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 0),
                    padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Ketuk peta untuk menaruh pin',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                _picked == null
                    ? 'Belum ada titik dipilih'
                    : 'Titik: ${_picked!.latitude.toStringAsFixed(5)}, ${_picked!.longitude.toStringAsFixed(5)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(children: [
                if (me != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _picked = me);
                        moveMapSafely(_controller, me, 16);
                      },
                      icon: const Icon(Icons.my_location),
                      label: const Text('Lokasiku'),
                    ),
                  ),
                if (me != null) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                    _picked == null ? null : () => Navigator.pop(context, _picked),
                    icon: const Icon(Icons.check),
                    label: const Text('Gunakan titik ini'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}