import 'package:flutter/material.dart';
import '../models/gempa.dart';
import '../services/bmkg_service.dart';
import '../utils/format.dart';
import '../widgets/quake_widgets.dart';

/// Isi info gempa BMKG (tanpa Scaffold) supaya bisa disematkan di tab Bencana.
class GempaView extends StatelessWidget {
  const GempaView({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(tabs: [
            Tab(text: 'Terbaru'),
            Tab(text: 'M 5.0+'),
            Tab(text: 'Dirasakan'),
          ]),
          Expanded(
            child: ListenableBuilder(
              listenable: quakeRepo,
              builder: (context, _) => Column(
                children: [
                  if (quakeRepo.offline && quakeRepo.latest != null)
                    Container(
                      width: double.infinity,
                      color: Colors.amber.shade100,
                      padding: const EdgeInsets.all(8),
                      child: const Text(
                        'Mode offline: menampilkan data tersimpan terakhir.',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(fontSize: 12.5, color: Colors.black87),
                      ),
                    ),
                  Expanded(
                    child: TabBarView(children: [
                      const _LatestTab(),
                      _ListTab(
                          items: quakeRepo.m5,
                          emptyText: 'Belum ada data gempa M 5.0+.'),
                      _ListTab(
                          items: quakeRepo.felt,
                          emptyText: 'Belum ada data gempa dirasakan.'),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _footer() {
  final t = quakeRepo.lastUpdated;
  return Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Text(
      'Sumber data: BMKG (Badan Meteorologi, Klimatologi, dan Geofisika)'
      '${t != null ? '\nDiperbarui pukul ${hhmm(t)} • otomatis tiap 3 menit' : ''}',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12),
    ),
  );
}

Widget _stateMessage() {
  if (quakeRepo.error != null) {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(children: [
        const Icon(Icons.cloud_off, size: 56),
        const SizedBox(height: 10),
        Text(quakeRepo.error!, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        FilledButton(
            onPressed: quakeRepo.refresh, child: const Text('Coba lagi')),
      ]),
    );
  }
  return const Padding(
    padding: EdgeInsets.only(top: 100),
    child: Center(child: CircularProgressIndicator()),
  );
}

Widget _summary(List<Gempa> items) {
  final maxMag =
      items.fold<double>(0, (m, g) => g.magnitude > m ? g.magnitude : m);
  return Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(children: [
            Text('${items.length}',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const Text('Kejadian', style: TextStyle(fontSize: 12)),
          ]),
          Column(children: [
            Text(maxMag.toStringAsFixed(1),
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: magnitudeColor(maxMag))),
            const Text('Magnitudo terbesar', style: TextStyle(fontSize: 12)),
          ]),
        ],
      ),
    ),
  );
}

class _LatestTab extends StatelessWidget {
  const _LatestTab();

  @override
  Widget build(BuildContext context) {
    final g = quakeRepo.latest;
    return RefreshIndicator(
      onRefresh: quakeRepo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (g == null)
            _stateMessage()
          else ...[
            QuakeDetailContent(gempa: g),
            _footer(),
          ],
        ],
      ),
    );
  }
}

class _ListTab extends StatelessWidget {
  final List<Gempa> items;
  final String emptyText;
  const _ListTab({required this.items, required this.emptyText});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: quakeRepo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (items.isEmpty)
            (quakeRepo.loading || quakeRepo.error != null)
                ? _stateMessage()
                : Padding(
                    padding: const EdgeInsets.only(top: 80),
                    child: Center(child: Text(emptyText)),
                  )
          else ...[
            _summary(items),
            const SizedBox(height: 6),
            for (final g in items)
              QuakeTile(gempa: g, onTap: () => showQuakeDetail(context, g)),
            _footer(),
          ],
        ],
      ),
    );
  }
}
