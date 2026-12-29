import 'package:flutter/material.dart';
import '../services/backend.dart';
import '../services/report_status_watcher.dart';
import '../widgets/illustrations.dart';
import '../widgets/ui.dart';
import 'report_screen.dart';

/// "Laporan Saya": halaman khusus berisi ID, tanggal, kategori, lokasi, status,
/// info verifikasi, alasan penolakan, dan riwayat tiap laporan.
class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  @override
  void initState() {
    super.initState();
    ReportStatusWatcher.markSeen();
    ReportStatusWatcher.check();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Laporan Saya'),
        actions: [
          IconButton(
            tooltip: 'Buat laporan baru',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ReportScreen())),
          ),
        ],
      ),
      body: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: IllustrationBanner(
            kind: IllustrationKind.verified,
            title: 'Pantau status laporanmu',
            subtitle: 'Menunggu → ditinjau admin → Terverifikasi / Ditolak.',
            height: 104,
          ),
        ),
        Expanded(child: MyReportsList(remote: Backend.configured)),
      ]),
    );
  }
}
