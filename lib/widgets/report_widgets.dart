import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../screens/auth_screen.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/remote_reports.dart';
import '../utils/format.dart';
import 'illustrations.dart';
import 'map_widgets.dart';
import 'report_photos.dart';

class ReportStatusChip extends StatelessWidget {
  final ReportStatus status;
  const ReportStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Chip(
        label: Text(status.label,
            style: const TextStyle(fontSize: 11, color: Colors.white)),
        backgroundColor: status.color,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );
}

/// Menampilkan detail satu laporan (bottom sheet). [remote]: laporan ada di
/// server (foto lewat URL bertanda tangan, riwayat dimuat dari report_history).
/// [mine]: pemilik laporan (menampilkan nama pelapor sebagai "Kamu").
void showReportDetail(BuildContext context, IncidentReport r,
    {required bool remote, bool mine = false, bool showReporter = false}) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ReportDetailBody(
          report: r,
          remote: remote,
          mine: mine,
          showReporter: showReporter,
          controller: scroll),
    ),
  );
}

class ReportDetailBody extends StatelessWidget {
  final IncidentReport report;
  final bool remote;
  final bool mine;
  final ScrollController? controller;
  final bool showReporter;
  const ReportDetailBody({
    super.key,
    required this.report,
    required this.remote,
    this.mine = false,
    this.controller,
    this.showReporter = false,
  });

  @override
  Widget build(BuildContext context) {
    final r = report;
    final cs = Theme.of(context).colorScheme;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Row(children: [
          CircleAvatar(child: Icon(r.type.icon)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(r.type.label,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
          ReportStatusChip(r.status),
        ]),
        const SizedBox(height: 12),
        _row(context, Icons.tag, 'ID laporan', r.shortId),
        _row(context, Icons.send, 'Dikirim', fmtDateTime(r.time)),
        _row(context, Icons.event, 'Waktu kejadian', fmtDateTime(r.occurredAt)),
        _row(context, Icons.place, 'Lokasi', r.locationText),
        if (r.lat != null && r.lng != null)
          _row(context, Icons.pin_drop, 'Koordinat',
              '${r.lat!.toStringAsFixed(5)}, ${r.lng!.toStringAsFixed(5)}'),
        if (showReporter || mine)
          _row(context, Icons.person, 'Pelapor',
              mine ? 'Kamu' : (r.reporterName ?? 'Anonim')),
        if (r.status != ReportStatus.menunggu) ...[
          _row(
              context,
              Icons.verified_user,
              r.status == ReportStatus.ditolak ? 'Ditolak oleh' : 'Diverifikasi oleh',
              r.reviewerName ?? 'Admin InaSafe'),
          if (r.reviewedAt != null)
            _row(context, Icons.schedule, 'Waktu peninjauan', fmtDateTime(r.reviewedAt)),
        ],
        if (r.status == ReportStatus.ditolak &&
            (r.rejectionReason ?? '').isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.errorContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Alasan penolakan',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(r.rejectionReason!),
            ]),
          ),
        const SizedBox(height: 12),
        const Text('Deskripsi', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(r.description),
        if ((r.extraInfo ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('Informasi tambahan',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(r.extraInfo!),
        ],
        ReportPhotos(paths: r.photoPaths, remote: remote),
        if (r.lat != null && r.lng != null) ...[
          const SizedBox(height: 12),
          ReportMiniMap(point: LatLng(r.lat!, r.lng!)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(
                  'https://www.google.com/maps/search/?api=1&query=${r.lat},${r.lng}'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.map),
            label: const Text('Buka lokasi di aplikasi peta'),
          ),
        ],
        if (remote) ReportHistoryView(reportId: r.id),
        const SizedBox(height: 12),
        Text(
          switch (r.status) {
            ReportStatus.terverifikasi =>
              'Diverifikasi oleh admin InaSafe (peninjauan internal). Ini bukan '
                  'pernyataan resmi BPBD atau instansi pemerintah.',
            ReportStatus.ditolak => 'Laporan ini ditolak dan tidak ditampilkan di peta.',
            ReportStatus.menunggu => remote
                ? 'Menunggu peninjauan admin InaSafe. Laporan belum tampil di peta '
                    'dan belum menjadi informasi terverifikasi.'
                : 'Mode lokal: laporan hanya tersimpan di HP ini dan tidak dikirim '
                    'ke server atau instansi mana pun.',
          },
          style: TextStyle(
              fontSize: 12, fontStyle: FontStyle.italic, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, IconData icon, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          SizedBox(
              width: 112,
              child: Text(k,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant))),
          Expanded(
              child: Text(v,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
        ]),
      );
}

/// Peta kecil non-interaktif dengan pin lokasi laporan.
class ReportMiniMap extends StatelessWidget {
  final LatLng point;
  final double height;
  const ReportMiniMap({super.key, required this.point, this.height = 170});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          options: inaMapOptions(center: point, zoom: 15, interactive: false),
          children: [
            inaTileLayer(),
            MarkerLayer(markers: [pinMarker(point)]),
            inaAttribution(),
          ],
        ),
      ),
    );
  }
}

