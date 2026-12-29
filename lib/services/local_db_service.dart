import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/admin_models.dart';
import '../models/models.dart';

/// Database lokal terstruktur (SharedPreferences JSON tables) agar seluruh fitur
/// Fullstack InaSafe v6.0 (Auth, Admin 5 Tab, Laporan Terverifikasi, Siaran
/// Peringatan Dini, Fasilitas Darurat, Audit Log) berjalan 100% langsung di HP
/// tanpa menunggu konfigurasi server eksternal.
class LocalDbService {
  static const _kSeeded = 'v6_db_seeded_v1';
  static const _kUsers = 'v6_db_users';
  static const _kPasswords = 'v6_db_passwords';
  static const _kSessionUserId = 'v6_db_session_uid';
  static const _kGuestSkipped = 'v6_guest_skipped';
  static const _kReports = 'v6_db_reports';
  static const _kReportOwners = 'v6_db_report_owners';
  static const _kHistory = 'v6_db_report_history';
  static const _kBroadcasts = 'v6_db_broadcasts';
  static const _kFacilities = 'v6_db_facilities';
  static const _kAudit = 'v6_db_audit_logs';

  static Future<void> ensureSeeded() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_kSeeded) == true) return;

    final now = DateTime.now();

    // 1. Seed akun bawaan (Super Admin, Petugas BPBD, Warga Siaga)
    final users = [
      ManagedUser(
        id: 'u-admin-001',
        fullName: 'Admin Pusdalops',
        email: 'admin@inasafe.id',
        phone: '0811-2233-4455',
        role: UserRole.superAdmin,
        status: 'aktif',
        trustScore: 100,
        agency: 'Pusdalops InaSafe Nasional',
        assignedRegion: 'Nasional',
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      ManagedUser(
        id: 'u-petugas-002',
        fullName: 'Petugas BPBD Riau',
        email: 'petugas@inasafe.id',
        phone: '0812-7788-9900',
        role: UserRole.petugas,
        status: 'aktif',
        trustScore: 92,
        agency: 'BPBD Provinsi Riau',
        assignedRegion: 'Riau & Sumatera',
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      ManagedUser(
        id: 'u-warga-003',
        fullName: 'Warga Siaga',
        email: 'warga@inasafe.id',
        phone: '0821-3344-5566',
        role: UserRole.warga,
        status: 'aktif',
        trustScore: 70,
        agency: 'Relawan Warga',
        assignedRegion: 'Pekanbaru',
        createdAt: now.subtract(const Duration(days: 7)),
      ),
    ];
    final passwords = {
      'admin@inasafe.id': 'admin123',
      'petugas@inasafe.id': 'petugas123',
      'warga@inasafe.id': 'warga123',
    };

    // 2. Seed contoh laporan di semua status agar Panel Admin langsung hidup
    final reports = [
      IncidentReport(
        id: 'rep-demo-001',
        type: DisasterType.banjir,
        locationText: 'Jl. Sudirman, Senapelan, Pekanbaru',
        lat: 0.5335,
        lng: 101.4474,
        description:
            'Genangan setinggi 40 cm setelah hujan deras 2 jam. Arus kendaraan melambat di kedua arah.',
        time: now.subtract(const Duration(minutes: 45)),
        incidentAt: now.subtract(const Duration(hours: 1)),
        status: ReportStatus.menunggu,
        reporterName: 'Warga Siaga',
        confidenceScore: 84,
        corroborationCount: 2,
      ),
      IncidentReport(
        id: 'rep-demo-002',
        type: DisasterType.kebakaran,
        locationText: 'Lahan Kosong Rimbo Panjang, Kampar',
        lat: 0.4512,
        lng: 101.3450,
        description:
            'Asap putih tipis terlihat dari lahan gambut dekat jalan lintas. Tim Damkar sudah dihubungi.',
        time: now.subtract(const Duration(hours: 3)),
        incidentAt: now.subtract(const Duration(hours: 3, minutes: 20)),
        status: ReportStatus.terverifikasi,
        reporterName: 'Warga Siaga',
        reviewerName: 'Admin Pusdalops',
        reviewedAt: now.subtract(const Duration(hours: 2, minutes: 30)),
        confidenceScore: 93,
        corroborationCount: 3,
      ),
      IncidentReport(
        id: 'rep-demo-003',
        type: DisasterType.gempa,
        locationText: 'Pesisir Barat Sumatera',
        lat: -0.9471,
        lng: 100.4172,
        description: 'Laporan uji coba tanpa koordinat valid.',
        time: now.subtract(const Duration(days: 1)),
        incidentAt: now.subtract(const Duration(days: 1)),
        status: ReportStatus.ditolak,
        reporterName: 'Warga Siaga',
        reviewerName: 'Petugas BPBD Riau',
        reviewedAt: now.subtract(const Duration(hours: 20)),
        rejectionReason: 'Tidak sesuai data gempa resmi BMKG pada waktu tersebut.',
        confidenceScore: 35,
        corroborationCount: 1,
      ),
    ];

    final reportOwners = {
      'rep-demo-001': 'u-warga-003',
      'rep-demo-002': 'u-warga-003',
      'rep-demo-003': 'u-warga-003',
    };

    final history = <String, List<Map<String, dynamic>>>{
      'rep-demo-001': [
        {
          'action': 'submitted',
          'actor_name': 'Warga Siaga',
          'actor_role': 'warga',
          'to_status': 'menunggu',
          'created_at': now.subtract(const Duration(minutes: 45)).toIso8601String(),
        }
      ],
      'rep-demo-002': [
        {
          'action': 'submitted',
          'actor_name': 'Warga Siaga',
          'actor_role': 'warga',
          'to_status': 'menunggu',
          'created_at': now.subtract(const Duration(hours: 3)).toIso8601String(),
        },
        {
          'action': 'verified',
          'actor_name': 'Admin Pusdalops',
          'actor_role': 'admin',
          'from_status': 'menunggu',
          'to_status': 'terverifikasi',
          'note': 'Dikonfirmasi bersama pos lapangan BPBD.',
          'created_at': now.subtract(const Duration(hours: 2, minutes: 30)).toIso8601String(),
        },
      ],
      'rep-demo-003': [
        {
          'action': 'submitted',
          'actor_name': 'Warga Siaga',
          'actor_role': 'warga',
          'to_status': 'menunggu',
          'created_at': now.subtract(const Duration(days: 1)).toIso8601String(),
        },
        {
          'action': 'rejected',
          'actor_name': 'Petugas BPBD Riau',
          'actor_role': 'admin',
          'from_status': 'menunggu',
          'to_status': 'ditolak',
          'note': 'Tidak sesuai data gempa resmi BMKG pada waktu tersebut.',
          'created_at': now.subtract(const Duration(hours: 20)).toIso8601String(),
        },
      ],
    };

    // 3. Seed siaran peringatan dini
    final broadcasts = [
      BroadcastAlert(
        id: 'bc-001',
        title: 'Waspada Hujan Lebat & Petir',
        message:
            'Berpotensi hujan intensitas sedang-lebat disertai angin kencang pada sore hingga malam hari. Hindari berteduh di bawah pohon besar dan pantau genangan.',
        severity: 'waspada',
        regionName: 'Pekanbaru & Sekitarnya',
        disasterType: 'banjir',
        active: true,
        createdByName: 'Admin Pusdalops',
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ];

    // 4. Seed fasilitas darurat terverifikasi
    final facilities = [
      const AdminFacility(
        id: 'fac-001',
        name: 'RSUD Arifin Achmad Pekanbaru',
        type: 'rumah_sakit',
        address: 'Jl. Diponegoro No. 2, Pekanbaru',
        phone: '0761-21618',
        lat: 0.5240,
        lng: 101.4520,
      ),
      const AdminFacility(
        id: 'fac-002',
        name: 'BPBD Provinsi Riau',
        type: 'bpbd',
        address: 'Jl. Jend. Sudirman, Pekanbaru',
        phone: '0761-857000',
        lat: 0.5071,
        lng: 101.4478,
      ),
      const AdminFacility(
        id: 'fac-003',
        name: 'Dinas Damkar Pekanbaru',
        type: 'damkar',
        address: 'Jl. Cempaka No. 1, Pekanbaru',
        phone: '0761-22382',
        lat: 0.5265,
        lng: 101.4430,
      ),
      const AdminFacility(
        id: 'fac-004',
        name: 'RSUPN Dr. Cipto Mangunkusumo',
        type: 'rumah_sakit',
        address: 'Jl. Diponegoro No. 71, Jakarta Pusat',
        phone: '1500135',
        lat: -6.1976,
        lng: 106.8469,
      ),
      const AdminFacility(
        id: 'fac-005',
        name: 'BPBD DKI Jakarta',
        type: 'bpbd',
        address: 'Jl. Kyai Haji Zainul Arifin No. 71, Jakarta Pusat',
        phone: '112',
        lat: -6.1656,
        lng: 106.8147,
      ),
    ];

    // 5. Seed log audit awal
    final audits = [
      SystemAuditLog(
        id: 'aud-001',
        actorName: 'Admin Pusdalops',
        actorRole: 'super_admin',
        action: 'system_init',
        target: 'database',
        details: 'Inisialisasi Database InaSafe v6.0 Fullstack berhasil.',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      SystemAuditLog(
        id: 'aud-002',
        actorName: 'Admin Pusdalops',
        actorRole: 'super_admin',
        action: 'report_terverifikasi',
        target: 'rep-demo-002',
        details: 'Laporan kebakaran lahan diverifikasi.',
        createdAt: now.subtract(const Duration(hours: 2, minutes: 30)),
      ),
    ];

    await p.setString(_kUsers, jsonEncode(users.map((e) => e.toJson()).toList()));
    await p.setString(_kPasswords, jsonEncode(passwords));
    await p.setString(_kReports, jsonEncode(reports.map((e) => e.toJson()).toList()));
    await p.setString(_kReportOwners, jsonEncode(reportOwners));
    await p.setString(_kHistory, jsonEncode(history));
    await p.setString(
        _kBroadcasts, jsonEncode(broadcasts.map((e) => e.toJson()).toList()));
    await p.setString(
        _kFacilities, jsonEncode(facilities.map((e) => e.toJson()).toList()));
    await p.setString(_kAudit, jsonEncode(audits.map((e) => e.toJson()).toList()));
    await p.setBool(_kSeeded, true);
  }

  static String newId(String prefix) {
    final r = Random.secure();
    final hex = List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join();
    return '$prefix-${DateTime.now().millisecondsSinceEpoch}-$hex';
  }

  // --- Guest skip flag ---
  static Future<bool> isGuestSkipped() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kGuestSkipped) ?? false;
  }

  static Future<void> setGuestSkipped(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kGuestSkipped, v);
  }

  // --- Session ---
  static Future<String?> getSessionUserId() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kSessionUserId);
  }

  static Future<void> setSessionUserId(String? uid) async {
    final p = await SharedPreferences.getInstance();
    if (uid == null) {
      await p.remove(_kSessionUserId);
    } else {
      await p.setString(_kSessionUserId, uid);
    }
  }

  // --- Users ---
  static Future<List<ManagedUser>> loadUsers() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kUsers);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => ManagedUser.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> saveUsers(List<ManagedUser> users) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUsers, jsonEncode(users.map((e) => e.toJson()).toList()));
  }

  static Future<Map<String, String>> loadPasswords() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kPasswords);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map)
        .map((k, v) => MapEntry(k.toString(), v.toString()));
  }

  static Future<void> savePasswords(Map<String, String> pw) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPasswords, jsonEncode(pw));
  }

  // --- Reports ---
  static Future<List<IncidentReport>> loadReports() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kReports);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List)
        .map((e) => IncidentReport.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  static Future<void> saveReports(List<IncidentReport> reports) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _kReports, jsonEncode(reports.map((e) => e.toJson()).toList()));
  }

  static Future<Map<String, String>> loadReportOwners() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kReportOwners);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map)
        .map((k, v) => MapEntry(k.toString(), v.toString()));
  }

  static Future<void> saveReportOwners(Map<String, String> owners) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kReportOwners, jsonEncode(owners));
  }

  static Future<List<ReportEvent>> loadReportHistory(String reportId) async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kHistory);
    if (raw == null) return [];
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final entries = (map[reportId] as List?) ?? const [];
    return entries
        .map((e) => ReportEvent.fromSupabase(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> appendReportHistory(
      String reportId, Map<String, dynamic> event) async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kHistory);
    final map = raw == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final list = List<dynamic>.from((map[reportId] as List?) ?? const []);
    list.add(event);
    map[reportId] = list;
    await p.setString(_kHistory, jsonEncode(map));
  }

  // --- Broadcasts ---
  static Future<List<BroadcastAlert>> loadBroadcasts() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kBroadcasts);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List)
        .map((e) => BroadcastAlert.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  static Future<void> saveBroadcasts(List<BroadcastAlert> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _kBroadcasts, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  // --- Facilities ---
  static Future<List<AdminFacility>> loadFacilities() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kFacilities);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => AdminFacility.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> saveFacilities(List<AdminFacility> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _kFacilities, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  // --- Audit Logs ---
  static Future<List<SystemAuditLog>> loadAuditLogs() async {
    await ensureSeeded();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kAudit);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List)
        .map((e) => SystemAuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  static Future<void> appendAudit({
    required String actorName,
    required String actorRole,
    required String action,
    required String target,
    String details = '',
  }) async {
    final logs = await loadAuditLogs();
    logs.insert(
      0,
      SystemAuditLog(
        id: newId('aud'),
        actorName: actorName,
        actorRole: actorRole,
        action: action,
        target: target,
        details: details,
        createdAt: DateTime.now(),
      ),
    );
    if (logs.length > 200) logs.removeRange(200, logs.length);
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAudit, jsonEncode(logs.map((e) => e.toJson()).toList()));
  }
}
