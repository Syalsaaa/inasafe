import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/app_data.dart';
import '../models/profile.dart';
import '../services/location_controller.dart';
import '../services/nowcast_service.dart';
import '../services/profile_store.dart';
import '../services/weather_service.dart';
import '../utils/format.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/ui.dart';

/// Dari mana lokasi cuaca diambil.
enum _Src { current, home, city }

/// Cuaca, kualitas udara, dan peringatan dini memakai lokasi dari
/// [locationController] secara otomatis. Tidak ada kota contoh bawaan: bila
/// lokasi tidak tersedia, pengguna memilih sendiri (lokasi rumah / kota).
class ConditionScreen extends StatefulWidget {
  const ConditionScreen({super.key});

  @override
  State<ConditionScreen> createState() => _ConditionScreenState();
}

class _ConditionScreenState extends State<ConditionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 3, vsync: this);
  late final List<Place> _regionPlaces = AppData.regions
      .map((r) => Place(r.name, r.center.latitude, r.center.longitude))
      .toList();

  _Src _src = _Src.current;
  Place? _city; // dipilih manual
  HomeLocation? _home;
  Place? _target; // titik yang sedang dimuat
  String? _loadedKey;
  Future<WeatherData>? _weather;
  Future<AirData>? _air;

  @override
  void initState() {
    super.initState();
    _tc.index = conditionTabNotifier.value.clamp(0, 2).toInt();
    _tc.addListener(() {
      if (!_tc.indexIsChanging) conditionTabNotifier.value = _tc.index;
    });
    conditionTabNotifier.addListener(_onTabRequest);
    locationController.addListener(_sync);
    ProfileStore.loadHome().then((h) {
      if (!mounted) return;
      _home = h;
      _sync();
    });
    if (locationController.status == LocationStatus.idle) {
      locationController.refresh(requestPermission: false);
    }
    _sync();
  }

  @override
  void dispose() {
    conditionTabNotifier.removeListener(_onTabRequest);
    locationController.removeListener(_sync);
    _tc.dispose();
    super.dispose();
  }

  void _onTabRequest() {
    final v = conditionTabNotifier.value.clamp(0, 2).toInt();
    if (v != _tc.index) _tc.animateTo(v);
  }

  /// Menentukan titik target menurut sumber yang dipilih. Lokasi terkini
  /// (GPS atau tersimpan) -> bila tidak ada, lokasi rumah -> bila tidak ada,
  /// tidak ada target (pengguna harus memilih).
  (Place?, String) _resolve() {
    final c = locationController;
    switch (_src) {
      case _Src.city:
        if (_city != null) return (_city, 'Kota pilihanmu');
        break;
      case _Src.home:
        final h = _home;
        if (h != null) {
          return (Place(h.label.isEmpty ? 'Lokasi rumah' : h.label, h.lat, h.lng),
              'Lokasi rumah');
        }
        break;
      case _Src.current:
        break;
    }
    final ll = c.latLng;
    if (ll != null) {
      final tag = c.isLive
          ? 'Lokasi saat ini'
          : c.fromSaved
              ? 'Lokasi tersimpan'
              : 'Perkiraan lokasi terakhir';
      return (Place(c.label, ll.latitude, ll.longitude), tag);
    }
    final h = _home;
    if (h != null) {
      return (Place(h.label.isEmpty ? 'Lokasi rumah' : h.label, h.lat, h.lng),
          'Lokasi rumah (lokasi saat ini tidak tersedia)');
    }
    return (null, '');
  }

  void _sync({bool force = false}) {
    if (!mounted) return;
    final (p, _) = _resolve();
    final key = p == null
        ? 'none'
        : '${p.lat.toStringAsFixed(2)},${p.lng.toStringAsFixed(2)}';
    setState(() {
      _target = p;
      if (p == null) {
        _weather = null;
        _air = null;
        _loadedKey = null;
      } else if (force || key != _loadedKey) {
        _loadedKey = key;
        _weather = WeatherService.weather(p.lat, p.lng);
        _air = WeatherService.air(p.lat, p.lng);
      }
    });
  }

  Future<void> _chooseSource() async {
    final sortedCities = [..._regionPlaces]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    var query = '';
    final r = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? sortedCities
              : sortedCities
                  .where((p) => p.name.toLowerCase().contains(q))
                  .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.95,
            builder: (_, sc) => ListView(controller: sc, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Tampilkan cuaca untuk',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.my_location),
                title: const Text('Lokasi saat ini'),
                subtitle: Text(locationController.hasLocation
                    ? locationController.label
                    : 'Belum tersedia'),
                onTap: () => Navigator.pop(ctx, _Src.current),
              ),
              if (_home != null)
                ListTile(
                  leading: const Icon(Icons.home),
                  title: const Text('Lokasi rumah'),
                  subtitle:
                      Text(_home!.label.isEmpty ? 'Titik rumah' : _home!.label),
                  onTap: () => Navigator.pop(ctx, _Src.home),
                ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari kota (urutan A–Z)...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setSheetState(() => query = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text('Atau pilih kota (${filtered.length} • A–Z)',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Kota tidak ditemukan.'),
                )
              else
                for (final p in filtered)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.location_city),
                    title: Text(p.name),
                    onTap: () => Navigator.pop(ctx, p),
                  ),
            ]),
          );
        },
      ),
    );
    if (r == null || !mounted) return;
    if (r is Place) {
      _src = _Src.city;
      _city = r;
    } else if (r is _Src) {
      _src = r;
      if (r == _Src.current && !locationController.hasLocation) {
        await requestLocationWithRationale(context);
      }
    }
    _sync(force: true);
  }

  Future<void> _refreshAll() async {
    if (_src == _Src.current) {
      await locationController.refresh(requestPermission: false);
    }
    _sync(force: true);
    alertRepo.refresh();
  }

  List<String?> get _regionNames {
    if (_src == _Src.current || _src == _Src.home && _home == null) {
      final pl = locationController.place;
      if (pl != null && locationController.hasLocation) {
        return [pl.district, pl.city, pl.province];
      }
    }
    return [_target?.name];
  }

  @override
  Widget build(BuildContext context) {
    final (_, tag) = _resolve();
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Cuaca, Udara & Peringatan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshAll,
          ),
        ],
        bottom: TabBar(controller: _tc, tabs: const [
          Tab(icon: Icon(Icons.wb_cloudy), text: 'Cuaca'),
          Tab(icon: Icon(Icons.air), text: 'Udara'),
          Tab(icon: Icon(Icons.warning_amber), text: 'Peringatan'),
        ]),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(children: [
              const Icon(Icons.place),
              const SizedBox(width: 8),
              Expanded(
                child: _target == null
                    ? const Text('Lokasi belum dipilih',
                        style: TextStyle(fontWeight: FontWeight.w600))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_target!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(tag, style: const TextStyle(fontSize: 11.5)),
                        ],
                      ),
              ),
              TextButton.icon(
                onPressed: _chooseSource,
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Ganti'),
              ),
            ]),
          ),
          Expanded(
            child: TabBarView(controller: _tc, children: [
              _target == null
                  ? _NoLocation(onPick: _chooseSource)
                  : _WeatherTab(future: _weather, onRetry: () => _sync(force: true)),
              _target == null
                  ? _NoLocation(onPick: _chooseSource)
                  : _AirTab(future: _air, onRetry: () => _sync(force: true)),
              _AlertsTab(regionNames: _regionNames, hasTarget: _target != null),
            ]),
          ),
        ],
      ),
    );
  }
}

