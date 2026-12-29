import 'package:flutter/material.dart';

/// Role pengguna di sistem InaSafe v6.0.
enum UserRole { warga, petugas, admin, superAdmin }

extension UserRoleX on UserRole {
  String get code => switch (this) {
        UserRole.warga => 'warga',
        UserRole.petugas => 'petugas',
        UserRole.admin => 'admin',
        UserRole.superAdmin => 'super_admin',
      };

  String get label => switch (this) {
        UserRole.warga => 'Warga',
        UserRole.petugas => 'Petugas BPBD',
        UserRole.admin => 'Admin',
        UserRole.superAdmin => 'Super Admin',
      };

  Color get color => switch (this) {
        UserRole.warga => const Color(0xFF1565C0),
        UserRole.petugas => const Color(0xFF00838F),
        UserRole.admin => const Color(0xFFD84315),
        UserRole.superAdmin => const Color(0xFF6A1B9A),
      };

  bool get isStaff => this != UserRole.warga;
  bool get isAdminLevel =>
      this == UserRole.admin || this == UserRole.superAdmin;

  static UserRole parse(String? raw) => switch ((raw ?? '').toLowerCase()) {
        'super_admin' || 'superadmin' => UserRole.superAdmin,
        'admin' => UserRole.admin,
        'petugas' => UserRole.petugas,
        _ => UserRole.warga,
      };
}

/// Data pengguna & admin yang dikelola di Database Admin.
class ManagedUser {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final UserRole role;
  final String status; // 'aktif' | 'suspend'
  final int trustScore;
  final String agency;
  final String assignedRegion;
  final DateTime createdAt;

