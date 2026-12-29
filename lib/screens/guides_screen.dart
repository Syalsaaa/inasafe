import 'package:flutter/material.dart';
import '../widgets/illustrations.dart';
import '../data/app_data.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

class GuidesScreen extends StatelessWidget {
  const GuidesScreen({super.key});

  Widget _section(String title, IconData icon, Color color, List<String> items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 6),
            Text(title,
                style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ]),
          const SizedBox(height: 4),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 2),
              child: Text('• $s'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Panduan Keselamatan')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const IllustrationBanner(
            kind: IllustrationKind.guide,
            title: 'Panduan Kesiapsiagaan',
            subtitle: 'Sebelum, saat, dan sesudah bencana.',
            height: 112,
          ),
          const SizedBox(height: 12),
          for (final g in AppData.guides)
            Card(
              child: ExpansionTile(
                leading: Icon(g.type.icon),
                title: Text(g.type.label,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section('Sebelum', Icons.schedule, Colors.blue, g.before),
                  _section('Saat kejadian', Icons.warning_amber,
                      Colors.red, g.during),
                  _section('Setelah', Icons.check_circle, Colors.green, g.after),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
