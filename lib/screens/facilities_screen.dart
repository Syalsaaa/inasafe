import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/models.dart';
import '../services/facility_service.dart';
import '../services/location_controller.dart';
import '../services/nearby_facilities.dart';
import '../widgets/facility_widgets.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/map_widgets.dart';
import '../widgets/ui.dart';

/// Pencari fasilitas darurat: kesehatan (RS, Puskesmas, klinik, lainnya) dan
/// penanggulangan bencana (damkar, BPBD, titik evakuasi), selalu diurutkan dari
/// yang terdekat ke lokasi pengguna saat ini. Data: OpenStreetMap.
class FacilitiesScreen extends StatefulWidget {
  const FacilitiesScreen({super.key});

  @override
  State<FacilitiesScreen> createState() => _FacilitiesScreenState();
}

class _FacilitiesScreenState extends State<FacilitiesScreen> {
  FacilityType? _filter;

  static const _health = {
    FacilityType.rumahSakit,
    FacilityType.puskesmas,
    FacilityType.klinik,
    FacilityType.kesehatanLain,
  };
  static const _response = {
    FacilityType.damkar,
    FacilityType.bpbd,
    FacilityType.evakuasi,
  };

  @override
  void initState() {
    super.initState();
    locationController.refresh(requestPermission: false);
    nearbyFacilities.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: GradientAppBar(
          title: const Text('Fasilitas Darurat'),
          actions: [
            ListenableBuilder(
              listenable: nearbyFacilities,
              builder: (context, _) => IconButton(
                tooltip: 'Muat ulang',
                onPressed: nearbyFacilities.loading
                    ? null
                    : () => nearbyFacilities.load(force: true),
                icon: const Icon(Icons.refresh),
              ),
            ),
          ],
          bottom: const TabBar(
            // Scrollable: label panjang ("Tanggap Bencana") tidak terpotong di
            // layar sempit / font sistem besar.
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.local_hospital), text: 'Kesehatan'),
              Tab(icon: Icon(Icons.shield), text: 'Tanggap Bencana'),
              Tab(icon: Icon(Icons.map), text: 'Peta'),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([nearbyFacilities, locationController]),
          builder: (context, _) {
            if (!locationController.hasLocation) {
              return const LocationRequiredView(
                  purpose: 'menampilkan fasilitas terdekat');
            }
            return TabBarView(children: [
              _list(_health, IllustrationKind.hospital, 'Layanan kesehatan terdekat',
                  'Rumah sakit, Puskesmas, klinik, dan fasilitas kesehatan lain.'),
              _list(_response, IllustrationKind.emergency, 'Penanggulangan bencana',
                  'Pemadam kebakaran, kantor BPBD, dan titik evakuasi.'),
              _map(),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list(Set<FacilityType> group, IllustrationKind kind, String title,
      String subtitle) {
    final n = nearbyFacilities;
    final types = group.toList()..sort((a, b) => a.index.compareTo(b.index));
    final all = n.ranked(types: group);
    final shown = _filter != null && group.contains(_filter)
        ? all.where((e) => e.facility.type == _filter).toList()
        : all;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        IllustrationBanner(kind: kind, title: title, subtitle: subtitle, height: 120),
        const SizedBox(height: 10),
        const LocationCard(compact: true),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text('Semua (${all.length})'),
                selected: _filter == null || !group.contains(_filter),
                onSelected: (_) => setState(() => _filter = null),
              ),
            ),
            for (final t in types)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  avatar: Icon(t.icon, size: 16),
                  label: Text(t.label),
                  selected: _filter == t,
                  onSelected: (_) => setState(() => _filter = t),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        if (n.loading && n.result == null)
          const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()))
        else if (n.failed && n.items.isEmpty)
          EmptyState(
            title: 'Data fasilitas tidak bisa dimuat',
            message: 'Periksa koneksi internet lalu muat ulang. Ini bukan berarti '
                'tidak ada fasilitas di dekatmu. Dalam keadaan darurat hubungi 112.'
                '${FacilityService.lastError == null ? '' : '\n\nDetail teknis: ${FacilityService.lastError}'}',
            actions: [
              FilledButton.icon(
                onPressed: n.loading ? null : () => n.load(force: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Muat ulang'),
              ),
            ],
          )
        else if (shown.isEmpty)
          const EmptyState(
            title: 'Tidak ditemukan',
            message: 'Tidak ada fasilitas jenis ini di data OpenStreetMap pada '
                'radius pencarian. Data OSM bisa belum lengkap.',
          )
        else
          for (final f in shown) FacilityTile(item: f),
        const SizedBox(height: 8),
        FacilitySourceNote(result: n.result, widened: n.widened),
      ],
    );
  }

  Widget _map() {
    final me = locationController.latLng!;
    final list = nearbyFacilities.ranked().take(80).toList();
    return Stack(children: [
      FlutterMap(
        options: inaMapOptions(center: me, zoom: 13),
        children: [
          inaTileLayer(),
          MarkerLayer(markers: [
            for (final n in list)
              Marker(
                point: n.facility.location,
                width: 36,
                height: 36,
                child: GestureDetector(
                  onTap: () => showModalBottomSheet(
                    context: context,
                    showDragHandle: true,
                    builder: (_) => Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      child: FacilityTile(item: n),
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: facilityColor(n.facility.type),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(n.facility.type.icon, color: Colors.white, size: 18),
                  ),
                ),
              ),
            userMarker(me),
          ]),
          inaAttribution(),
        ],
      ),
      const Positioned(top: 8, left: 12, right: 12, child: MapTileErrorBanner()),
    ]);
  }
}
