import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/admin_models.dart';
import 'api_client.dart';
import 'backend.dart';
import 'local_db_service.dart';

class AppUser {
  final String id;
  final String email;
  final String name;
  final String phone;
  final UserRole role;
  final int trustScore;
  final String agency;

  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.phone = '',
    required this.role,
    this.trustScore = 50,
    this.agency = '',
  });

  /// Admin, Super Admin, atau Petugas BPBD dapat mengakses Panel Admin.
  bool get isAdmin => role.isStaff;
  bool get isSuperAdmin => role == UserRole.superAdmin;
  bool get canManageUsers => role.isAdminLevel;
}

class AuthResult {
  final bool ok;
  final bool needsConfirm;
  final String? message;
  const AuthResult.success()
      : ok = true,
        needsConfirm = false,
        message = null;
  const AuthResult.confirm()
      : ok = false,
        needsConfirm = true,
        message = null;
  const AuthResult.error(this.message)
      : ok = false,
        needsConfirm = false;
}

/// Pengguna yang sedang login (null jika tamu / belum masuk).
final authNotifier = ValueNotifier<AppUser?>(null);

class AuthService {
  static StreamSubscription<AuthState>? _sub;

  static Future<void> init() async {
    if (Backend.isSupabase) {
      await _refreshSupabaseUser();
      _sub ??= Backend.client.auth.onAuthStateChange.listen((_) {
        _refreshSupabaseUser();
      });
      return;
    }
    if (Backend.isRestApi) {
      await ApiClient.init();
      if (ApiClient.token != null) {
        await _refreshRestUser();
      }
      return;
    }
    // Mode Database Lokal Terintegrasi
    await LocalDbService.ensureSeeded();
    final uid = await LocalDbService.getSessionUserId();
    if (uid != null) {
      final users = await LocalDbService.loadUsers();
      final match = users.where((u) => u.id == uid && u.isActive).toList();
      if (match.isNotEmpty) {
        authNotifier.value = _fromManaged(match.first);
      } else {
        await LocalDbService.setSessionUserId(null);
      }
    }
  }

  static AppUser _fromManaged(ManagedUser u) => AppUser(
        id: u.id,
        email: u.email,
        name: u.fullName,
        phone: u.phone,
        role: u.role,
        trustScore: u.trustScore,
        agency: u.agency,
      );

  static Future<void> _refreshSupabaseUser() async {
    final u = Backend.client.auth.currentUser;
    if (u == null) {
      authNotifier.value = null;
      return;
    }
    var name = (u.userMetadata?['full_name'] ?? '').toString();
    var role = UserRole.warga;
    var trust = 50;
    var phone = '';
    try {
      final row = await Backend.client
          .from('users')
          .select('full_name, role, phone, trust_score')
          .eq('id', u.id)
          .maybeSingle();
      if (row != null) {
        final n = (row['full_name'] ?? '').toString();
        if (n.isNotEmpty) name = n;
        role = UserRoleX.parse(row['role']?.toString());
        trust = (row['trust_score'] as num?)?.toInt() ?? 50;
        phone = (row['phone'] ?? '').toString();
      }
    } catch (_) {}
    authNotifier.value = AppUser(
      id: u.id,
      email: u.email ?? '',
      name: name,
      phone: phone,
      role: role,
      trustScore: trust,
    );
  }

  static Future<void> _refreshRestUser() async {
    try {
      final res = await ApiClient.get('/api/auth/me');
      if (res is Map<String, dynamic>) {
        final u = ManagedUser.fromJson(res);
        authNotifier.value = _fromManaged(u);
      }
    } catch (_) {
      await ApiClient.setToken(null);
      authNotifier.value = null;
    }
  }

