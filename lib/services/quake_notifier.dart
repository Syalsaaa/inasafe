import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import '../models/gempa.dart';
import 'bmkg_service.dart';
import 'settings_store.dart';

const _taskName = 'inasafe.quakeCheck';
const _uniqueName = 'inasafe-quake-check';
const _channelId = 'quake_alerts';
const _notifId = 5001;

/// Titik masuk isolate latar belakang (workmanager). Wajib top-level.
@pragma('vm:entry-point')
void quakeCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    DartPluginRegistrant.ensureInitialized();
    return QuakeNotifier.checkAndNotify();
  });
}

/// Notifikasi gempa saat aplikasi ditutup (Android).
///
/// Cara kerja: workmanager menjalankan pengecekan berkala (minimal tiap 15
/// menit, jadwal akhirnya ditentukan sistem Android) ke autogempa.json BMKG.
/// Notifikasi dikirim bila gempa terbaru M >= batas pengguna atau berpotensi
/// tsunami. Kunci gempa yang sudah diberitahukan disimpan bersama dengan dialog
/// di dalam aplikasi, jadi satu gempa tidak diberitahukan dua kali.
///
/// BUKAN sistem peringatan dini resmi dan bisa terlambat. Untuk peringatan
/// resmi ikuti BMKG/BPBD.
class QuakeNotifier {
  static final _plugin = FlutterLocalNotificationsPlugin();

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> _init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  /// Meminta izin notifikasi (Android 13+). true bila diizinkan.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  static Future<void> _initWorkmanager() async {
    await Workmanager().initialize(quakeCallbackDispatcher);
  }

  static Future<void> schedule() async {
    if (!supported) return;
    await _initWorkmanager();
    await Workmanager().registerPeriodicTask(
      _uniqueName,
      _taskName,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  static Future<void> unschedule() async {
    if (!supported) return;
    await _initWorkmanager();
    await Workmanager().cancelByUniqueName(_uniqueName);
  }

  /// Dipanggil saat aplikasi dibuka: pastikan jadwal ada jika pengguna
  /// mengaktifkannya (jadwal bisa hilang setelah pembaruan aplikasi / HP).
  static Future<void> ensureScheduledIfEnabled() async {
    if (!supported) return;
    try {
      if (await SettingsStore.quakeNotifEnabled()) await schedule();
    } catch (e) {
      debugPrint('Jadwal notifikasi gempa gagal: $e');
    }
  }

  /// Sembunyikan notifikasi yang masih tampil (mis. saat dialog di aplikasi
  /// sudah menampilkan gempa yang sama).
  static Future<void> cancelShown() async {
    if (!supported) return;
    try {
      await _init();
      await _plugin.cancel(id: _notifId);
    } catch (_) {}
  }

  /// Satu putaran pengecekan. Mengembalikan true bila selesai (walau tidak ada
  /// notifikasi), false bila gagal sehingga sistem boleh mencoba lagi.
  @visibleForTesting
  static Future<bool> checkAndNotify({
    Future<void> Function(Gempa g)? show,
  }) async {
    try {
      if (!await SettingsStore.quakeNotifEnabled()) return true;
      final minMag = await SettingsStore.quakeMinMag();
      final g = BmkgService.parseLatest(
          await BmkgService.fetchRaw('autogempa.json'));
      if (!g.shouldAlert(minMag)) return true;
      if (g.alertKey == await SettingsStore.lastQuakeAlert()) return true;
      // Simpan kunci SEBELUM menampilkan: jika aplikasi dibuka bersamaan,
      // dialog di aplikasi tidak muncul lagi untuk gempa yang sama.
      await SettingsStore.setLastQuakeAlert(g.alertKey);
      await (show ?? _show)(g);
      return true;
    } catch (e) {
      debugPrint('Cek gempa latar belakang gagal: $e');
      return false;
    }
  }

  static Future<void> _show(Gempa g) async {
    await _init();
    final title = g.tsunami
        ? 'Gempa M ${g.magnitude.toStringAsFixed(1)} berpotensi tsunami'
        : 'Gempa M ${g.magnitude.toStringAsFixed(1)}';
    await _plugin.show(
      id: _notifId,
      title: title,
      body: '${g.wilayah}\n${g.tanggal} ${g.jam}. ${g.potensi}. Sumber: BMKG',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Peringatan gempa',
          channelDescription: 'Gempa signifikan dan berpotensi tsunami (BMKG)',
          importance: Importance.max,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(
              '${g.wilayah}\n${g.tanggal} ${g.jam}. ${g.potensi}. Sumber: BMKG'),
        ),
      ),
    );
  }
}
