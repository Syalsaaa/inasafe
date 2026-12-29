import 'package:flutter/foundation.dart';
import '../models/admin_models.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'backend.dart';
import 'local_db_service.dart';

/// Layanan terpusat untuk Panel Admin 5 Tab (Statistik KPI, Database Pengguna &
/// Admin, Siaran Peringatan Dini, Fasilitas Darurat, dan Log Audit Sistem).
class AdminService {
  static final ValueNotifier<int> version = ValueNotifier<int>(0);
  static final ValueNotifier<int> broadcastVersion = ValueNotifier<int>(0);

  static Future<AdminDashboardStats> getStats() async {
    if (Backend.isRestApi) {
      final res = await ApiClient.get('/api/admin/stats') as Map<String, dynamic>;
      final rawTypes = (res['byDisasterType'] as Map?) ?? const {};
      return AdminDashboardStats(
        totalUsers: (res['users'] as num?)?.toInt() ?? 0,
        totalAdmins: (res['admins'] as num?)?.toInt() ?? 0,
        pendingReports: (res['pending'] as num?)?.toInt() ?? 0,
        verifiedReports: (res['verified'] as num?)?.toInt() ?? 0,
        rejectedReports: (res['rejected'] as num?)?.toInt() ?? 0,
        activeBroadcasts: (res['activeBroadcasts'] as num?)?.toInt() ?? 0,
        verifiedFacilities: (res['facilities'] as num?)?.toInt() ?? 0,
        avgConfidence: (res['avgConfidence'] as num?)?.toInt() ?? 0,
        byDisasterType: rawTypes.map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
        ),
      );
    }

    if (Backend.isSupabase) {
      try {
        final row = await Backend.client
            .from('v_admin_dashboard_stats')
            .select()
            .maybeSingle();
        if (row != null) {
          return AdminDashboardStats(
            totalUsers: (row['total_users'] as num?)?.toInt() ?? 0,
            totalAdmins: (row['total_admins'] as num?)?.toInt() ?? 0,
            pendingReports: (row['reports_pending'] as num?)?.toInt() ?? 0,
            verifiedReports: (row['reports_verified'] as num?)?.toInt() ?? 0,
            rejectedReports: (row['reports_rejected'] as num?)?.toInt() ?? 0,
            activeBroadcasts: (row['active_broadcasts'] as num?)?.toInt() ?? 0,
            verifiedFacilities:
                (row['verified_facilities'] as num?)?.toInt() ?? 0,
            avgConfidence: (row['avg_confidence'] as num?)?.toInt() ?? 0,
          );
        }
      } catch (_) {}
    }

    // LocalDb mode (juga fallback aman bila view Supabase belum dibuat)
    final users = await LocalDbService.loadUsers();
    final reports = await LocalDbService.loadReports();
    final broadcasts = await LocalDbService.loadBroadcasts();
    final facilities = await LocalDbService.loadFacilities();

    final byType = <String, int>{};
    var confSum = 0;
    for (final r in reports) {
      byType[r.type.label] = (byType[r.type.label] ?? 0) + 1;
      confSum += r.effectiveConfidence;
    }

