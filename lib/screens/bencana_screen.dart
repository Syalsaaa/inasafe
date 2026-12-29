import 'package:flutter/material.dart';
import '../widgets/illustrations.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/app_data.dart';
import '../models/models.dart';
import '../services/bmkg_service.dart';
import '../services/nowcast_service.dart';
import '../utils/format.dart';
import '../theme.dart';
import 'gempa_screen.dart';
import 'guides_screen.dart';
import 'volcano_screen.dart';
import '../widgets/ui.dart';

/// Jenis bencana yang sedang dipilih di tab Bencana.
/// Bisa diubah dari layar lain (mis. beranda) sebelum pindah ke tab ini.
final disasterSelectedNotifier = ValueNotifier<DisasterType>(DisasterType.gempa);

class _Src {
  final String label;
  final String url;
  const _Src(this.label, this.url);
}

class _Info {
  final String short;
  final String tagline;
  final Color color;
  final List<String> signs;
  final List<_Src> sources;
  const _Info(this.short, this.tagline, this.color, this.signs, this.sources);
}

const _hubTypes = <DisasterType>[
  DisasterType.gempa,
  DisasterType.tsunami,
  DisasterType.erupsi,
  DisasterType.banjir,
  DisasterType.longsor,
  DisasterType.kebakaran,
];

const _info = <DisasterType, _Info>{
  DisasterType.gempa: _Info('Gempa', 'Info gempa real-time dari BMKG.',
      Color(0xFFE65100), [], []),
  DisasterType.tsunami: _Info(
    'Tsunami',
    'Gelombang laut besar, biasanya dipicu gempa kuat di laut.',
    Color(0xFF0277BD),
    [
      'Gempa kuat terasa lama di daerah pantai.',
      'Air laut surut mendadak lebih jauh dari biasanya.',
      'Terdengar suara gemuruh dari arah laut.',
    ],
    [
      _Src('InaTEWS BMKG', 'https://inatews.bmkg.go.id/'),
      _Src('BMKG', 'https://www.bmkg.go.id/'),
    ],
  ),
  DisasterType.erupsi: _Info(
    'Gunung Api',
    'Status aktivitas gunung api diumumkan oleh PVMBG.',
    Color(0xFFD84315),
    [
      'Peningkatan gempa vulkanik dan getaran di sekitar gunung.',
      'Keluar asap atau gas dari kawah makin pekat.',
      'Hewan turun gunung secara tidak biasa.',
    ],
    [
      _Src('MAGMA Indonesia', 'https://magma.esdm.go.id/'),
    ],
  ),
  DisasterType.banjir: _Info(
    'Banjir',
    'Genangan akibat hujan lebat, sungai meluap, atau drainase buruk.',
    Color(0xFF1565C0),
    [
      'Hujan deras berjam-jam di daerahmu atau hulu sungai.',
      'Permukaan sungai naik cepat dan air menjadi keruh.',
      'Selokan meluap dan air mulai menggenangi jalan.',
    ],
    [
      _Src('Peringatan dini cuaca BMKG', 'https://www.bmkg.go.id/'),
      _Src('InaRISK BNPB', 'https://inarisk.bnpb.go.id/'),
    ],
  ),
  DisasterType.longsor: _Info(
    'Longsor',
    'Pergerakan tanah di lereng, sering dipicu hujan lebat.',
    Color(0xFF6D4C41),
    [
      'Retakan baru di tanah atau dinding rumah di dekat lereng.',
      'Pohon atau tiang miring, mata air tiba-tiba keruh.',
      'Hujan deras berhari-hari di daerah lereng.',
    ],
    [
      _Src('InaRISK BNPB', 'https://inarisk.bnpb.go.id/'),
      _Src('PVMBG / Badan Geologi', 'https://vsi.esdm.go.id/'),
    ],
  ),
  DisasterType.kebakaran: _Info(
    'Kebakaran',
    'Kebakaran permukiman maupun hutan dan lahan.',
    Color(0xFFC62828),
    [
      'Bau gosong atau asap dari instalasi listrik atau dapur.',
      'Percikan api pada stopkontak atau kabel.',
      'Titik panas dan asap tebal di sekitar hutan atau lahan.',
    ],
    [
      _Src('SiPongi (karhutla)', 'https://sipongi.menlhk.go.id/'),
      _Src('BNPB', 'https://bnpb.go.id/'),
    ],
  ),
};

