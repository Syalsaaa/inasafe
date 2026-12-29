import 'package:flutter_test/flutter_test.dart';
import 'package:inasafe/models/admin_models.dart';
import 'package:inasafe/services/auth_service.dart';
import 'package:inasafe/services/backend.dart';
import 'package:inasafe/services/local_db_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    authNotifier.value = null;
    await Backend.init();
    await LocalDbService.ensureSeeded();
  });

  group('LocalDbService & AuthService (mode lokal)', () {
    test('seed awal memuat akun admin, petugas, dan warga serta data contoh', () async {
      final users = await LocalDbService.loadUsers();
      final emails = users.map((u) => u.email).toSet();
      expect(emails, containsAll(['admin@inasafe.id', 'petugas@inasafe.id', 'warga@inasafe.id']));

      final broadcasts = await LocalDbService.loadBroadcasts();
      final facilities = await LocalDbService.loadFacilities();
      expect(broadcasts, isNotEmpty);
      expect(facilities, isNotEmpty);
    });

    test('login berhasil dengan akun seed dan gagal bila sandi salah', () async {
      final bad = await AuthService.signIn('admin@inasafe.id', 'salah123');
      expect(bad.ok, isFalse);
      expect(authNotifier.value, isNull);

      final ok = await AuthService.signIn('admin@inasafe.id', 'admin123');
      expect(ok.ok, isTrue);
      expect(authNotifier.value, isNotNull);
      expect(authNotifier.value!.role, UserRole.superAdmin);
      expect(authNotifier.value!.isAdmin, isTrue);
    });

    test('register akun baru tersimpan dan menolak email duplikat', () async {
      final r1 = await AuthService.signUp(
        'Mahasiswa Uji',
        'mhs@kampus.ac.id',
        'rahasia123',
        phone: '08123456789',
      );
      expect(r1.ok, isTrue);
      expect(authNotifier.value?.email, 'mhs@kampus.ac.id');
      expect(authNotifier.value?.role, UserRole.warga);

      await AuthService.signOut();
      expect(authNotifier.value, isNull);

      final dup = await AuthService.signUp(
        'Duplikat',
        'mhs@kampus.ac.id',
        'rahasia123',
      );
      expect(dup.ok, isFalse);
      expect(dup.message, contains('terdaftar'));

      final loginBack = await AuthService.signIn('mhs@kampus.ac.id', 'rahasia123');
      expect(loginBack.ok, isTrue);
      expect(authNotifier.value?.name, 'Mahasiswa Uji');
    });
  });
}