  const ManagedUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone = '',
    required this.role,
    this.status = 'aktif',
    this.trustScore = 50,
    this.agency = '',
    this.assignedRegion = 'Nasional',
    required this.createdAt,
  });

  bool get isActive => status == 'aktif';

  ManagedUser copyWith({
    String? fullName,
    String? phone,
    UserRole? role,
    String? status,
    int? trustScore,
    String? agency,
    String? assignedRegion,
  }) =>
      ManagedUser(
        id: id,
        fullName: fullName ?? this.fullName,
        email: email,
        phone: phone ?? this.phone,
        role: role ?? this.role,
        status: status ?? this.status,
        trustScore: trustScore ?? this.trustScore,
        agency: agency ?? this.agency,
        assignedRegion: assignedRegion ?? this.assignedRegion,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'email': email,
        'phone': phone,
        'role': role.code,
        'status': status,
        'trust_score': trustScore,
        'agency': agency,
        'assigned_region': assignedRegion,
        'created_at': createdAt.toIso8601String(),
      };

  factory ManagedUser.fromJson(Map<String, dynamic> j) => ManagedUser(
        id: (j['id'] ?? '').toString(),
        fullName: (j['full_name'] ?? j['name'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        role: UserRoleX.parse(j['role']?.toString()),
        status: (j['status'] ?? 'aktif').toString(),
        trustScore: ((j['trust_score'] as num?)?.toInt() ?? 50).clamp(0, 100),
        agency: (j['agency'] ?? '').toString(),
        assignedRegion: (j['assigned_region'] ?? 'Nasional').toString(),
        createdAt:
            DateTime.tryParse((j['created_at'] ?? '').toString())?.toLocal() ??
                DateTime.now(),
      );
}

/// Peringatan dini resmi yang disiarkan Admin ke seluruh pengguna.
class BroadcastAlert {
  final String id;
  final String title;
  final String message;
  final String severity; // info | waspada | siaga | awas
  final String regionName;
  final String disasterType;
  final bool active;
  final String createdByName;
  final DateTime createdAt;

  const BroadcastAlert({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.regionName,
    this.disasterType = 'umum',
    this.active = true,
    this.createdByName = 'Admin InaSafe',
    required this.createdAt,
  });

  Color get color => switch (severity) {
        'awas' => const Color(0xFFB71C1C),
        'siaga' => const Color(0xFFE65100),
        'waspada' => const Color(0xFFF57F17),
        _ => const Color(0xFF1565C0),
      };

  String get severityLabel => switch (severity) {
        'awas' => 'AWAS',
        'siaga' => 'SIAGA',
        'waspada' => 'WASPADA',
        _ => 'INFO',
      };

  BroadcastAlert copyWith({bool? active}) => BroadcastAlert(
        id: id,
        title: title,
        message: message,
        severity: severity,
        regionName: regionName,
        disasterType: disasterType,
        active: active ?? this.active,
        createdByName: createdByName,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'message': message,
        'severity': severity,
        'region_name': regionName,
        'disaster_type': disasterType,
        'active': active,
        'created_by_name': createdByName,
        'created_at': createdAt.toIso8601String(),
      };

  factory BroadcastAlert.fromJson(Map<String, dynamic> j) => BroadcastAlert(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        message: (j['message'] ?? '').toString(),
        severity: (j['severity'] ?? 'waspada').toString(),
        regionName: (j['region_name'] ?? 'Semua Wilayah').toString(),
        disasterType: (j['disaster_type'] ?? 'umum').toString(),
        active: j['active'] == true || j['active'] == 1,
        createdByName: (j['created_by_name'] ?? 'Admin InaSafe').toString(),
        createdAt:
            DateTime.tryParse((j['created_at'] ?? '').toString())?.toLocal() ??
                DateTime.now(),
      );
}

/// Fasilitas darurat yang dikelola admin di database.
class AdminFacility {
  final String id;
  final String name;
  final String type; // rumah_sakit | bpbd | damkar | puskesmas | evakuasi
  final String address;
  final String phone;
  final double lat;
  final double lng;
  final bool verified;

  const AdminFacility({
    required this.id,
    required this.name,
    required this.type,
    required this.address,
    this.phone = '',
    required this.lat,
    required this.lng,
    this.verified = true,
  });

  String get typeLabel => switch (type) {
        'rumah_sakit' => 'Rumah Sakit',
        'bpbd' => 'BPBD',
        'damkar' => 'Damkar',
        'puskesmas' => 'Puskesmas',
        'evakuasi' => 'Pos Evakuasi',
        _ => type,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'address': address,
        'phone': phone,
        'lat': lat,
        'lng': lng,
        'verified': verified,
      };

  factory AdminFacility.fromJson(Map<String, dynamic> j) => AdminFacility(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? 'rumah_sakit').toString(),
        address: (j['address'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        lat: (j['lat'] as num?)?.toDouble() ?? 0.0,
        lng: (j['lng'] as num?)?.toDouble() ?? 0.0,
        verified: j['verified'] == true || j['verified'] == 1,
      );
}

/// Log audit aktivitas sistem & admin.
class SystemAuditLog {
  final String id;
  final String actorName;
  final String actorRole;
  final String action;
  final String target;
  final String details;
  final DateTime createdAt;

  const SystemAuditLog({
    required this.id,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.target,
    this.details = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'actor_name': actorName,
        'actor_role': actorRole,
        'action': action,
        'target': target,
        'details': details,
        'created_at': createdAt.toIso8601String(),
      };

  factory SystemAuditLog.fromJson(Map<String, dynamic> j) => SystemAuditLog(
        id: (j['id'] ?? '').toString(),
        actorName: (j['actor_name'] ?? 'Sistem').toString(),
        actorRole: (j['actor_role'] ?? 'system').toString(),
        action: (j['action'] ?? '').toString(),
        target: (j['target'] ?? j['target_id'] ?? '').toString(),
        details: (j['details'] ?? '').toString(),
        createdAt:
            DateTime.tryParse((j['created_at'] ?? '').toString())?.toLocal() ??
                DateTime.now(),
      );
}

/// Ringkasan statistik KPI untuk Dashboard Admin.
class AdminDashboardStats {
  final int totalUsers;
  final int totalAdmins;
  final int pendingReports;
  final int verifiedReports;
  final int rejectedReports;
  final int activeBroadcasts;
  final int verifiedFacilities;
  final int avgConfidence;
  final Map<String, int> byDisasterType;

  const AdminDashboardStats({
    required this.totalUsers,
    required this.totalAdmins,
    required this.pendingReports,
    required this.verifiedReports,
    required this.rejectedReports,
    required this.activeBroadcasts,
    required this.verifiedFacilities,
    required this.avgConfidence,
    this.byDisasterType = const {},
  });
}
