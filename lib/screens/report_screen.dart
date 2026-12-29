import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/geocoding_service.dart';
import '../services/location_controller.dart';
import '../services/photo_service.dart';
import '../services/profile_store.dart';
import '../services/remote_reports.dart';
import '../services/report_store.dart';
import '../utils/format.dart';
import '../theme.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/report_widgets.dart';
import '../widgets/ui.dart';
import 'auth_screen.dart';
import 'location_picker_screen.dart';

/// Lapor Kejadian: Buat Laporan | Laporan Saya | Terverifikasi (publik).
class ReportScreen extends StatelessWidget {
  final int initialTab;
  const ReportScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final remote = Backend.configured;
    final tabs = <Tab>[
      const Tab(icon: Icon(Icons.edit_note), text: 'Buat Laporan'),
      Tab(icon: const Icon(Icons.history), text: remote ? 'Laporan Saya' : 'Riwayat'),
      if (remote) const Tab(icon: Icon(Icons.verified), text: 'Terverifikasi'),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: initialTab.clamp(0, tabs.length - 1),
      child: Scaffold(
        appBar: GradientAppBar(
          title: const Text('Lapor Kejadian'),
          bottom: TabBar(
            tabs: tabs,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
          ),
        ),
        body: TabBarView(children: [
          const ReportForm(),
          MyReportsList(remote: remote),
          if (remote)
            ReportList(
              loader: RemoteReports.verified,
              refresh: RemoteReports.version,
              remote: true,
              emptyText: 'Belum ada laporan warga yang terverifikasi.',
            ),
        ]),
      ),
    );
  }
}

/// Daftar "Laporan Saya" (server bila terhubung, lokal bila tidak).
class MyReportsList extends StatelessWidget {
  final bool remote;
  const MyReportsList({super.key, required this.remote});

  @override
  Widget build(BuildContext context) {
    if (remote) {
      return ReportList(
        loader: RemoteReports.mine,
        onDelete: (r) => RemoteReports.delete(r.id, photoPaths: r.photoPaths),
        canDelete: (r) => r.status == ReportStatus.menunggu,
        refresh: RemoteReports.version,
        requireLogin: true,
        remote: true,
        mine: true,
        emptyText: 'Belum ada laporan.',
      );
    }
    return ReportList(
      loader: ReportStore.load,
      onDelete: (r) => ReportStore.delete(r.id),
      canDelete: (r) => true,
      refresh: ReportStore.version,
      remote: false,
      mine: true,
      emptyText: 'Belum ada laporan (mode lokal).',
    );
  }
}

class ReportForm extends StatefulWidget {
  const ReportForm({super.key});

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _formKey = GlobalKey<FormState>();
  final _locCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _extraCtrl = TextEditingController();
  DisasterType _type = DisasterType.banjir;
  double? _lat, _lng;

  /// 'gps' = disarankan dari lokasi saat ini, 'map' = dipilih di peta.
  String _source = '';
  bool _locEdited = false; // pengguna mengetik sendiri nama lokasi
  bool _coordError = false;
  late DateTime _incidentAt;
  bool _submitting = false;
  final List<Uint8List> _photos = [];
  bool _pickingPhoto = false;
  bool _suggestQueued = false;

