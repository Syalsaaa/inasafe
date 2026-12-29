import 'package:flutter/material.dart';
import '../widgets/illustrations.dart';
import '../services/emergency_service.dart';
import '../widgets/ui.dart';

class _Aid {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> steps;
  final String? warning;
  const _Aid(this.title, this.icon, this.color, this.steps, [this.warning]);
}

const _aids = <_Aid>[
  _Aid(
    'Henti napas / henti jantung (CPR)',
    Icons.favorite,
    Colors.red,
    [
      'Pastikan lokasi aman, cek apakah korban merespons (tepuk bahu, panggil).',
      'Segera hubungi 119/112 dan minta orang lain mencari AED (alat kejut jantung).',
      'Jika korban tidak bernapas normal, mulai kompresi dada di tengah dada.',
      'Tekan dengan kedalaman sekitar 5-6 cm, kecepatan 100-120 kali per menit.',
      'Lanjutkan sampai petugas datang atau korban mulai bernapas.',
    ],
    'Jika belum terlatih, cukup lakukan kompresi dada tanpa napas buatan.',
  ),
  _Aid(
    'Perdarahan / luka',
    Icons.bloodtype,
    Colors.redAccent,
    [
      'Cuci tangan atau pakai sarung tangan bila ada.',
      'Tekan langsung luka dengan kain bersih selama beberapa menit.',
      'Jika kain basah, tambahkan lapisan baru di atasnya, jangan dilepas.',
      'Tinggikan bagian yang terluka bila tidak dicurigai patah tulang.',
      'Hubungi 119 jika perdarahan hebat atau tidak berhenti.',
    ],
  ),
  _Aid(
    'Luka bakar',
    Icons.local_fire_department,
    Colors.deepOrange,
    [
      'Jauhkan korban dari sumber panas.',
      'Alirkan air bersih mengalir (bukan es) pada luka selama sekitar 20 menit.',
      'Lepaskan cincin atau perhiasan sebelum bengkak.',
      'Tutup longgar dengan kain bersih, jangan memecahkan lepuh.',
      'Jangan mengoles pasta gigi, mentega, atau minyak.',
      'Segera ke fasilitas kesehatan jika luka luas, di wajah, atau parah.',
    ],
  ),
  _Aid(
    'Tersedak (dewasa sadar)',
    Icons.air,
    Colors.blue,
    [
      'Tanya apakah korban bisa batuk atau bicara; dorong untuk terus batuk.',
      'Jika tidak bisa bicara atau batuk, beri 5 tepukan keras di punggung (antara tulang belikat).',
      'Lanjutkan dengan 5 hentakan perut (Heimlich) dari belakang.',
      'Ulangi bergantian sampai benda keluar atau korban tidak sadar.',
      'Jika korban pingsan, hubungi 119 dan mulai CPR.',
    ],
  ),
  _Aid(
    'Patah tulang',
    Icons.accessibility_new,
    Colors.purple,
    [
      'Jangan menggerakkan atau meluruskan bagian yang cedera.',
      'Imobilisasi dengan bidai (kayu atau papan) dan balut longgar.',
      'Kompres dingin yang dibungkus kain untuk mengurangi bengkak.',
      'Bawa ke fasilitas kesehatan atau hubungi 119.',
    ],
  ),
  _Aid(
    'Pingsan',
    Icons.airline_seat_flat,
    Colors.teal,
    [
      'Baringkan korban di tempat aman, tinggikan kaki sedikit.',
      'Longgarkan pakaian yang ketat dan pastikan udara segar.',
      'Periksa napas. Jika tidak bernapas normal, mulai CPR.',
      'Jika tidak sadar lebih dari 1 menit, hubungi 119.',
    ],
  ),
];

class FirstAidScreen extends StatelessWidget {
  const FirstAidScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Pertolongan Pertama')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
        onPressed: () =>
            EmergencyService.confirmAndCall(context, 'Ambulans', '119'),
        icon: const Icon(Icons.call),
        label: const Text('Panggil 119'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
        children: [
          const IllustrationBanner(
            kind: IllustrationKind.firstAid,
            title: 'Pertolongan Pertama',
            subtitle: 'Langkah awal sebelum bantuan medis tiba.',
            height: 112,
          ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Panduan umum untuk bantuan awal. Bukan pengganti pelatihan '
                'atau penanganan tenaga medis. Dalam kondisi serius, segera '
                'hubungi 119 atau 112.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final a in _aids)
            Card(
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: a.color.withValues(alpha: 0.15),
                  child: Icon(a.icon, color: a.color),
                ),
                title: Text(a.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < a.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: a.color,
                            child: Text('${i + 1}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(a.steps[i])),
                        ],
                      ),
                    ),
                  if (a.warning != null)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(children: [
                        const Icon(Icons.info_outline, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(a.warning!,
                                style: const TextStyle(fontSize: 12.5))),
                      ]),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