class _NoLocation extends StatelessWidget {
  final VoidCallback onPick;
  const _NoLocation({required this.onPick});

  @override
  Widget build(BuildContext context) {
    return LocationRequiredView(
      purpose: 'menampilkan cuaca dan kualitas udara',
      extra: [
        OutlinedButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.location_city),
          label: const Text('Pilih kota secara manual'),
        ),
      ],
    );
  }
}

Widget _loading() => const Center(child: CircularProgressIndicator());

Widget _error(String msg, VoidCallback onRetry) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 56),
          const SizedBox(height: 10),
          Text(msg, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ]),
      ),
    );

/// Label waktu + status sumber (terkini / tersimpan) di bawah data.
Widget _freshness(DateTime? at, bool fromCache) {
  return Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: fromCache ? Colors.amber.shade100 : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      fromCache
          ? 'Tidak ada koneksi: menampilkan data TERSIMPAN dari ${fmtDateTime(at)}. '
              'Kondisi sebenarnya bisa berbeda.'
          : 'Diperbarui ${at == null ? '-' : fmtDateTime(at)}',
      textAlign: TextAlign.center,
      style: TextStyle(
          fontSize: 11.5, color: fromCache ? Colors.black87 : null),
    ),
  );
}

const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

// =====================================================================
// Cuaca
// =====================================================================
class _WeatherTab extends StatelessWidget {
  final Future<WeatherData>? future;
  final VoidCallback onRetry;
  const _WeatherTab({required this.future, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (future == null) return _loading();
    return FutureBuilder<WeatherData>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return _loading();
        if (snap.hasError || snap.data == null) {
          return _error(
              'Cuaca tidak dapat dimuat dan belum ada data tersimpan. '
              'Ini BUKAN berarti cuaca aman. Periksa koneksi lalu coba lagi.',
              onRetry);
        }
        final w = snap.data!;
        final info = weatherInfo(w.code);
        final ind = rainIndicator(w.days);
        final todayProb = w.days.isEmpty ? null : w.days.first.rainProb;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B3C6E), Color(0xFF42A5F5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(children: [
                Icon(info.icon, color: Colors.white, size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${w.temp.toStringAsFixed(0)}°C',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 42,
                              fontWeight: FontWeight.w800)),
                      Text(info.label,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(
                          'Terasa ${w.feels.toStringAsFixed(0)}°C • Lembap ${w.humidity}% • Angin ${w.windKmh.toStringAsFixed(0)} km/j',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5)),
                      Text(
                          'Hujan saat ini ${w.precipitation.toStringAsFixed(1)} mm'
                          '${todayProb == null ? '' : ' • peluang hari ini $todayProb%'}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5)),
                    ],
                  ),
                ),
              ]),
            ),
            _freshness(w.fetchedAt, w.fromCache),
            const SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: ind.color, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.water_drop, color: ind.color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Indikator hujan: ${ind.title}',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: ind.color)),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(ind.text),
                    const SizedBox(height: 6),
                    const Text(
                      'Ini PRAKIRAAN curah hujan 3 hari, bukan peringatan resmi dan '
                      'bukan prakiraan banjir. Peringatan resmi ada di tab Peringatan (BMKG).',
                      style: TextStyle(
                          fontSize: 11.5, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text('Prakiraan 7 hari',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (final d in w.days)
              Card(
                child: ListTile(
                  leading: Icon(weatherInfo(d.code).icon,
                      color: Theme.of(context).colorScheme.primary),
                  title: Text(
                      '${_hari[d.date.weekday - 1]}, ${d.date.day}/${d.date.month}'),
                  subtitle: Text(
                      '${weatherInfo(d.code).label} • ${rainLabel(d.rainMm)}\n'
                      'Hujan ${d.rainMm.toStringAsFixed(1)} mm • peluang ${d.rainProb}%'),
                  isThreeLine: true,
                  trailing: Text(
                      '${d.tMax.toStringAsFixed(0)}° / ${d.tMin.toStringAsFixed(0)}°',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Sumber data: Open-Meteo (open-meteo.com), model prakiraan global. '
              'Klasifikasi hujan mengikuti kategori curah hujan harian BMKG.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5),
            ),
          ],
        );
      },
    );
  }
}

