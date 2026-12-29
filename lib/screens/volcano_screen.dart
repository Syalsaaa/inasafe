import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'guides_screen.dart';
import '../widgets/ui.dart';

class _Level {
  final String name;
  final String meaning;
  final String action;
  final Color color;
  const _Level(this.name, this.meaning, this.action, this.color);
}

const _levels = <_Level>[
  _Level(
      'Level I - Normal',
      'Aktivitas gunung api berada pada tingkat dasar, tidak ada perubahan berarti.',
      'Masyarakat beraktivitas seperti biasa. Tetap ikuti informasi dari pos pengamatan.',
      Color(0xFF2E7D32)),
  _Level(
      'Level II - Waspada',
      'Ada peningkatan aktivitas vulkanik.',
      'Tingkatkan kewaspadaan. Patuhi batas radius aman dan rekomendasi dari PVMBG/BPBD.',
      Color(0xFFF9A825)),
  _Level(
      'Level III - Siaga',
      'Peningkatan aktivitas semakin nyata dan berpotensi menimbulkan erupsi.',
      'Siapkan tas siaga dan jalur evakuasi. Jangan mendekati zona bahaya, ikuti arahan petugas.',
      Color(0xFFEF6C00)),
  _Level(
      'Level IV - Awas',
      'Tingkat tertinggi: erupsi atau bahaya sangat mungkin terjadi.',
      'Evakuasi sesuai perintah petugas. Jangan kembali ke zona bahaya sebelum dinyatakan aman.',
      Color(0xFFC62828)),
];

class VolcanoScreen extends StatelessWidget {
  const VolcanoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final titleStyle = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(fontWeight: FontWeight.bold);
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Gunung Api')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: cs.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.terrain),
                    SizedBox(width: 8),
                    Text('Status gunung api',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 6),
                  const Text(
                    'Status dan laporan aktivitas gunung api diumumkan resmi oleh '
                    'PVMBG (Badan Geologi, ESDM) lewat MAGMA Indonesia. InaSafe '
                    'belum menampilkan data status secara langsung, jadi cek '
                    'status terkini di sumber resminya.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => launchUrl(
                        Uri.parse('https://magma.esdm.go.id/'),
                        mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Buka MAGMA Indonesia'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Arti level aktivitas', style: titleStyle),
          const SizedBox(height: 8),
          for (final l in _levels)
            Card(
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 8, color: l.color),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.name,
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: l.color)),
                            const SizedBox(height: 4),
                            Text(l.meaning),
                            const SizedBox(height: 4),
                            Text('Tindakan: ${l.action}',
                                style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text('Bahaya yang perlu diwaspadai', style: titleStyle),
          const SizedBox(height: 8),
          const Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.cloud),
                  title: Text('Abu vulkanik'),
                  subtitle: Text(
                      'Mengganggu pernapasan dan penglihatan, merusak atap dan tanaman. Pakai masker dan kacamata.'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.local_fire_department),
                  title: Text('Awan panas dan lontaran material'),
                  subtitle: Text(
                      'Sangat berbahaya di dekat kawah dan lereng. Patuhi radius aman.'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.water),
                  title: Text('Lahar'),
                  subtitle: Text(
                      'Aliran material di sungai yang berhulu di gunung, terutama saat hujan. Jauhi alur sungai.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const GuidesScreen())),
            icon: const Icon(Icons.menu_book),
            label: const Text('Panduan keselamatan erupsi'),
          ),
          const SizedBox(height: 10),
          Text(
            'Rujukan: PVMBG / Badan Geologi, Kementerian ESDM. Penjelasan level di '
            'atas bersifat ringkas; ikuti rekomendasi resmi untuk gunung tertentu.',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
