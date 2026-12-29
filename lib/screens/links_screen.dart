import 'package:flutter/material.dart';
import '../widgets/illustrations.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/ui.dart';

class _Link {
  final String title;
  final String subtitle;
  final String url;
  final IconData icon;
  const _Link(this.title, this.subtitle, this.url, this.icon);
}

const _links = <_Link>[
  _Link('BMKG', 'Cuaca, iklim, gempa bumi, dan tsunami',
      'https://www.bmkg.go.id', Icons.cloud),
  _Link('BNPB', 'Badan Nasional Penanggulangan Bencana',
      'https://bnpb.go.id', Icons.shield),
  _Link('InaRISK', 'Peta risiko bencana resmi BNPB',
      'https://inarisk.bnpb.go.id', Icons.map),
  _Link('MAGMA Indonesia', 'Status dan laporan aktivitas gunung api (PVMBG)',
      'https://magma.esdm.go.id/', Icons.terrain),
  _Link('Basarnas', 'Badan SAR Nasional', 'https://basarnas.go.id',
      Icons.sailing),
  _Link('Palang Merah Indonesia', 'Bantuan kemanusiaan dan donor darah',
      'https://pmi.or.id', Icons.volunteer_activism),
  _Link('Turn Back Hoax', 'Periksa kabar bencana yang diragukan (Mafindo)',
      'https://turnbackhoax.id', Icons.fact_check),
];

class LinksScreen extends StatelessWidget {
  const LinksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Sumber Resmi')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const IllustrationBanner(
            kind: IllustrationKind.verified,
            title: 'Sumber Resmi',
            subtitle: 'Rujukan resmi BMKG, BNPB, dan lainnya.',
            height: 112,
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Rujukan informasi kebencanaan yang dapat dipercaya. Tautan dibuka '
              'di browser.',
              style: TextStyle(fontSize: 13),
            ),
          ),
          for (final l in _links)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Icon(l.icon)),
                title: Text(l.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(l.subtitle),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(Uri.parse(l.url),
                    mode: LaunchMode.externalApplication),
              ),
            ),
        ],
      ),
    );
  }
}
