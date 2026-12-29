import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/gempa.dart';
import '../services/location_service.dart';
import '../utils/format.dart';

class MagnitudeBadge extends StatelessWidget {
  final double magnitude;
  final double size;
  const MagnitudeBadge(this.magnitude, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Magnitudo ${magnitude.toStringAsFixed(1)}',
      excludeSemantics: true,
      child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: magnitudeColor(magnitude),
        shape: BoxShape.circle,
      ),
      child: Text(
        magnitude.toStringAsFixed(1),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.36,
        ),
      ),
    ));
  }
}

class QuakeTile extends StatelessWidget {
  final Gempa gempa;
  final VoidCallback onTap;
  const QuakeTile({super.key, required this.gempa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: MagnitudeBadge(gempa.magnitude),
        title: Text(gempa.wilayah,
            maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
            '${gempa.tanggal} • ${gempa.jam}\nKedalaman ${gempa.kedalaman}'),
        isThreeLine: true,
        trailing: gempa.tsunami
            ? const Icon(Icons.waves, color: Colors.red)
            : const Icon(Icons.chevron_right),
      ),
    );
  }
}

void showQuakeDetail(BuildContext context, Gempa g) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QuakeDetailContent(gempa: g),
      ),
    ),
  );
}

class QuakeDetailContent extends StatefulWidget {
  final Gempa gempa;
  const QuakeDetailContent({super.key, required this.gempa});

  @override
  State<QuakeDetailContent> createState() => _QuakeDetailContentState();
}

class _QuakeDetailContentState extends State<QuakeDetailContent> {
  String? _distText;
  bool _locating = false;

  Future<void> _calcDistance() async {
    final g = widget.gempa;
    if (g.lat == null || g.lng == null) return;
    setState(() => _locating = true);
    final p = await LocationService.getCurrentPosition();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (p == null) {
        _distText = 'Lokasi tidak tersedia. Nyalakan Lokasi HP dan beri izin.';
      } else {
        final km = Geolocator.distanceBetween(
                p.latitude, p.longitude, g.lat!, g.lng!) /
            1000;
        _distText = 'Sekitar ${km.toStringAsFixed(0)} km dari lokasimu';
      }
    });
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            SizedBox(
                width: 92,
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = widget.gempa;
    final cs = Theme.of(context).colorScheme;
    final tsunamiColor = g.tsunami ? Colors.red : Colors.green.shade700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MagnitudeBadge(g.magnitude, size: 68),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Magnitudo ${g.magnitude.toStringAsFixed(1)}',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(g.wilayah),
                  if (g.dateTime != null)
                    Text(timeAgo(g.dateTime),
                        style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tsunamiColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tsunamiColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(g.tsunami ? Icons.warning_amber : Icons.check_circle,
                  color: tsunamiColor),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(g.potensi,
                      style: TextStyle(
                          color: tsunamiColor, fontWeight: FontWeight.w600))),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _row(Icons.calendar_today, 'Waktu', '${g.tanggal}, ${g.jam}'),
        _row(Icons.vertical_align_bottom, 'Kedalaman', g.kedalaman),
        if (g.lat != null && g.lng != null)
          _row(Icons.place, 'Koordinat',
              '${g.lat!.toStringAsFixed(2)}, ${g.lng!.toStringAsFixed(2)}'),
        if (g.dirasakan.isNotEmpty && g.dirasakan != '-')
          _row(Icons.people, 'Dirasakan', g.dirasakan),
        const SizedBox(height: 8),
        if (g.lat != null && g.lng != null)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _locating ? null : _calcDistance,
                icon: _locating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.social_distance),
                label: const Text('Jarak dari lokasiku'),
              ),
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${g.lat},${g.lng}'),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.map),
                label: const Text('Buka di Maps'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final t = 'Info gempa BMKG: M ${g.magnitude.toStringAsFixed(1)}, '
                      '${g.wilayah}. ${g.tanggal} ${g.jam}. '
                      'Kedalaman ${g.kedalaman}. ${g.potensi}. '
                      '(via InaSafe, sumber BMKG)';
                  launchUrl(
                    Uri.parse('https://wa.me/?text=${Uri.encodeComponent(t)}'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                icon: const Icon(Icons.share),
                label: const Text('Bagikan'),
              ),
            ],
          ),
        if (_distText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_distText!,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        if (g.shakemapUrl != null) ...[
          const SizedBox(height: 14),
          const Text('Peta guncangan (shakemap)',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              g.shakemapUrl!,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              loadingBuilder: (c, child, p) => p == null
                  ? child
                  : const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator())),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text('Sumber data: BMKG',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ],
    );
  }
}