  static Future<AuthResult> signIn(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (Backend.isSupabase) {
      try {
        await Backend.client.auth
            .signInWithPassword(email: cleanEmail, password: password);
        await _refreshSupabaseUser();
        return const AuthResult.success();
      } on AuthException catch (e) {
        return AuthResult.error(e.message);
      } catch (_) {
        return const AuthResult.error('Tidak dapat terhubung ke server.');
      }
    }

    if (Backend.isRestApi) {
      try {
        final res = await ApiClient.post('/api/auth/login', {
          'email': cleanEmail,
          'password': password,
        }) as Map<String, dynamic>;
        await ApiClient.setToken(res['token']?.toString());
        final user = ManagedUser.fromJson(
            Map<String, dynamic>.from(res['user'] as Map));
        authNotifier.value = _fromManaged(user);
        return const AuthResult.success();
      } catch (e) {
        return AuthResult.error(e.toString().replaceFirst('Exception: ', ''));
      }
    }

    // LocalDb mode
    final users = await LocalDbService.loadUsers();
    final passwords = await LocalDbService.loadPasswords();
    final match =
        users.where((u) => u.email.toLowerCase() == cleanEmail).toList();
    if (match.isEmpty || passwords[cleanEmail] != password) {
      return const AuthResult.error('Email atau kata sandi salah.');
    }
    final u = match.first;
    if (!u.isActive) {
      return const AuthResult.error(
          'Akun ini sedang ditangguhkan oleh Admin InaSafe.');
    }
    await LocalDbService.setSessionUserId(u.id);
    authNotifier.value = _fromManaged(u);
    await LocalDbService.appendAudit(
      actorName: u.fullName,
      actorRole: u.role.code,
      action: 'user_login',
      target: u.email,
      details: 'Masuk ke aplikasi InaSafe',
    );
    return const AuthResult.success();
  }

  static Future<AuthResult> signUp(
    String name,
    String email,
    String password, {
    String phone = '',
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();

    if (Backend.isSupabase) {
      try {
        final res = await Backend.client.auth.signUp(
          email: cleanEmail,
          password: password,
          data: {'full_name': cleanName, 'phone': phone.trim()},
        );
        if (res.session == null) return const AuthResult.confirm();
        await _refreshSupabaseUser();
        return const AuthResult.success();
      } on AuthException catch (e) {
        return AuthResult.error(e.message);
      } catch (_) {
        return const AuthResult.error('Tidak dapat terhubung ke server.');
      }
    }

    if (Backend.isRestApi) {
      try {
        final res = await ApiClient.post('/api/auth/register', {
          'full_name': cleanName,
          'email': cleanEmail,
          'password': password,
          'phone': phone.trim(),
        }) as Map<String, dynamic>;
        await ApiClient.setToken(res['token']?.toString());
        final user = ManagedUser.fromJson(
            Map<String, dynamic>.from(res['user'] as Map));
        authNotifier.value = _fromManaged(user);
        return const AuthResult.success();
      } catch (e) {
        return AuthResult.error(e.toString().replaceFirst('Exception: ', ''));
      }
    }

    // LocalDb mode
    final users = await LocalDbService.loadUsers();
    if (users.any((u) => u.email.toLowerCase() == cleanEmail)) {
      return const AuthResult.error('Email sudah terdaftar. Silakan masuk.');
    }
    final newUser = ManagedUser(
      id: LocalDbService.newId('u'),
      fullName: cleanName,
      email: cleanEmail,
      phone: phone.trim(),
      role: UserRole.warga,
      status: 'aktif',
      trustScore: 55,
      createdAt: DateTime.now(),
    );
    users.insert(0, newUser);
    final passwords = await LocalDbService.loadPasswords();
    passwords[cleanEmail] = password;
    await LocalDbService.saveUsers(users);
    await LocalDbService.savePasswords(passwords);
    await LocalDbService.setSessionUserId(newUser.id);
    authNotifier.value = _fromManaged(newUser);
    await LocalDbService.appendAudit(
      actorName: newUser.fullName,
      actorRole: newUser.role.code,
      action: 'user_register',
      target: newUser.email,
      details: 'Pendaftaran akun warga baru',
    );
    return const AuthResult.success();
  }

  static Future<AuthResult> resetPassword(String email) async {
    if (Backend.isSupabase) {
      try {
        await Backend.client.auth.resetPasswordForEmail(email);
        return const AuthResult.success();
      } on AuthException catch (e) {
        return AuthResult.error(e.message);
      } catch (_) {
        return const AuthResult.error('Tidak dapat terhubung ke server.');
      }
    }
    return const AuthResult.error(
        'Pemulihan kata sandi lewat email hanya aktif di mode Supabase Cloud. '
        'Hubungi Admin untuk reset sandi akun lokal/REST API.');
  }

  static Future<void> signOut() async {
    if (Backend.isSupabase) {
      try {
        await Backend.client.auth.signOut();
      } catch (_) {}
    } else if (Backend.isRestApi) {
      await ApiClient.setToken(null);
    } else {
      await LocalDbService.setSessionUserId(null);
    }
    authNotifier.value = null;
  }
}
