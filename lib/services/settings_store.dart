import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'facility_service.dart';
import 'location_controller.dart';
import 'nowcast_service.dart';
import 'photo_service.dart';
import 'profile_store.dart';
import 'report_store.dart';
import 'risk_service.dart';

final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

class SettingsStore {
  static const _kTheme = 'theme_mode';
  static const _kOnboard = 'onboarding_done';

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final t = p.getString(_kTheme);
    themeModeNotifier.value = ThemeMode.values.firstWhere(
      (m) => m.name == t,
      orElse: () => ThemeMode.system,
    );
  }

  static Future<void> setTheme(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kTheme, mode.name);
  }

  static const _kLastAlert = 'last_quake_alert';

  static Future<String?> lastQuakeAlert() async {
    final p = await SharedPreferences.getInstance();
    // Notifikasi latar belakang berjalan di isolate lain dan menulis ke
    // penyimpanan yang sama; baca ulang agar tidak memakai nilai lama.
    await p.reload();
    return p.getString(_kLastAlert);
  }

  static const _kNotif = 'quake_notif_enabled';
  static const _kMinMag = 'quake_notif_min_mag';
  static const defaultMinMag = 5.0;

  static Future<bool> quakeNotifEnabled() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    return p.getBool(_kNotif) ?? false;
  }

  static Future<void> setQuakeNotifEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kNotif, v);
  }

  static Future<double> quakeMinMag() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    return p.getDouble(_kMinMag) ?? defaultMinMag;
  }

  static Future<void> setQuakeMinMag(double v) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kMinMag, v);
  }

  static Future<void> setLastQuakeAlert(String key) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLastAlert, key);
  }

  static Future<bool> onboardingDone() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kOnboard) ?? false;
  }

  static Future<void> setOnboardingDone() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOnboard, true);
  }

  /// Menghapus semua data lokal (laporan dan fotonya, profil, kontak, tas siaga,
  /// rencana keluarga, cache gempa/peringatan/fasilitas). Pengaturan tampilan
  /// dan notifikasi tidak ikut dihapus.
  static Future<void> clearAllData() async {
    final p = await SharedPreferences.getInstance();
    for (final k in [
      'incident_reports',
      'emergency_profile',
      'personal_contacts',
      'prep_checklist',
      'quake_cache',
      'family_plan',
      'family_plans',
      'last_quake_alert',
      'alert_cache',
      'home_location',
      'loc_last',
      'report_status_seen',
      'weather_cache',
      'air_cache',
    ]) {
      await p.remove(k);
    }
    for (final k in p.getKeys().where((k) => k.startsWith('risk_')).toList()) {
      await p.remove(k);
    }
    riskRepo.reset();
    await FacilityService.clearCache();
    await PhotoService.deleteAllLocal();
    await alertRepo.reset();
    await locationController.clearSaved();
    profileNameNotifier.value = '';
    checklistDoneNotifier.value = 0;
    ReportStore.version.value++;
    localDataResetNotifier.value++;
  }
}
