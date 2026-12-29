import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/family_plan.dart';
import '../models/profile.dart';

/// Dipakai Home untuk menampilkan nama & progres tas siaga secara langsung.
final profileNameNotifier = ValueNotifier<String>('');
final checklistDoneNotifier = ValueNotifier<int>(0);

/// Naik setiap data lokal dihapus supaya layar yang masih hidup (mis. tab
/// Profil di IndexedStack) memuat ulang isinya dan tidak menyimpan data lama.
final localDataResetNotifier = ValueNotifier<int>(0);

class ProfileStore {
  static const _kProfile = 'emergency_profile';
  static const _kContacts = 'personal_contacts';
  static const _kChecklist = 'prep_checklist';

  static Future<EmergencyProfile> loadProfile() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kProfile);
    if (raw == null) return const EmergencyProfile();
    return EmergencyProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveProfile(EmergencyProfile profile) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kProfile, jsonEncode(profile.toJson()));
    profileNameNotifier.value = profile.name;
  }

  static Future<List<PersonalContact>> loadContacts() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_kContacts) ?? [];
    return raw
        .map((e) =>
            PersonalContact.fromJson(jsonDecode(e) as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveContacts(List<PersonalContact> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
        _kContacts, list.map((c) => jsonEncode(c.toJson())).toList());
  }

  static const _kHome = 'home_location';

  static Future<HomeLocation?> loadHome() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kHome);
    if (raw == null) return null;
    try {
      return HomeLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveHome(HomeLocation? h) async {
    final p = await SharedPreferences.getInstance();
    if (h == null) {
      await p.remove(_kHome);
    } else {
      await p.setString(_kHome, jsonEncode(h.toJson()));
    }
  }

  static const _kPlan = 'family_plan';

  static Future<Map<String, String>> loadPlan() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kPlan);
    if (raw == null) return {};
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(k, v.toString()));
  }

  static Future<void> savePlan(Map<String, String> plan) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPlan, jsonEncode(plan));
  }

  static const _kPlans = 'family_plans';

  /// Semua rencana tersimpan, terbaru di atas. Rencana tunggal versi lama
  /// ('family_plan') otomatis dipindahkan sekali.
  static Future<List<FamilyPlan>> loadPlans() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kPlans);
    var list = <FamilyPlan>[];
    if (raw != null) {
      try {
        list = FamilyPlan.decodeList(raw);
      } catch (_) {}
    } else {
      final old = await loadPlan();
      if (old.values.any((v) => v.trim().isNotEmpty)) {
        list = [
          FamilyPlan(
              id: newPlanId(),
              title: 'Rencana Keluarga',
              updatedAt: DateTime.now(),
              values: old)
        ];
        await p.setString(_kPlans, FamilyPlan.encodeList(list));
      }
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  static String newPlanId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// Tambah rencana baru, atau perbarui yang id-nya sama.
  static Future<void> upsertPlan(FamilyPlan plan) async {
    final p = await SharedPreferences.getInstance();
    final list = await loadPlans();
    final i = list.indexWhere((e) => e.id == plan.id);
    if (i >= 0) {
      list[i] = plan;
    } else {
      list.add(plan);
    }
    await p.setString(_kPlans, FamilyPlan.encodeList(list));
  }

  static Future<void> deletePlan(String id) async {
    final p = await SharedPreferences.getInstance();
    final list = await loadPlans();
    list.removeWhere((e) => e.id == id);
    await p.setString(_kPlans, FamilyPlan.encodeList(list));
  }

  static Future<Set<String>> loadChecklist() async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList(_kChecklist) ?? []).toSet();
  }

  static Future<void> saveChecklist(Set<String> done) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kChecklist, done.toList());
    checklistDoneNotifier.value = done.length;
  }
}