    return AdminDashboardStats(
      totalUsers: users.length,
      totalAdmins: users.where((u) => u.role.isStaff).length,
      pendingReports:
          reports.where((r) => r.status == ReportStatus.menunggu).length,
      verifiedReports:
          reports.where((r) => r.status == ReportStatus.terverifikasi).length,
      rejectedReports:
          reports.where((r) => r.status == ReportStatus.ditolak).length,
      activeBroadcasts: broadcasts.where((b) => b.active).length,
      verifiedFacilities: facilities.where((f) => f.verified).length,
      avgConfidence: reports.isEmpty ? 0 : (confSum / reports.length).round(),
      byDisasterType: byType,
    );
  }

  // ---------------- USERS & ADMINS ----------------
  static Future<List<ManagedUser>> listUsers() async {
    if (Backend.isRestApi) {
      final rows = await ApiClient.get('/api/admin/users') as List;
      return rows
          .map((e) => ManagedUser.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (Backend.isSupabase) {
      final rows = await Backend.client
          .from('users')
          .select('id, full_name, email, phone, role, status, trust_score, agency, assigned_region, created_at')
          .order('created_at', ascending: false);
      return (rows as List)
          .map((e) => ManagedUser.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return LocalDbService.loadUsers();
  }

  static Future<void> createUser({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
    required UserRole role,
    String agency = '',
    String assignedRegion = 'Nasional',
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (Backend.isRestApi) {
      await ApiClient.post('/api/admin/users', {
        'full_name': fullName.trim(),
        'email': cleanEmail,
        'password': password,
        'phone': phone.trim(),
        'role': role.code,
        'agency': agency.trim(),
        'assigned_region': assignedRegion.trim(),
      });
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      throw Exception(
          'Di mode Supabase, buat akun lewat menu Daftar lalu ubah role di tab Pengguna.');
    }

    final users = await LocalDbService.loadUsers();
    if (users.any((u) => u.email.toLowerCase() == cleanEmail)) {
      throw Exception('Email sudah terdaftar');
    }
    final created = ManagedUser(
      id: LocalDbService.newId('u'),
      fullName: fullName.trim(),
      email: cleanEmail,
      phone: phone.trim(),
      role: role,
      status: 'aktif',
      trustScore: role.isStaff ? 95 : 55,
      agency: agency.trim(),
      assignedRegion: assignedRegion.trim().isEmpty ? 'Nasional' : assignedRegion.trim(),
      createdAt: DateTime.now(),
    );
    users.insert(0, created);
    final pw = await LocalDbService.loadPasswords();
    pw[cleanEmail] = password;
    await LocalDbService.saveUsers(users);
    await LocalDbService.savePasswords(pw);
    final actor = authNotifier.value;
    await LocalDbService.appendAudit(
      actorName: actor?.name ?? 'Admin',
      actorRole: actor?.role.code ?? 'admin',
      action: 'create_user',
      target: cleanEmail,
      details: 'Tambah akun baru (${role.label})',
    );
    version.value++;
  }

  static Future<void> updateUser(
    String userId, {
    UserRole? role,
    String? status,
    int? trustScore,
  }) async {
    if (Backend.isRestApi) {
      await ApiClient.patch('/api/admin/users/$userId', {
        if (role != null) 'role': role.code,
        if (status != null) 'status': status,
        if (trustScore != null) 'trust_score': trustScore,
      });
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client.from('users').update({
        if (role != null) 'role': role.code,
        if (status != null) 'status': status,
        if (trustScore != null) 'trust_score': trustScore,
      }).eq('id', userId);
      version.value++;
      return;
    }

    final users = await LocalDbService.loadUsers();
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    final old = users[idx];
    users[idx] = old.copyWith(
      role: role,
      status: status,
      trustScore: trustScore,
    );
    await LocalDbService.saveUsers(users);
    final actor = authNotifier.value;
    await LocalDbService.appendAudit(
      actorName: actor?.name ?? 'Admin',
      actorRole: actor?.role.code ?? 'admin',
      action: 'update_user',
      target: old.email,
      details:
          'Role=${(role ?? old.role).label}, Status=${status ?? old.status}, Trust=${trustScore ?? old.trustScore}',
    );
    version.value++;
  }

  static Future<void> deleteUser(String userId) async {
    if (Backend.isRestApi) {
      await ApiClient.delete('/api/admin/users/$userId');
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      throw Exception('Hapus akun di Supabase dilakukan dari Dashboard Auth.');
    }
    final users = await LocalDbService.loadUsers();
    final target = users.where((u) => u.id == userId).toList();
    users.removeWhere((u) => u.id == userId);
    await LocalDbService.saveUsers(users);
    final actor = authNotifier.value;
    await LocalDbService.appendAudit(
      actorName: actor?.name ?? 'Admin',
      actorRole: actor?.role.code ?? 'admin',
      action: 'delete_user',
      target: target.isNotEmpty ? target.first.email : userId,
      details: 'Akun dihapus dari database',
    );
    version.value++;
  }

  // ---------------- BROADCAST ALERTS ----------------
  static Future<List<BroadcastAlert>> listBroadcasts(
      {bool activeOnly = false}) async {
    List<BroadcastAlert> list;
    if (Backend.isRestApi) {
      final path = activeOnly ? '/api/alerts' : '/api/alerts?all=1';
      final rows = await ApiClient.get(path) as List;
      list = rows
          .map((e) =>
              BroadcastAlert.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else if (Backend.isSupabase) {
      try {
        final q = Backend.client.from('broadcast_alerts').select();
        final rows = activeOnly
            ? await q.eq('active', true).order('created_at', ascending: false)
            : await q.order('created_at', ascending: false);
        list = (rows as List)
            .map((e) =>
                BroadcastAlert.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        list = const [];
      }
    } else {
      list = await LocalDbService.loadBroadcasts();
    }
    return activeOnly ? list.where((b) => b.active).toList() : list;
  }

  static Future<void> createBroadcast({
    required String title,
    required String message,
    required String severity,
    required String regionName,
    String disasterType = 'umum',
  }) async {
    final actor = authNotifier.value;
    if (Backend.isRestApi) {
      await ApiClient.post('/api/alerts', {
        'title': title.trim(),
        'message': message.trim(),
        'severity': severity,
        'region_name': regionName.trim().isEmpty ? 'Semua Wilayah' : regionName.trim(),
        'disaster_type': disasterType,
      });
      broadcastVersion.value++;
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client.from('broadcast_alerts').insert({
        'title': title.trim(),
        'message': message.trim(),
        'severity': severity,
        'region_name': regionName.trim().isEmpty ? 'Semua Wilayah' : regionName.trim(),
        'disaster_type': disasterType,
        'created_by': actor?.id,
        'created_by_name': actor?.name ?? 'Admin',
      });
      broadcastVersion.value++;
      version.value++;
      return;
    }

    final list = await LocalDbService.loadBroadcasts();
    list.insert(
      0,
      BroadcastAlert(
        id: LocalDbService.newId('bc'),
        title: title.trim(),
        message: message.trim(),
        severity: severity,
        regionName:
            regionName.trim().isEmpty ? 'Semua Wilayah' : regionName.trim(),
        disasterType: disasterType,
        active: true,
        createdByName: actor?.name ?? 'Admin InaSafe',
        createdAt: DateTime.now(),
      ),
    );
    await LocalDbService.saveBroadcasts(list);
    await LocalDbService.appendAudit(
      actorName: actor?.name ?? 'Admin',
      actorRole: actor?.role.code ?? 'admin',
      action: 'create_broadcast',
      target: title.trim(),
      details: 'Level $severity • $regionName',
    );
    broadcastVersion.value++;
    version.value++;
  }

  static Future<void> toggleBroadcast(String id, bool active) async {
    if (Backend.isRestApi) {
      await ApiClient.patch('/api/alerts/$id', {'active': active});
      broadcastVersion.value++;
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client
          .from('broadcast_alerts')
          .update({'active': active}).eq('id', id);
      broadcastVersion.value++;
      version.value++;
      return;
    }
    final list = await LocalDbService.loadBroadcasts();
    final idx = list.indexWhere((b) => b.id == id);
    if (idx != -1) {
      list[idx] = list[idx].copyWith(active: active);
      await LocalDbService.saveBroadcasts(list);
    }
    broadcastVersion.value++;
    version.value++;
  }

  static Future<void> deleteBroadcast(String id) async {
    if (Backend.isRestApi) {
      await ApiClient.delete('/api/alerts/$id');
      broadcastVersion.value++;
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client.from('broadcast_alerts').delete().eq('id', id);
      broadcastVersion.value++;
      version.value++;
      return;
    }
    final list = await LocalDbService.loadBroadcasts();
    list.removeWhere((b) => b.id == id);
    await LocalDbService.saveBroadcasts(list);
    broadcastVersion.value++;
    version.value++;
  }

  // ---------------- FACILITIES ----------------
  static Future<List<AdminFacility>> listFacilities() async {
    if (Backend.isRestApi) {
      final rows = await ApiClient.get('/api/admin/facilities') as List;
      return rows
          .map((e) =>
              AdminFacility.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (Backend.isSupabase) {
      final rows = await Backend.client
          .from('emergency_facilities')
          .select()
          .order('id', ascending: false);
      return (rows as List)
          .map((e) =>
              AdminFacility.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return LocalDbService.loadFacilities();
  }

  static Future<void> addFacility({
    required String name,
    required String type,
    required String address,
    required String phone,
    required double lat,
    required double lng,
  }) async {
    if (Backend.isRestApi) {
      await ApiClient.post('/api/admin/facilities', {
        'name': name.trim(),
        'type': type,
        'address': address.trim(),
        'phone': phone.trim(),
        'lat': lat,
        'lng': lng,
      });
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client.from('emergency_facilities').insert({
        'name': name.trim(),
        'type': type,
        'address': address.trim(),
        'phone': phone.trim(),
        'lat': lat,
        'lng': lng,
        'verified': true,
        'source': 'Admin InaSafe',
      });
      version.value++;
      return;
    }
    final list = await LocalDbService.loadFacilities();
    list.insert(
      0,
      AdminFacility(
        id: LocalDbService.newId('fac'),
        name: name.trim(),
        type: type,
        address: address.trim(),
        phone: phone.trim(),
        lat: lat,
        lng: lng,
      ),
    );
    await LocalDbService.saveFacilities(list);
    final actor = authNotifier.value;
    await LocalDbService.appendAudit(
      actorName: actor?.name ?? 'Admin',
      actorRole: actor?.role.code ?? 'admin',
      action: 'add_facility',
      target: name.trim(),
      details: '$type • $address',
    );
    version.value++;
  }

  static Future<void> deleteFacility(String id) async {
    if (Backend.isRestApi) {
      await ApiClient.delete('/api/admin/facilities/$id');
      version.value++;
      return;
    }
    if (Backend.isSupabase) {
      await Backend.client.from('emergency_facilities').delete().eq('id', id);
      version.value++;
      return;
    }
    final list = await LocalDbService.loadFacilities();
    list.removeWhere((f) => f.id == id);
    await LocalDbService.saveFacilities(list);
    version.value++;
  }

  // ---------------- AUDIT LOGS ----------------
  static Future<List<SystemAuditLog>> listAuditLogs() async {
    if (Backend.isRestApi) {
      final rows = await ApiClient.get('/api/admin/audit-logs') as List;
      return rows
          .map((e) =>
              SystemAuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (Backend.isSupabase) {
      try {
        final rows = await Backend.client
            .from('system_audit_logs')
            .select()
            .order('created_at', ascending: false)
            .limit(100);
        return (rows as List)
            .map((e) =>
                SystemAuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        return const [];
      }
    }
    return LocalDbService.loadAuditLogs();
  }
}