  @override
  void initState() {
    super.initState();
    _incidentAt = DateTime.now();
    locationController.addListener(_suggest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _suggest();
    });
  }

  @override
  void dispose() {
    locationController.removeListener(_suggest);
    _locCtrl.dispose();
    _descCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  /// Sarankan lokasi saat ini selama pengguna belum memilih titik sendiri.
  void _suggest() {
    if (!mounted) return;
    if (_source == 'map') return;
    final c = locationController;
    final ll = c.latLng;
    if (ll == null) return;

    // Location updates can arrive while Theme/InheritedWidgets are notifying
    // their dependents. Defer the state change until the current frame ends so
    // the form is not rebuilt while the element tree is being reparented.
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle) {
      if (_suggestQueued) return;
      _suggestQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _suggestQueued = false;
        if (mounted) _suggest();
      });
      return;
    }
    setState(() {
      _lat = ll.latitude;
      _lng = ll.longitude;
      _source = 'gps';
      _coordError = false;
      if (!_locEdited) _locCtrl.text = c.label;
    });
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _useMyLocation() async {
    _source = '';
    await requestLocationWithRationale(context);
    if (!mounted) return;
    if (locationController.latLng == null) {
      _snack('Lokasi belum tersedia. Nyalakan Lokasi HP atau pilih titik di peta.');
      return;
    }
    _locEdited = false;
    _suggest();
  }

  Future<void> _pickOnMap() async {
    final start = (_lat != null && _lng != null) ? LatLng(_lat!, _lng!) : null;
    final p = await Navigator.push<LatLng>(
        context, MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: start)));
    if (p == null || !mounted) return;
    setState(() {
      _lat = p.latitude;
      _lng = p.longitude;
      _source = 'map';
      _coordError = false;
      if (!_locEdited) {
        _locCtrl.text = '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
      }
    });
    final place = await GeocodingService.reverse(p.latitude, p.longitude);
    if (!mounted || place == null || _locEdited || _source != 'map') return;
    setState(() => _locCtrl.text = place.full);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _incidentAt,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    _setIncident(DateTime(d.year, d.month, d.day, _incidentAt.hour, _incidentAt.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_incidentAt));
    if (t == null || !mounted) return;
    _setIncident(DateTime(
        _incidentAt.year, _incidentAt.month, _incidentAt.day, t.hour, t.minute));
  }

  void _setIncident(DateTime v) {
    final now = DateTime.now();
    if (v.isAfter(now)) {
      _snack('Waktu kejadian tidak boleh di masa depan.');
      v = now;
    }
    setState(() => _incidentAt = v);
  }

  Future<void> _addPhotos() async {
    setState(() => _pickingPhoto = true);
    try {
      final more =
          await PhotoService.pick(remaining: PhotoService.maxPhotos - _photos.length);
      if (!mounted) return;
      setState(() => _photos.addAll(more));
    } catch (_) {
      if (mounted) _snack('Foto tidak dapat dibuka. Coba foto lain.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    if (_lat == null || _lng == null) {
      setState(() => _coordError = true);
      _snack('Tentukan titik lokasi kejadian (lokasi saat ini atau pilih di peta).');
      return;
    }
    if (!valid) return;
    final profile = await ProfileStore.loadProfile();
    if (!mounted) return;
    final localId = DateTime.now().millisecondsSinceEpoch.toString();
    final extra = _extraCtrl.text.trim();
    final report = IncidentReport(
      reporterName: profile.name.isEmpty ? null : profile.name,
      id: localId,
      type: _type,
      locationText: _locCtrl.text.trim(),
      lat: _lat,
      lng: _lng,
      description: _descCtrl.text.trim(),
      time: DateTime.now(),
      incidentAt: _incidentAt,
      extraInfo: extra.isEmpty ? null : extra,
    );

    setState(() => _submitting = true);
    try {
      if (Backend.configured) {
        var user = authNotifier.value;
        if (user == null) {
          final ok = await Navigator.push<bool>(
              context, MaterialPageRoute(builder: (_) => const AuthScreen()));
          if (!mounted) return;
          user = authNotifier.value;
          if (ok != true || user == null) {
            setState(() => _submitting = false);
            return;
          }
        }
        await RemoteReports.submit(report, photos: List.of(_photos));
      } else {
        final paths = await PhotoService.saveLocal(localId, _photos);
        await ReportStore.add(IncidentReport(
          id: report.id,
          type: report.type,
          locationText: report.locationText,
          lat: report.lat,
          lng: report.lng,
          description: report.description,
          time: report.time,
          incidentAt: report.incidentAt,
          extraInfo: report.extraInfo,
          reporterName: report.reporterName,
          photoPaths: paths,
        ));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _snack(e.toString().contains('Batas 5 laporan')
          ? 'Batas 5 laporan per jam tercapai. Coba lagi nanti.'
          : e.toString().contains('masa depan')
              ? 'Waktu kejadian tidak boleh di masa depan.'
              : 'Gagal mengirim laporan. Periksa koneksi internet.');
      return;
    }

    if (!mounted) return;
    _descCtrl.clear();
    _extraCtrl.clear();
    setState(() {
      _photos.clear();
      _submitting = false;
      _incidentAt = DateTime.now();
      _locEdited = false;
      _source = '';
    });
    _suggest();
    _snack(Backend.configured
        ? 'Laporan terkirim. Status: Menunggu Verifikasi. Pantau di tab Laporan Saya.'
        : 'Laporan disimpan di HP (mode lokal, belum dikirim ke server).');
    DefaultTabController.maybeOf(context)?.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: _formKey,
      child: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const IllustrationBanner(
              kind: IllustrationKind.report,
              title: 'Laporkan kejadian di sekitarmu',
              subtitle: 'Laporan diperiksa admin InaSafe sebelum tampil di peta.',
              height: 118,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<DisasterType>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Jenis kejadian'),
              items: [
                for (final t in DisasterType.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locCtrl,
              onChanged: (_) => _locEdited = true,
              decoration: const InputDecoration(
                labelText: 'Lokasi kejadian',
                helperText: 'Boleh diubah: kejadian bisa di tempat yang berbeda dari posisimu.',
                helperMaxLines: 2,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Lokasi wajib diisi' : null,
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              OutlinedButton.icon(
                onPressed: _useMyLocation,
                icon: const Icon(Icons.my_location),
                label: const Text('Lokasi saya'),
              ),
              OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: const Icon(Icons.map),
                label: const Text('Pilih di peta'),
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _coordError
                    ? cs.errorContainer
                    : cs.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(children: [
                Icon(_lat == null ? Icons.location_off : Icons.pin_drop, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _lat == null
                        ? 'Titik koordinat belum ditentukan'
                        : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)} • '
                            '${_source == 'map' ? 'dipilih di peta' : 'dari lokasimu saat ini'}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event),
                  label: Text(
                      '${_incidentAt.day.toString().padLeft(2, '0')}/${_incidentAt.month.toString().padLeft(2, '0')}/${_incidentAt.year}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(hhmm(_incidentAt)),
                ),
              ),
            ]),
            const Padding(
              padding: EdgeInsets.only(top: 4, left: 4),
              child: Text('Waktu kejadian (bukan waktu kirim)',
                  style: TextStyle(fontSize: 11.5)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descCtrl,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                  labelText: 'Deskripsi kejadian', alignLabelWithHint: true),
              validator: (v) => (v == null || v.trim().length < 10)
                  ? 'Deskripsi minimal 10 karakter'
                  : null,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _extraCtrl,
              maxLines: 2,
              maxLength: 1000,
              decoration: const InputDecoration(
                  labelText: 'Informasi tambahan (opsional)',
                  helperText: 'Mis. jumlah korban, akses jalan, kebutuhan bantuan',
                  alignLabelWithHint: true),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text('Foto (maks ${PhotoService.maxPhotos})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              OutlinedButton.icon(
                onPressed: (_pickingPhoto || _photos.length >= PhotoService.maxPhotos)
                    ? null
                    : _addPhotos,
                icon: _pickingPhoto
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_photo_alternate),
                label: const Text('Tambah foto'),
              ),
            ]),
            if (_photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var i = 0; i < _photos.length; i++)
                    Stack(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(_photos[i],
                            width: 96, height: 96, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton.filled(
                          tooltip: 'Hapus foto ${i + 1}',
                          visualDensity: VisualDensity.compact,
                          iconSize: 16,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _photos.removeAt(i)),
                        ),
                      ),
                    ]),
                ]),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                Backend.configured
                    ? 'Alur: laporan dikirim ke server InaSafe → status "Menunggu '
                        'Verifikasi" → ditinjau admin InaSafe → Terverifikasi atau '
                        'Ditolak (disertai alasan). Hanya yang terverifikasi tampil di '
                        'peta publik, tanpa namamu. InaSafe TIDAK meneruskan laporan '
                        'ke BPBD, rumah sakit, atau instansi lain. Untuk bantuan '
                        'langsung hubungi 112. Koordinat hanya dikirim saat kamu '
                        'menekan Kirim.'
                    : 'Mode lokal: laporan hanya tersimpan di HP ini, tidak dikirim '
                        'ke server maupun instansi mana pun. Untuk bantuan langsung '
                        'hubungi 112.',
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              label: const Text('Kirim Laporan'),
            ),
          ],
        ),
      ),
    );
  }
}