// =====================================================================
// Udara
// =====================================================================
class _AirTab extends StatelessWidget {
  final Future<AirData>? future;
  final VoidCallback onRetry;
  const _AirTab({required this.future, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (future == null) return _loading();
    return FutureBuilder<AirData>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return _loading();
        if (snap.hasError || snap.data == null || snap.data!.usAqi == null) {
          return _error(
              'Data kualitas udara tidak tersedia. Ini BUKAN berarti udara bersih.',
              onRetry);
        }
        final a = snap.data!;
        final info = aqiInfo(a.usAqi!);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Container(
                width: 150,
                height: 150,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: info.color,
                  boxShadow: [
                    BoxShadow(
                        color: info.color.withValues(alpha: 0.4),
                        blurRadius: 24,
                        spreadRadius: 4),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${a.usAqi}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.w800)),
                    const Text('US AQI',
                        style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(info.label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold, color: info.color)),
            _freshness(a.fetchedAt, a.fromCache),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Icon(Icons.health_and_safety),
                  const SizedBox(width: 10),
                  Expanded(child: Text(info.advice)),
                ]),
              ),
            ),
            Row(children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Text(a.pm25?.toStringAsFixed(1) ?? '-',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      const Text('PM2.5 (µg/m³)',
                          style: TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
              ),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Text(a.pm10?.toStringAsFixed(1) ?? '-',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      const Text('PM10 (µg/m³)',
                          style: TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Saat ada kebakaran hutan dan lahan (karhutla), asap bisa membuat '
                  'udara cepat memburuk. Gunakan masker N95/KN95, kurangi aktivitas '
                  'di luar, dan ikuti arahan pemerintah daerah. Masker kain biasa '
                  'kurang efektif menyaring asap halus.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sumber data: Open-Meteo / CAMS ENSEMBLE (model, bukan alat ukur di lokasimu). '
              'Skala US AQI, dapat berbeda dari ISPU resmi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5),
            ),
          ],
        );
      },
    );
  }
}

