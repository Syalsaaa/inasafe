import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/app_data.dart';
import '../models/gempa.dart';
import '../models/models.dart';
import '../services/backend.dart';
import '../services/bmkg_service.dart';
import '../services/location_controller.dart';
import '../services/nearby_facilities.dart';
import '../services/remote_reports.dart';
import '../services/risk_service.dart';
import '../utils/format.dart';
import '../widgets/facility_widgets.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/map_widgets.dart';
import '../widgets/quake_widgets.dart';
import '../widgets/report_photos.dart';
import '../widgets/ui.dart';

/// Peta bencana: lokasi pengguna, risiko BNPB InaRISK, gempa BMKG, laporan warga
/// terverifikasi, dan fasilitas terdekat. Lokasi pengguna selalu dari
/// [locationController] (tidak ada lokasi bawaan lain).
class RiskMapScreen extends StatefulWidget {
  const RiskMapScreen({super.key});

  @override
  State<RiskMapScreen> createState() => _RiskMapScreenState();
}

class _RiskMapScreenState extends State<RiskMapScreen> {
  final _mapController = MapController();
  late final MapOptions _options;
  bool _ready = false;
  bool _centered = false;

  DisasterType _type = DisasterType.banjir;
  RiskRegion _selected = AppData.regions.first;
  bool _userPickedRegion = false;
  int _myRiskToken = 0;
  bool _showFacilities = true;
  bool _showQuakes = true;
  bool _showCommunity = true;
  List<IncidentReport> _community = [];

  RiskReading? _myRisk;
  bool _myRiskFailed = false;
  bool _myRiskLoading = false;

  @override
  void initState() {
    super.initState();
    final here = locationController.latLng;
    _options = inaMapOptions(
      center: here ?? kIndonesiaCenter,
      zoom: here != null ? 11 : 4.5,
      onReady: () {
        _ready = true;
        _maybeCenter();
      },
    );
    _centered = here != null;
    if (here != null) _selected = _nearestRegion(here);
    locationController.addListener(_maybeCenter);
    locationController.moveEpoch.addListener(_loadMyRisk);
    riskRepo.load(_type);
    nearbyFacilities.ensureLoaded();
    _loadMyRisk();
    if (Backend.configured) {
      RemoteReports.version.addListener(_loadCommunity);
      _loadCommunity();
    }
  }

  @override
  void dispose() {
    locationController.removeListener(_maybeCenter);
    locationController.moveEpoch.removeListener(_loadMyRisk);
    if (Backend.configured) {
      RemoteReports.version.removeListener(_loadCommunity);
    }
    _mapController.dispose();
    super.dispose();
  }

  /// Kota di daftar yang paling dekat dengan [p] (dipakai sebagai pilihan awal
  /// supaya panel tidak menampilkan kota acak yang jauh dari pengguna).
  RiskRegion _nearestRegion(LatLng p) {
    const dist = Distance();
    var best = AppData.regions.first;
    var bestD = double.infinity;
    for (final r in AppData.regions) {
      final d = dist.as(LengthUnit.Meter, p, r.center);
      if (d < bestD) {
        bestD = d;
        best = r;
      }
    }
    return best;
  }