/// Riwayat status laporan (dari tabel report_history, ditulis trigger server).
class ReportHistoryView extends StatelessWidget {
  final String reportId;
  const ReportHistoryView({super.key, required this.reportId});

  @override
  Widget build(BuildContext context) {
    if (!Backend.configured) return const SizedBox.shrink();
    return FutureBuilder<List<ReportEvent>>(
      future: RemoteReports.history(reportId),
      builder: (context, snap) {
        Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const Padding(
              padding: EdgeInsets.all(8), child: LinearProgressIndicator());
        } else if (snap.hasError) {
          body = const Text('Riwayat belum bisa dimuat.',
              style: TextStyle(fontStyle: FontStyle.italic));
        } else if ((snap.data ?? const []).isEmpty) {
          body = const Text('Belum ada riwayat.');
        } else {
          body = Column(children: [
            for (final e in snap.data!)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                    switch (e.action) {
                      'verified' => Icons.check_circle,
                      'rejected' => Icons.cancel,
                      'reopened' => Icons.undo,
                      'deleted' => Icons.delete,
                      _ => Icons.send,
                    },
                    color: switch (e.action) {
                      'verified' => const Color(0xFF2E7D32),
                      'rejected' => const Color(0xFFC62828),
                      _ => Theme.of(context).colorScheme.primary,
                    }),
                title: Text(e.label,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${fmtDateTime(e.time)}'
                    '${e.actorRole == 'admin' && e.actorName != null ? ' • ${e.actorName}' : ''}'
                    '${(e.note ?? '').isNotEmpty ? '\n${e.note}' : ''}'),
              ),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 14),
          const Text('Riwayat',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          body,
        ]);
      },
    );
  }
}

/// Daftar laporan generik: riwayat lokal, Laporan Saya, dan laporan terverifikasi.
class ReportList extends StatefulWidget {
  final Future<List<IncidentReport>> Function() loader;
  final Future<void> Function(IncidentReport r)? onDelete;
  final bool Function(IncidentReport r)? canDelete;
  final Listenable refresh;
  final String emptyText;
  final bool requireLogin;
  final bool remote;
  final bool mine;

  const ReportList({
    super.key,
    required this.loader,
    required this.refresh,
    required this.emptyText,
    required this.remote,
    this.mine = false,
    this.onDelete,
    this.canDelete,
    this.requireLogin = false,
  });

  @override
  State<ReportList> createState() => _ReportListState();
}

class _ReportListState extends State<ReportList> {
  List<IncidentReport>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_reload);
    if (widget.requireLogin) authNotifier.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_reload);
    if (widget.requireLogin) authNotifier.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    if (widget.requireLogin && authNotifier.value == null) {
      if (mounted) setState(() => _items = []);
      return;
    }
    try {
      final l = await widget.loader();
      if (!mounted) return;
      setState(() {
        _items = l;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat data. Tarik ke bawah untuk mencoba lagi.');
    }
  }

  Future<bool> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus laporan?'),
        content: const Text('Laporan ini akan dihapus.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _delete(IncidentReport r) async {
    try {
      await widget.onDelete!(r);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menghapus laporan.')));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requireLogin) {
      return ValueListenableBuilder<AppUser?>(
        valueListenable: authNotifier,
        builder: (context, user, _) =>
            user == null ? _loginPrompt(context) : _list(context),
      );
    }
    return _list(context);
  }

  Widget _loginPrompt(BuildContext context) => EmptyState(
        kind: IllustrationKind.profile,
        title: 'Masuk untuk melihat laporanmu',
        message: 'Status laporan (menunggu, terverifikasi, ditolak) tersimpan di akunmu.',
        actions: [
          FilledButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AuthScreen())),
            child: const Text('Masuk / Daftar'),
          ),
        ],
      );

  Widget _list(BuildContext context) {
    final items = _items;
    if (items == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: (_error != null || items!.isEmpty)
          ? ListView(children: [
              const SizedBox(height: 40),
              EmptyState(
                kind: _error != null
                    ? IllustrationKind.empty
                    : IllustrationKind.report,
                title: _error != null ? 'Terjadi masalah' : widget.emptyText,
                message: _error,
              ),
            ])
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final r = items[i];
                final deletable = widget.onDelete != null &&
                    (widget.canDelete?.call(r) ?? false);
                return Dismissible(
                  key: ValueKey(r.id),
                  direction: deletable
                      ? DismissDirection.endToStart
                      : DismissDirection.none,
                  background: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (_) => _confirmDelete(),
                  onDismissed: (_) {
                    setState(() => items.removeWhere((e) => e.id == r.id));
                    _delete(r);
                  },
                  child: Card(
                    child: ListTile(
                      onTap: () => showReportDetail(context, r,
                          remote: widget.remote, mine: widget.mine),
                      leading: CircleAvatar(child: Icon(r.type.icon)),
                      title: Text('${r.type.label} • ${r.locationText}',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                          '#${r.shortId} • ${fmtDateTime(r.time)}\n${r.description}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      isThreeLine: true,
                      trailing: ReportStatusChip(r.status),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