// =====================================================================
// Peringatan dini cuaca BMKG
// =====================================================================
class _AlertsTab extends StatefulWidget {
  final List<String?> regionNames;
  final bool hasTarget;
  const _AlertsTab({required this.regionNames, required this.hasTarget});

  @override
  State<_AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<_AlertsTab> {
  String _q = '';

  void _detail(WeatherAlert a) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: _AlertDetail(alert: a),
        ),
      ),
    );
  }

  Widget _tile(WeatherAlert a, {bool highlight = false}) => Card(
        shape: highlight
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Colors.deepOrange, width: 1.5))
            : null,
        child: ListTile(
          onTap: () => _detail(a),
          leading: const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.warning_amber, color: Colors.white),
          ),
          title: Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
              '${a.published.isEmpty ? '' : '${a.published}\n'}${a.description}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: alertRepo,
      builder: (context, _) {
        final q = _q.trim().toLowerCase();
        final mine =
            widget.hasTarget ? alertRepo.forRegions(widget.regionNames) : <WeatherAlert>[];
        final list = alertRepo.alerts
            .where((a) =>
                q.isEmpty ||
                a.title.toLowerCase().contains(q) ||
                a.description.toLowerCase().contains(q))
            .toList();
        final upd = alertRepo.lastUpdated;
        return RefreshIndicator(
          onRefresh: alertRepo.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const IllustrationBanner(
                kind: IllustrationKind.weather,
                title: 'Peringatan Dini Cuaca BMKG',
                subtitle: 'Resmi BMKG (bertahan 2–6 jam sesuai masa berlaku CAP).',
                height: 104,
              ),
              const SizedBox(height: 10),
              if (alertRepo.loading && !alertRepo.loaded)
                const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CircularProgressIndicator()))
              else if (alertRepo.error != null && !alertRepo.loaded)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Column(children: [
                    const Icon(Icons.cloud_off, size: 56),
                    const SizedBox(height: 10),
                    Text(
                        '${alertRepo.error!}\nPeringatan TIDAK dapat diperiksa saat ini '
                        '(bukan berarti tidak ada peringatan).',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      FilledButton(
                          onPressed: alertRepo.refresh,
                          child: const Text('Coba lagi')),
                      OutlinedButton(
                        onPressed: () => launchUrl(
                            Uri.parse('https://www.bmkg.go.id'),
                            mode: LaunchMode.externalApplication),
                        child: const Text('Buka situs BMKG'),
                      ),
                    ]),
                  ]),
                )
              else ...[
                if (!alertRepo.fresh)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(
                        'Data tersimpan dari ${fmtDateTime(upd)}; pembaruan gagal. '
                        'Peringatan terbaru mungkin belum tampil.',
                        style: const TextStyle(fontSize: 12, color: Colors.black87)),
                  ),
                Text('Peringatan di wilayahmu',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (!widget.hasTarget)
                  const Text(
                      'Pilih lokasi (tombol Ganti) agar peringatan dicocokkan dengan wilayahmu.')
                else if (mine.isEmpty)
                  const Text(
                      'Tidak ada peringatan BMKG yang menyebut wilayahmu pada data ini. '
                      'Ini bukan jaminan aman: pencocokan berdasarkan nama wilayah. '
                      'Periksa daftar lengkap di bawah dan situs BMKG.',
                      style: TextStyle(fontSize: 13))
                else
                  for (final a in mine) _tile(a, highlight: true),
                const SizedBox(height: 14),
                Text('Semua peringatan aktif (${alertRepo.alerts.length})',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                    hintText: 'Cari provinsi atau wilayah',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: Center(
                      child: Text(
                          'Tidak ada peringatan dini cuaca aktif yang cocok pada data BMKG terakhir.',
                          textAlign: TextAlign.center),
                    ),
                  )
                else
                  for (final a in list) _tile(a),
                const SizedBox(height: 8),
                Text(
                  'Sumber: Peringatan Dini Cuaca BMKG (CAP)'
                  '${upd != null ? '\nDiperbarui pukul ${hhmm(upd)} • otomatis tiap 10 menit' : ''}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _AlertDetail extends StatelessWidget {
  final WeatherAlert alert;
  const _AlertDetail({required this.alert});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CapDetail>(
      future: NowcastService.detail(alert.link),
      builder: (context, snap) {
        final head = Row(children: [
          const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.warning_amber, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(alert.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
        ]);
        if (snap.connectionState != ConnectionState.done) {
          return Column(children: [
            head,
            const SizedBox(height: 40),
            const CircularProgressIndicator(),
          ]);
        }
        if (snap.hasError || snap.data == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              head,
              const SizedBox(height: 12),
              Text(alert.description),
              const SizedBox(height: 12),
              const Text('Detail lengkap tidak dapat dimuat.',
                  style: TextStyle(fontStyle: FontStyle.italic)),
            ],
          );
        }
        final d = snap.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head,
            const SizedBox(height: 12),
            if (d.event.isNotEmpty)
              Chip(label: Text(d.event), visualDensity: VisualDensity.compact),
            if (d.headline.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(d.headline,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            Text(d.description.isNotEmpty ? d.description : alert.description),
            const SizedBox(height: 10),
            Builder(builder: (_) {
              final eff = DateTime.tryParse(d.effective);
              final exp = DateTime.tryParse(d.expires);
              final expired = exp != null && exp.isBefore(DateTime.now());
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (expired ? Colors.grey : Colors.deepOrange)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expired
                          ? 'Status: Masa berlaku peringatan telah berakhir'
                          : 'Status: Peringatan aktif (umumnya bertahan 2–6 jam sesuai CAP BMKG)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: expired
                            ? Colors.grey.shade700
                            : Colors.deepOrange.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Berlaku: ${fmtDateTime(eff)}  s/d  ${fmtDateTime(exp)}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ],
                ),
              );
            }),
            if (d.sender.isNotEmpty) Text('Dikeluarkan oleh: ${d.sender}'),
            if (d.web.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => launchUrl(Uri.parse(d.web),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.image),
                label: const Text('Buka infografis BMKG'),
              ),
            ],
            const SizedBox(height: 10),
            const Text('Sumber: BMKG',
                style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
          ],
        );
      },
    );
  }
}
