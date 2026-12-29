import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/admin_models.dart';

void main() {
  group('Parsing admin_models.dart terhadap format JSON backend Node.js', () {
    test('ManagedUser.fromJson memetakan seluruh field snake_case backend', () {
      final user = ManagedUser.fromJson({
        'id': 'u-admin-001',
        'full_name': 'Admin Pusdalops',
        'email': 'admin@inasafe.id',
        'phone': '0811-2233-4455',
        'role': 'super_admin',
        'status': 'aktif',
        'trust_score': 100,
        'agency': 'Pusdalops InaSafe Nasional',
        'assigned_region': 'Nasional',
        'created_at': '2026-12-17T07:00:00.000Z',
      });

      expect(user.id, 'u-admin-001');
      expect(user.fullName, 'Admin Pusdalops');
      expect(user.role, UserRole.superAdmin);
      expect(user.role.isStaff, isTrue);
      expect(user.role.isAdminLevel, isTrue);
      expect(user.isActive, isTrue);
      expect(user.trustScore, 100);
      expect(user.agency, 'Pusdalops InaSafe Nasional');
      expect(user.assignedRegion, 'Nasional');
    });

    test('BroadcastAlert.fromJson mendukung boolean dan integer SQLite (1/0)', () {
      final b1 = BroadcastAlert.fromJson({
        'id': 'bc-001',
        'title': 'Waspada Hujan Lebat',
        'message': 'Hindari area rawan genangan.',
        'severity': 'siaga',
        'region_name': 'Pekanbaru',
        'disaster_type': 'banjir',
        'active': 1,
        'created_by_name': 'Admin Pusdalops',
        'created_at': '2026-12-17T07:00:00.000Z',
      });
      final b0 = BroadcastAlert.fromJson({
        'id': 'bc-002',
        'title': 'Selesai',
        'message': 'Kondisi normal.',
        'severity': 'info',
        'region_name': 'Nasional',
        'active': 0,
        'created_at': '2026-12-17T07:00:00.000Z',
      });

      expect(b1.active, isTrue);
      expect(b1.severityLabel, 'SIAGA');
      expect(b0.active, isFalse);
      expect(b0.severityLabel, 'INFO');
    });

    test('AdminFacility.fromJson memetakan koordinat dan status verifikasi', () {
      final fac = AdminFacility.fromJson({
        'id': 'fac-001',
        'name': 'RSUD Arifin Achmad',
        'type': 'rumah_sakit',
        'address': 'Jl. Diponegoro No. 2, Pekanbaru',
        'phone': '0761-21618',
        'lat': 0.5240,
        'lng': 101.4520,
        'verified': 1,
      });

      expect(fac.typeLabel, 'Rumah Sakit');
      expect(fac.lat, closeTo(0.524, 0.0001));
      expect(fac.verified, isTrue);
    });

    test('SystemAuditLog.fromJson memetakan id numerik SQLite dan detail audit', () {
      final log = SystemAuditLog.fromJson({
        'id': 42,
        'actor_name': 'Admin Pusdalops',
        'actor_role': 'super_admin',
        'action': 'report_terverifikasi',
        'target': 'rep-demo-001',
        'details': 'Jl. Sudirman',
        'created_at': '2026-12-17T07:05:00.000Z',
      });

      expect(log.id, '42');
      expect(log.actorName, 'Admin Pusdalops');
      expect(log.action, 'report_terverifikasi');
      expect(log.target, 'rep-demo-001');
    });
  });
}
