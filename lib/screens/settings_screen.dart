import 'package:flutter/material.dart';
import '../config.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/quake_notifier.dart';
import '../services/settings_store.dart';
import 'privacy_screen.dart';
import '../widgets/ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notif = false;
  double _minMag = SettingsStore.defaultMinMag;
  bool _busy = false;
  bool _checkingServer = false;
  ServerHealthResult? _health;
  late final TextEditingController _serverUrlCtrl;

  static const _magOptions = [4.5, 5.0, 5.5, 6.0, 6.5, 7.0];

  @override
  void initState() {
    super.initState();
    _serverUrlCtrl = TextEditingController(text: ApiClient.baseUrl);
    _loadNotif();
  }

  @override
  void dispose() {
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadNotif() async {
    final e = await SettingsStore.quakeNotifEnabled();
    final m = await SettingsStore.quakeMinMag();
    if (!mounted) return;
    setState(() {
      _notif = e;
      _minMag = _magOptions.contains(m) ? m : SettingsStore.defaultMinMag;
    });
  }

  void _snack(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _checkServerConnection() async {
    if (_checkingServer) return;
    setState(() => _checkingServer = true);
    try {
      final typedUrl = _serverUrlCtrl.text.trim();
      if (typedUrl.isNotEmpty) {
        final res = await ApiClient.checkHealth(targetBaseUrl: typedUrl);
        if (!mounted) return;
        setState(() => _health = res);
      } else if (Backend.isRestApi) {
        final res = await ApiClient.checkHealth();
        if (!mounted) return;
        setState(() => _health = res);
      } else if (Backend.isSupabase) {
        final sw = Stopwatch()..start();
        try {
          await Backend.client.from('broadcast_alerts').select('id').limit(1);
          sw.stop();
          if (!mounted) return;
          setState(() {
            _health = ServerHealthResult(
              ok: true,
              service: 'Supabase Cloud',
              latencyMs: sw.elapsedMilliseconds,
              message:
                  'Terhubung ke Supabase Cloud (${sw.elapsedMilliseconds} ms).',
            );
          });
        } catch (e) {
          sw.stop();
          if (!mounted) return;
          setState(() {
            _health = ServerHealthResult(
              ok: false,
              latencyMs: sw.elapsedMilliseconds,
              message: 'Gagal menghubungi Supabase: $e',
            );
          });
        }
      } else {
        if (!mounted) return;
        setState(() {
          _health = const ServerHealthResult(
            ok: true,
            service: 'Database Lokal',
            latencyMs: 0,
            message:
                'Aplikasi berjalan di Mode Database Lokal Terintegrasi '
                '(tidak memerlukan server eksternal). Untuk menghubungkan ke '
                'backend Node.js, jalankan dengan '
                '--dart-define=API_BASE_URL=http://10.0.2.2:4000',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _checkingServer = false);
    }
  }


  Future<void> _applyServerUrl(String url) async {
    final clean = url.trim();
    if (clean.isNotEmpty &&
        !clean.startsWith('http://') &&
        !clean.startsWith('https://')) {
      _snack('URL harus diawali http:// atau https:// (contoh: http://10.0.2.2:4000).');
      return;
    }
    _serverUrlCtrl.text = clean;
    await Backend.applyRuntimeServerUrl(clean);
    authNotifier.value = null;
    await AuthService.init();
    if (!mounted) return;
    setState(() => _health = null);
    if (clean.isEmpty) {
      _snack('Beralih ke Mode Database Lokal (Offline).');
    } else {
      _snack('Server REST API diatur ke $clean. Menguji koneksi...');
      await _checkServerConnection();
    }
  }

  Future<void> _toggleNotif(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!on) {
        await SettingsStore.setQuakeNotifEnabled(false);
        await QuakeNotifier.unschedule();
        if (mounted) setState(() => _notif = false);
        return;
      }
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.notifications_active),
          title: const Text('Aktifkan notifikasi gempa?'),
          content: const Text(
              'InaSafe akan memeriksa data BMKG secara berkala di latar belakang '
              'dan memberi tahu saat ada gempa di atas batas magnitudo pilihanmu '
              'atau yang berpotensi tsunami, walau aplikasi ditutup.\n\n'
              'Pengecekan berjalan paling cepat tiap 15 menit sehingga bisa '
              'terlambat. Ini bukan sistem peringatan dini resmi. Android akan '
              'meminta izin notifikasi.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Lanjut')),
          ],
        ),
      );
      if (go != true) return;
      final granted = await QuakeNotifier.requestPermission();
      if (!mounted) return;
      if (!granted) {
        _snack('Izin notifikasi ditolak. Aktifkan di pengaturan Android '
            'jika ingin menerima notifikasi gempa.');
        return;
      }
      await SettingsStore.setQuakeNotifEnabled(true);
      await QuakeNotifier.schedule();
      if (mounted) setState(() => _notif = true);
    } catch (_) {
      if (mounted) {
        _snack('Notifikasi tidak dapat diaktifkan di perangkat ini.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua data lokal?'),
        content: const Text(
            'Laporan beserta fotonya, profil, kontak darurat, rencana keluarga, '
            'centang tas siaga, dan cache (gempa, peringatan, fasilitas) di HP '
            'ini akan dihapus. Tindakan ini tidak bisa dibatalkan.'),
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
    if (ok != true) return;
    await SettingsStore.clearAllData();
    if (mounted) _snack('Data lokal dihapus.');
  }

  String _activeEndpointLabel() {
    if (Backend.isRestApi) return ApiClient.baseUrl;
    if (Backend.isSupabase) return supabaseUrl.trim();
    return 'Penyimpanan lokal perangkat (SharedPreferences)';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final titleStyle = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(fontWeight: FontWeight.bold);

    return Scaffold(
      appBar: GradientAppBar(title: const Text('Pengaturan & Tentang')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tampilan', style: titleStyle),
          const SizedBox(height: 10),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeModeNotifier,
            builder: (_, mode, __) => SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('Otomatis')),
                ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode),
                    label: Text('Terang')),
                ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode),
                    label: Text('Gelap')),
              ],
              selected: {mode},
              onSelectionChanged: (s) => SettingsStore.setTheme(s.first),
            ),
          ),
          const SizedBox(height: 24),
          Text('Koneksi Server', style: titleStyle),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Backend.isLocalDb
                            ? Icons.storage_rounded
                            : Icons.cloud_done_outlined,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Backend.modeLabel,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700),
                            ),
                            Text(
                              _activeEndpointLabel(),
                              style: TextStyle(
                                  fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _serverUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL Backend Node.js + MySQL (XAMPP)',
                      hintText: 'http://10.0.2.2:4000',
                      helperText:
                          'Emulator Android: http://10.0.2.2:4000 • HP fisik: http://IP-LAN-LAPTOP:4000 • Kosongkan untuk Mode Lokal.',
                      helperMaxLines: 2,
                      prefixIcon: Icon(Icons.link_rounded),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        label: const Text('Emulator (10.0.2.2)'),
                        onPressed: () =>
                            setState(() => _serverUrlCtrl.text = 'http://10.0.2.2:4000'),
                      ),
                      ActionChip(
                        label: const Text('Localhost'),
                        onPressed: () =>
                            setState(() => _serverUrlCtrl.text = 'http://127.0.0.1:4000'),
                      ),
                      ActionChip(
                        label: const Text('Mode Lokal'),
                        onPressed: () => _applyServerUrl(''),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _checkingServer
                              ? null
                              : () => _applyServerUrl(_serverUrlCtrl.text),
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('Simpan & Pakai'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _checkingServer ? null : _checkServerConnection,
                          icon: _checkingServer
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.network_check_rounded, size: 18),
                          label: Text(_checkingServer ? 'Mengecek...' : 'Tes Server'),
                        ),
                      ),
                    ],
                  ),
                  if (_health != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (_health!.ok ? Colors.green : cs.error)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (_health!.ok ? Colors.green : cs.error)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _health!.ok
                                ? Icons.check_circle_outline
                                : Icons.error_outline,
                            size: 18,
                            color: _health!.ok ? Colors.green.shade800 : cs.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _health!.message,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (QuakeNotifier.supported) ...[
            const SizedBox(height: 24),
            Text('Notifikasi gempa', style: titleStyle),
            const SizedBox(height: 8),
            Card(
              child: Column(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active),
                  title: const Text('Beri tahu saat aplikasi ditutup'),
                  subtitle: const Text(
                      'Gempa di atas batas magnitudo atau berpotensi tsunami '
                      '(BMKG). Dicek berkala, bisa terlambat.'),
                  value: _notif,
                  onChanged: _busy ? null : _toggleNotif,
                ),
                if (_notif)
                  ListTile(
                    leading: const Icon(Icons.vibration),
                    title: const Text('Batas magnitudo'),
                    subtitle: const Text(
                        'Gempa berpotensi tsunami selalu diberitahukan.'),
                    trailing: DropdownButton<double>(
                      value: _minMag,
                      items: [
                        for (final m in _magOptions)
                          DropdownMenuItem(
                              value: m, child: Text('M ${m.toStringAsFixed(1)}+')),
                      ],
                      onChanged: (v) async {
                        if (v == null) return;
                        setState(() => _minMag = v);
                        await SettingsStore.setQuakeMinMag(v);
                      },
                    ),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 24),
          Text('Sumber Data', style: titleStyle),
          const SizedBox(height: 8),
          const Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.vibration),
                  title: Text('Data gempa bumi'),
                  subtitle: Text(
                      'BMKG (Badan Meteorologi, Klimatologi, dan Geofisika) - data.bmkg.go.id'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.warning_amber),
                  title: Text('Peringatan dini cuaca'),
                  subtitle: Text(
                      'BMKG, Peringatan Dini Cuaca (Nowcast) format CAP - data.bmkg.go.id'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.wb_cloudy),
                  title: Text('Prakiraan cuaca & kualitas udara'),
                  subtitle: Text(
                      'Open-Meteo (open-meteo.com); kualitas udara dari model CAMS ENSEMBLE'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.map),
                  title: Text('Peta dasar & fasilitas darurat'),
                  subtitle: Text(
                      '© OpenStreetMap contributors (lisensi ODbL). Fasilitas diambil '
                      'lewat Overpass API; data disunting relawan dan belum '
                      'diverifikasi InaSafe.'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.layers),
                  title: Text('Risiko wilayah'),
                  subtitle: Text(
                      'Indeks bahaya banjir, gempa bumi, dan longsor dari BNPB '
                      'InaRISK (layanan peta publik gis.bnpb.go.id), diukur di '
                      'titik pusat kota. Bukan pengganti peta resmi; untuk '
                      'keputusan penting buka inarisk.bnpb.go.id.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Tentang InaSafe', style: titleStyle),
          const SizedBox(height: 8),
          Card(
            color: cs.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'InaSafe (Disaster Information & Emergency Response System) '
                'adalah proyek kuliah. Aplikasi ini bukan aplikasi '
                'resmi BNPB dan tidak terhubung otomatis dengan petugas '
                'penyelamat. Dalam keadaan darurat, hubungi 112.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privasi & Data'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const PrivacyScreen())),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.delete_outline, color: cs.error),
                title: Text('Hapus semua data lokal',
                    style: TextStyle(color: cs.error)),
                onTap: _clear,
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
