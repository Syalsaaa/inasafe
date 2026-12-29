import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bmkg_service.dart';
import '../services/nowcast_service.dart';
import '../services/location_controller.dart';
import '../services/auth_service.dart';
import '../services/profile_store.dart';
import '../services/report_status_watcher.dart';
import 'emergency_screen.dart';
import 'my_reports_screen.dart';
import '../services/quake_notifier.dart';
import '../services/settings_store.dart';
import '../widgets/quake_widgets.dart';
import 'condition_screen.dart';
import '../models/models.dart';
import 'bencana_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'risk_map_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  final Set<int> _visited = {0};
  String? _lastAlertKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reportUpdatesNotifier.addListener(_onReportUpdate);
    authNotifier.addListener(_onAuth);
    _onAuth();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootLocation());
    locationController.watchServiceStatus();
    quakeRepo.start();
    alertRepo.start();
    QuakeNotifier.ensureScheduledIfEnabled();
    ProfileStore.loadProfile().then((p) => profileNameNotifier.value = p.name);
    ProfileStore.loadChecklist()
        .then((s) => checklistDoneNotifier.value = s.length);
    SettingsStore.lastQuakeAlert().then((v) {
      _lastAlertKey = v;
      quakeRepo.addListener(_onQuake);
      _onQuake();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reportUpdatesNotifier.removeListener(_onReportUpdate);
    authNotifier.removeListener(_onAuth);
    quakeRepo.removeListener(_onQuake);
    locationController.stopWatchingServiceStatus();
    super.dispose();
  }

  /// Lokasi hanya dilacak saat aplikasi di layar (tanpa lokasi latar belakang).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = locationController;
    if (state == AppLifecycleState.resumed) {
      c.refresh(requestPermission: false).then((_) => c.startTracking());
      ReportStatusWatcher.check();
    } else if (state == AppLifecycleState.paused) {
      c.stopTracking();
    }
  }

  /// Alur awal: langsung minta izin & ambil posisi asli HP.
  Future<void> _bootLocation() async {
    final c = locationController;
    if (!c.enabled) return;
    await c.markAsked();
    await c.refresh(requestPermission: true);
    await c.startTracking();
  }

  void _onAuth() {
    if (authNotifier.value != null) {
      ReportStatusWatcher.start();
    } else {
      ReportStatusWatcher.stop();
      reportUpdatesNotifier.value = const [];
    }
  }

  void _onReportUpdate() {
    final l = reportUpdatesNotifier.value;
    if (l.isEmpty || !mounted) return;
    final r = l.first;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l.length == 1
            ? 'Laporanmu (${r.type.label}) kini: ${r.status.label}'
            : '${l.length} laporanmu berubah status'),
        action: SnackBarAction(
          label: 'Lihat',
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const MyReportsScreen())),
        ),
      ));
  }

  void _go(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  /// Peringatan di dalam aplikasi untuk gempa baru yang signifikan.
  void _onQuake() {
    final g = quakeRepo.latest;
    if (g == null || !mounted) return;
    final key = g.alertKey;
    if (key == _lastAlertKey) return;
    final recent = g.dateTime != null &&
        DateTime.now().toUtc().difference(g.dateTime!.toUtc()).inMinutes.abs() <
            90;
    if (!recent || !(g.magnitude >= 5 || g.tsunami)) return;

    _lastAlertKey = key;
    SettingsStore.setLastQuakeAlert(key);
    QuakeNotifier.cancelShown();
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(g.tsunami ? Icons.waves : Icons.vibration,
            color: g.tsunami ? Colors.red : Colors.deepOrange, size: 36),
        title: Text(g.tsunami ? 'Gempa berpotensi tsunami' : 'Gempa signifikan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MagnitudeBadge(g.magnitude, size: 64),
            const SizedBox(height: 12),
            Text(g.wilayah, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(g.potensi,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: g.tsunami ? Colors.red : null)),
            const SizedBox(height: 8),
            const Text('Sumber: BMKG', style: TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              disasterSelectedNotifier.value =
                  g.tsunami ? DisasterType.tsunami : DisasterType.gempa;
              _go(2);
            },
            child: const Text('Lihat detail'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(onNavigate: _go),
      const RiskMapScreen(),
      const BencanaScreen(),
      const ConditionScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              heroTag: 'sos',
              backgroundColor: const Color(0xFFD32F2F),
              foregroundColor: Colors.white,
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const EmergencyScreen())),
              icon: const Icon(Icons.sos),
              label: const Text('Darurat'),
            )
          : null,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < pages.length; i++)
            _visited.contains(i) ? pages[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda'),
          NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Peta'),
          NavigationDestination(
              icon: Icon(Icons.warning_amber_rounded),
              selectedIcon: Icon(Icons.warning_rounded),
              label: 'Bencana'),
          NavigationDestination(
              icon: Icon(Icons.wb_cloudy_outlined),
              selectedIcon: Icon(Icons.wb_cloudy),
              label: 'Cuaca'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil'),
        ],
      ),
      ),
    );
  }
}