class BencanaScreen extends StatelessWidget {
  const BencanaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DisasterType>(
      valueListenable: disasterSelectedNotifier,
      builder: (context, selected, _) {
        return Scaffold(
          appBar: GradientAppBar(
            title: const Text('Info Bencana'),
            actions: [
              if (selected == DisasterType.gempa)
                ListenableBuilder(
                  listenable: quakeRepo,
                  builder: (_, __) => IconButton(
                    tooltip: 'Muat ulang',
                    icon: const Icon(Icons.refresh),
                    onPressed: quakeRepo.loading ? null : quakeRepo.refresh,
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              SizedBox(
                height: scaled(context, 56),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _hubTypes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final t = _hubTypes[i];
                    return ChoiceChip(
                      avatar: Icon(t.icon, size: 18),
                      label: Text(_info[t]!.short),
                      selected: t == selected,
                      showCheckmark: false,
                      onSelected: (_) => disasterSelectedNotifier.value = t,
                    );
                  },
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: selected == DisasterType.gempa
                      ? const GempaView(key: ValueKey('gempa'))
                      : _DisasterInfoView(
                          key: ValueKey(selected), type: selected),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DisasterInfoView extends StatelessWidget {
  final DisasterType type;
  const _DisasterInfoView({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final info = _info[type]!;
    final guide = AppData.guides.where((g) => g.type == type).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        IllustrationBanner(
          kind: illustrationForDisaster(type.name),
          title: type.label,
          subtitle: 'Kenali, siapkan, dan ketahui langkah amannya.',
          height: 112,
        ),
        const SizedBox(height: 12),
        // Kartu utama
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [info.color, info.color.withValues(alpha: 0.75)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(type.icon, color: Colors.white, size: 32),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(info.tagline,
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),

        // Status langsung (jika ada datanya)
        if (type == DisasterType.tsunami) const _TsunamiStatus(),
        if (hazardKeywords.containsKey(type)) _HazardStatus(type: type),
        if (type == DisasterType.erupsi)
          Card(
            child: ListTile(
              leading: const Icon(Icons.stacked_bar_chart),
              title: const Text('Arti level Normal sampai Awas'),
              subtitle: const Text('Level aktivitas dan bahaya erupsi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const VolcanoScreen())),
            ),
          ),

        // Tanda-tanda
        const SizedBox(height: 6),
        _heading(context, 'Kenali tanda-tandanya'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (final s in info.signs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.visibility, size: 18, color: info.color),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Panduan
        if (guide.isNotEmpty) ...[
          const SizedBox(height: 10),
          _heading(context, 'Yang harus dilakukan'),
          _phase(context, 'Sebelum', Icons.schedule, Colors.blue,
              guide.first.before),
          _phase(context, 'Saat kejadian', Icons.warning_amber,
              Colors.red, guide.first.during),
          _phase(context, 'Setelah', Icons.check_circle, Colors.green,
              guide.first.after),
          TextButton.icon(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const GuidesScreen())),
            icon: const Icon(Icons.menu_book),
            label: const Text('Lihat semua panduan'),
          ),
        ],

        // Sumber resmi
        const SizedBox(height: 6),
        _heading(context, 'Pantau sumber resmi'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in info.sources)
              ActionChip(
                avatar: const Icon(Icons.open_in_new, size: 16),
                label: Text(s.label),
                onPressed: () => launchUrl(Uri.parse(s.url),
                    mode: LaunchMode.externalApplication),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Informasi ringkas untuk edukasi. Selalu ikuti arahan resmi BMKG, '
          'PVMBG, BNPB, dan BPBD setempat.',
          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _heading(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
      );

  Widget _phase(BuildContext context, String title, IconData icon,
      Color color, List<String> items) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: color)),
            ]),
            const SizedBox(height: 6),
            for (final s in items)
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 3),
                child: Text('• $s'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TsunamiStatus extends StatelessWidget {
  const _TsunamiStatus();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: quakeRepo,
      builder: (context, _) {
        final g = quakeRepo.latest;

        // Belum ada data sama sekali (belum pernah berhasil dimuat).
        if (g == null) {
          return _StatusCard(
            color: Colors.grey,
            icon: quakeRepo.loading ? Icons.hourglass_top : Icons.cloud_off,
            title: quakeRepo.loading
                ? 'Memeriksa data gempa BMKG...'
                : 'Status tsunami belum bisa dicek',
            lines: [
              if (!quakeRepo.loading)
                'Belum ada data gempa. Periksa koneksi internet.',
            ],
            action: quakeRepo.loading
                ? null
                : TextButton(
                    onPressed: quakeRepo.refresh,
                    child: const Text('Coba lagi')),
          );
        }

        // Data baru ATAU data lama yang tersimpan: tetap tampil (hijau/merah).
        final danger = g.tsunami;
        final stale = quakeRepo.offline;
        final t = quakeRepo.lastUpdated;
        return _StatusCard(
          color: danger ? Colors.red : Colors.green,
          icon: danger ? Icons.waves : Icons.verified_user,
          title: danger
              ? 'Gempa terbaru berpotensi tsunami'
              : 'Gempa terbaru tidak berpotensi tsunami',
          lines: [
            'M ${g.magnitude} • ${g.wilayah}',
            '${g.tanggal} • ${g.jam}',
            if (stale)
              'Data lama yang tersimpan'
                  '${t != null ? ' (diperbarui ${hhmm(t)})' : ''}. '
                  'Belum bisa memperbarui dari BMKG.'
            else
              'Sumber: BMKG',
          ],
        );
      },
    );
  }
}

/// Status peringatan dini BMKG (nowcast) untuk Banjir, Longsor, atau Kebakaran.
///
/// Aturan: bila data gagal dimuat, tampil "belum bisa dicek" (abu-abu) dan TIDAK
/// PERNAH menulis "tidak ada peringatan". Data lama boleh tampil dengan jam
/// terakhir diperbarui.
class _HazardStatus extends StatelessWidget {
  final DisasterType type;
  const _HazardStatus({required this.type});

  @override
  Widget build(BuildContext context) {
    final short = _info[type]!.short;
    return ListenableBuilder(
      listenable: alertRepo,
      builder: (context, _) {
        final failed = alertRepo.error != null;

        // Belum ada data sama sekali (baru atau tersimpan).
        if (!alertRepo.loaded) {
          return _StatusCard(
            color: Colors.grey,
            icon: failed ? Icons.cloud_off : Icons.hourglass_top,
            title: failed
                ? 'Peringatan $short belum bisa dicek'
                : 'Memeriksa peringatan dini cuaca BMKG...',
            lines: [
              if (failed) alertRepo.error!,
              if (failed) 'Cek langsung di situs BMKG atau tab Cuaca.',
            ],
            action: failed
                ? TextButton(
                    onPressed: alertRepo.refresh,
                    child: const Text('Coba lagi'))
                : null,
          );
        }

        final matches = alertRepo.matching(type);
        final stale = !alertRepo.fresh;
        final t = alertRepo.lastUpdated;
        final stamp = t != null
            ? 'terakhir diperbarui ${hhmm(t)}'
            : 'waktu pembaruan tidak diketahui';

        if (matches.isNotEmpty) {
          return _StatusCard(
            color: Colors.orange,
            icon: Icons.warning_amber,
            title: 'Peringatan dini BMKG terkait $short (${matches.length})',
            lines: [
              if (stale) 'Data lama, $stamp. Belum bisa memperbarui dari BMKG.',
            ],
            children: [
              for (final a in matches.take(5)) _HazardAlertTile(alert: a),
              if (matches.length > 5)
                Text('+${matches.length - 5} peringatan lain di tab Cuaca.',
                    style: const TextStyle(fontSize: 12.5)),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Sumber: BMKG',
                    style: TextStyle(fontSize: 12.5)),
              ),
            ],
          );
        }

        if (stale) {
          // Tidak ada kecocokan di data lama: jangan simpulkan "aman".
          return _StatusCard(
            color: Colors.grey,
            icon: Icons.sync_problem,
            title: 'Peringatan $short belum bisa dicek',
            lines: [
              alertRepo.loading
                  ? 'Memperbarui dari BMKG...'
                  : 'Belum bisa memperbarui peringatan dini BMKG ($stamp).',
              'Ini bukan berarti tidak ada peringatan. Cek langsung di BMKG.',
            ],
            action: alertRepo.loading
                ? null
                : TextButton(
                    onPressed: alertRepo.refresh,
                    child: const Text('Coba lagi')),
          );
        }

        return _StatusCard(
          color: Colors.green,
          icon: Icons.check_circle,
          title: 'Tidak ada peringatan dini BMKG terkait $short saat ini',
          lines: [
            'Berdasarkan peringatan dini cuaca (nowcast) BMKG, $stamp. '
                'Ini tidak menjamin bebas bahaya; tetap waspada dan pantau BMKG/BPBD.',
            'Sumber: BMKG',
          ],
        );
      },
    );
  }
}

class _HazardAlertTile extends StatelessWidget {
  final WeatherAlert alert;
  const _HazardAlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FutureBuilder<CapDetail>(
        future: alertRepo.detail(alert.link),
        builder: (context, snap) {
          final d = snap.data;
          final lines = <String>[];
          if (d != null) {
            if (d.area.isNotEmpty) lines.add('Wilayah: ${d.area}');
            final from = fmtDateTime(DateTime.tryParse(d.effective));
            final to = fmtDateTime(DateTime.tryParse(d.expires));
            lines.add('Berlaku: $from sampai $to');
          } else if (snap.hasError) {
            lines.add('Wilayah dan waktu berlaku belum bisa dimuat.');
          } else {
            lines.add('Memuat wilayah dan waktu berlaku...');
          }
          if (alert.published.isNotEmpty) {
            lines.add('Diterbitkan: ${alert.published}');
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d != null && d.headline.isNotEmpty ? d.headline : alert.title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              for (final l in lines)
                Text(l, style: const TextStyle(fontSize: 12.5)),
            ],
          );
        },
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;
  final Widget? action;
  final List<Widget> children;
  const _StatusCard({
    required this.color,
    required this.icon,
    required this.title,
    this.lines = const [],
    this.action,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) {
    // Abu-abu "belum bisa dicek" dipakai sebagai warna teks: gelapkan agar terbaca.
    final textColor = color == Colors.grey ? Colors.grey.shade700 : color;
    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, color: textColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: textColor)),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(l, style: const TextStyle(fontSize: 12.5)),
                  ),
                ...children,
                if (action != null) action!,
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