  /// Pusatkan peta ke lokasi pengguna sekali, saat lokasi pertama tersedia.
  void _maybeCenter() {
    final ll = locationController.latLng;
    if (ll != null && !_userPickedRegion) {
      final near = _nearestRegion(ll);
      if (near.id != _selected.id) {
        // Ditunda ke frame berikutnya: bisa dipanggil dari callback peta.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_userPickedRegion) setState(() => _selected = near);
        });
      }
    }
    if (_centered || !_ready) return;
    if (ll == null) return;
    _centered = true;
    moveMapSafely(_mapController, ll, 11);
  }

  Future<void> _loadMyRisk() async {
    final ll = locationController.latLng;
    if (ll == null) return;
    final type = _type;
    // Token: hanya permintaan TERBARU yang boleh mengisi hasil. Sebelumnya,
    // mengganti jenis bencana saat permintaan lama masih jalan membuat
    // permintaan baru dibatalkan dan status tetap "Belum bisa dicek".
    final token = ++_myRiskToken;
    setState(() => _myRiskLoading = true);
    final r = await RiskService.fetch(type, ll.latitude, ll.longitude);
    if (!mounted || token != _myRiskToken) return;
    setState(() {
      _myRiskLoading = false;
      _myRisk = r;
      _myRiskFailed = r == null;
    });
  }

  void _retryRisk() {
    riskRepo.load(_type, force: true);
    _loadMyRisk();
  }

  Future<void> _loadCommunity() async {
    try {
      final l = await RemoteReports.verified();
      if (!mounted) return;
      setState(() => _community = l);
    } catch (_) {}
  }

  void _showReport(IncidentReport r) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CircleAvatar(child: Icon(r.type.icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${r.type.label} (laporan warga)',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 17)),
              ),
            ]),
            const SizedBox(height: 10),
            Text('Kejadian: ${fmtDateTime(r.occurredAt)}'),
            Text('Lokasi: ${r.locationText}'),
            const SizedBox(height: 8),
            Text(r.description),
            ReportPhotos(paths: r.photoPaths, remote: true),
            const SizedBox(height: 8),
            Text(
                r.reviewerName != null && r.reviewerName!.isNotEmpty
                    ? 'Diverifikasi oleh admin InaSafe: ${r.reviewerName}'
                    : 'Diverifikasi oleh admin InaSafe.',
                style: const TextStyle(
                    fontSize: 12, fontStyle: FontStyle.italic)),
            const Text(
                'Verifikasi bersifat internal InaSafe, bukan pernyataan resmi '
                    'BPBD atau instansi pemerintah.',
                style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  void _showFacility(NearbyFacility n) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        child: FacilityTile(item: n),
      ),
    );
  }

  void _select(RiskRegion r) {
    setState(() {
      _selected = r;
      _userPickedRegion = true;
    });
    if (_ready) moveMapSafely(_mapController, r.center, 10);
  }

  void _goToMe() {
    final ll = locationController.latLng;
    if (ll == null) {
      requestLocationWithRationale(context);
      return;
    }
    locationController.refresh();
    moveMapSafely(_mapController, ll, 13);
  }

  double _quakeSize(double mag) =>
      22.0 + (mag - 4.0).clamp(0.0, 4.0).toDouble() * 6.0;

  List<Gempa> _quakes() {
    final all = <Gempa>[...quakeRepo.m5];
    final l = quakeRepo.latest;
    if (l != null &&
        !all.any((g) => g.dateTime == l.dateTime && g.lat == l.lat)) {
      all.insert(0, l);
    }
    return all.where((g) => g.lat != null && g.lng != null).toList();
  }

  Color _markerColor(RiskRegion r) {
    final rd = riskRepo.reading(_type, r);
    if (rd == null) return Colors.grey;
    return rd.level?.color ?? Colors.blueGrey;
  }

  String _riskLabel(RiskReading? rd, {required bool failed}) {
    if (rd == null) return failed ? 'Belum bisa dicek' : 'Memuat data...';
    if (rd.noData) return 'Tidak ada data di titik ini';
    return 'Bahaya ${_type.label.toLowerCase()}: ${rd.level!.label}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Peta Bencana'),
        actions: [
          IconButton(
            tooltip: _showFacilities
                ? 'Sembunyikan fasilitas'
                : 'Tampilkan fasilitas terdekat',
            icon: Icon(_showFacilities
                ? Icons.local_hospital
                : Icons.local_hospital_outlined),
            onPressed: () => setState(() => _showFacilities = !_showFacilities),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: FlutterMap(
                      mapController: _mapController,
                      options: _options,
                      children: [
                        inaTileLayer(),
                        // Hanya lapisan di bawah ini yang dibangun ulang saat
                        // data berubah; FlutterMap dan tile tidak ikut.
                        ListenableBuilder(
                          listenable: riskRepo,
                          builder: (context, _) {
                            final rd = riskRepo.reading(_type, _selected);
                            final c = rd?.level?.color ?? Colors.blueGrey;
                            return CircleLayer(circles: [
                              CircleMarker(
                                point: _selected.center,
                                radius: 5000,
                                useRadiusInMeter: true,
                                color: c.withValues(alpha: 0.25),
                                borderColor: c,
                                borderStrokeWidth: 2,
                              ),
                            ]);
                          },
                        ),
                        ListenableBuilder(
                          listenable: Listenable.merge(
                              [quakeRepo, riskRepo, locationController, nearbyFacilities]),
                          builder: (context, _) => MarkerLayer(
                            markers: _markers(),
                          ),
                        ),
                        inaAttribution(const [
                          'Gempa: BMKG',
                          'Bahaya: BNPB InaRISK',
                        ]),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: _filters(cs),
                ),
                const Positioned(
                  top: 64,
                  left: 12,
                  right: 12,
                  child: MapTileErrorBanner(),
                ),
                Positioned(
                  right: 12,
                  bottom: 36,
                  child: ListenableBuilder(
                    listenable: locationController,
                    builder: (context, _) => FloatingActionButton.small(
                      heroTag: 'me',
                      tooltip: 'Ke lokasiku',
                      onPressed: locationController.status == LocationStatus.loading
                          ? null
                          : _goToMe,
                      child: locationController.status == LocationStatus.loading
                          ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _panel(cs),
        ],
      ),
    );
  }

  List<Marker> _markers() {
    final quakes = _showQuakes ? _quakes() : <Gempa>[];
    final me = locationController.latLng;
    return [
      for (final g in quakes)
        Marker(
          point: LatLng(g.lat!, g.lng!),
          width: _quakeSize(g.magnitude),
          height: _quakeSize(g.magnitude),
          child: GestureDetector(
            onTap: () => showQuakeDetail(context, g),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: magnitudeColor(g.magnitude).withValues(alpha: 0.45),
                border: Border.all(color: magnitudeColor(g.magnitude), width: 2),
              ),
              child: Text(g.magnitude.toStringAsFixed(1),
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
            ),
          ),
        ),
      if (_showFacilities)
        for (final n in nearbyFacilities.ranked().take(60))
          Marker(
            point: n.facility.location,
            width: 34,
            height: 34,
            child: GestureDetector(
              onTap: () => _showFacility(n),
              child: Container(
                decoration: BoxDecoration(
                  color: facilityColor(n.facility.type),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Icon(n.facility.type.icon, color: Colors.white, size: 17),
              ),
            ),
          ),
      if (_showCommunity)
        for (final r in _community)
          if (r.lat != null && r.lng != null)
            Marker(
              point: LatLng(r.lat!, r.lng!),
              width: 36,
              height: 36,
              child: GestureDetector(
                onTap: () => _showReport(r),
                child: Container(
                  decoration: BoxDecoration(
                    color: Brand.navyLight,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(r.type.icon, color: Colors.white, size: 18),
                ),
              ),
            ),
      for (final r in AppData.regions)
        Marker(
          point: r.center,
          width: 44,
          height: 44,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => _select(r),
            child: Icon(Icons.location_on, size: 40, color: _markerColor(r)),
          ),
        ),
      if (me != null) userMarker(me),
    ];
  }

  Widget _filters(ColorScheme cs) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: cs.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final t in DisasterTypeX.riskTypes)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              avatar: Icon(t.icon, size: 16),
              label: Text(t.label),
              selected: _type == t,
              onSelected: (_) {
                setState(() {
                  _type = t;
                  _myRisk = null;
                  _myRiskFailed = false;
                });
                riskRepo.load(t);
                _loadMyRisk();
              },
            ),
          ),
        if (Backend.configured)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              avatar: const Icon(Icons.groups, size: 16),
              label: const Text('Laporan warga'),
              selected: _showCommunity,
              onSelected: (v) => setState(() => _showCommunity = v),
            ),
          ),
        FilterChip(
          avatar: const Icon(Icons.vibration, size: 16),
          label: const Text('Gempa BMKG'),
          selected: _showQuakes,
          onSelected: (v) => setState(() => _showQuakes = v),
        ),
      ]),
    ),
  );

  Widget _panel(ColorScheme cs) {
    return ListenableBuilder(
      listenable: Listenable.merge([riskRepo, locationController]),
      builder: (context, _) {
        final reading = riskRepo.reading(_type, _selected);
        final levelColor = reading?.level?.color ?? Colors.blueGrey;
        final myColor = _myRisk?.level?.color ?? Colors.blueGrey;
        final quakeCount = _showQuakes ? _quakes().length : 0;
        return Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (locationController.hasLocation)
                  Row(children: [
                    const Icon(Icons.my_location, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                          'Di lokasimu (${locationController.place?.title ?? locationController.coordsText})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                          _myRiskLoading && _myRisk == null
                              ? 'Memuat...'
                              : _riskLabel(_myRisk, failed: _myRiskFailed),
                          style: const TextStyle(color: Colors.white, fontSize: 12)),
                      backgroundColor: myColor,
                    ),
                  ])
                else
                  const LocationCard(compact: true),
                const Divider(height: 18),
                Row(children: [
                  Expanded(
                    child: DropdownButton<RiskRegion>(
                      isExpanded: true,
                      value: _selected,
                      items: [
                        for (final r in AppData.regions)
                          DropdownMenuItem(value: r, child: Text(r.name)),
                      ],
                      onChanged: (r) => r == null ? null : _select(r),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Chip(
                    label: Text(_riskLabel(reading, failed: riskRepo.failed(_type, _selected)),
                        style: const TextStyle(color: Colors.white)),
                    backgroundColor: levelColor,
                  ),
                ]),
                if (_myRiskFailed || riskRepo.failed(_type, _selected))
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 2),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          'Data BNPB InaRISK belum bisa diambil'
                              '${RiskService.lastError == null ? '' : ' (${RiskService.lastError})'}.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: cs.error),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: riskRepo.loading || _myRiskLoading ? null : _retryRisk,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba lagi'),
                      ),
                    ]),
                  ),
                Text(
                  _showQuakes
                      ? 'Gempa BMKG: $quakeCount titik (M 5.0+ terbaru). Ketuk lingkaran untuk detail.'
                      : 'Lapisan gempa BMKG dimatikan.',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  'Sumber risiko: BNPB InaRISK (indeks bahaya; titik kota = pusat kota, bukan '
                      'seluruh wilayah). Rendah < 0,33, Sedang < 0,67, Tinggi ≥ 0,67. Abu-abu = '
                      'belum dimuat/belum bisa dicek (bukan berarti aman). Cek resmi di '
                      'inarisk.bnpb.go.id. Fasilitas: © OpenStreetMap contributors.',
                  style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: cs.onSurfaceVariant),
                ),
                if (riskRepo.loading) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                      value: riskRepo.total == 0 ? null : riskRepo.done / riskRepo.total),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}