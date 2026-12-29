import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/admin_models.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'backend.dart';
import 'local_db_service.dart';
import 'photo_service.dart';

/// Laporan kejadian terpusat untuk semua 3 mode backend (Supabase, REST API,
/// dan Database Lokal Terintegrasi).
class RemoteReports {
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static const _t = 'emergency_reports';
  static const _publicView = 'public_reports';
  static const photoBucket = 'report-photos';

  static List<IncidentReport> _parseSupabase(dynamic rows) => (rows as List)
      .map((e) =>
          IncidentReport.fromSupabase(Map<String, dynamic>.from(e as Map)))
      .toList();

  static IncidentReport _parseRestRow(Map<String, dynamic> j) {
    final typeName = (j['disaster_type'] ?? 'lainnya').toString();
    final type = DisasterType.values.firstWhere(
      (d) => d.name == typeName,
      orElse: () => DisasterType.lainnya,
    );
    final status = ReportStatus.values.firstWhere(
      (s) => s.name == (j['status'] ?? 'menunggu').toString(),
      orElse: () => ReportStatus.menunggu,
    );
    DateTime? dt(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    return IncidentReport(
      id: (j['id'] ?? '').toString(),
      type: type,
      locationText: (j['location_text'] ?? '').toString(),
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      description: (j['description'] ?? '').toString(),
      time: dt(j['created_at']) ?? DateTime.now(),
      incidentAt: dt(j['incident_at']),
      extraInfo: j['extra_info'] as String?,
      status: status,
      reporterName: j['reporter_name'] as String?,
      reviewerName: j['reviewed_by_name'] as String?,
      reviewedAt: dt(j['reviewed_at']),
      rejectionReason: j['rejection_reason'] as String?,
      photoPaths: ((j['photo_urls'] as List?) ?? const [])
          .map((e) => ApiClient.resolveAssetUrl(e.toString()))
          .toList(),
      confidenceScore: (j['confidence_score'] as num?)?.toInt(),
      corroborationCount: (j['corroboration_count'] as num?)?.toInt() ?? 1,
    );
  }

  static String newId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    final x = List.generate(16, h).join();
    return '${x.substring(0, 8)}-${x.substring(8, 12)}-${x.substring(12, 16)}-'
        '${x.substring(16, 20)}-${x.substring(20)}';
  }

  static Future<String> submit(IncidentReport r,
      {List<Uint8List> photos = const []}) async {
    if (Backend.isSupabase) {
      final uid = Backend.client.auth.currentUser?.id;
      if (uid == null) throw Exception('Belum login');
      final id = newId();
      final uploaded = <String>[];
      try {
        for (var i = 0; i < photos.length && i < 3; i++) {
          final path = '$uid/$id/${i + 1}.jpg';
          await Backend.client.storage.from(photoBucket).uploadBinary(
                path,
                photos[i],
                fileOptions: const FileOptions(
                    contentType: 'image/jpeg', upsert: false),
              );
          uploaded.add(path);
        }
        await Backend.client.from(_t).insert({
          'id': id,
          'user_id': uid,
          'disaster_type_id': r.type.index + 1,
          'location_text': r.locationText,
          'lat': r.lat,
          'lng': r.lng,
          'description': r.description,
          'incident_at': r.occurredAt.toUtc().toIso8601String(),
          if (r.extraInfo != null && r.extraInfo!.trim().isNotEmpty)
            'extra_info': r.extraInfo!.trim(),
          'photo_urls': uploaded,
        });
      } catch (_) {
        if (uploaded.isNotEmpty) {
          try {
            await Backend.client.storage.from(photoBucket).remove(uploaded);
          } catch (_) {}
        }
        rethrow;
      }
      version.value++;
      return id;
    }

    if (Backend.isRestApi) {
      final encodedPhotos = [
        for (final bytes in photos.take(3))
          'data:image/jpeg;base64,${base64Encode(bytes)}',
      ];
      final res = await ApiClient.post('/api/reports', {
        'disaster_type': r.type.name,
        'location_text': r.locationText,
        'lat': r.lat,
        'lng': r.lng,
        'description': r.description,
        'incident_at': r.occurredAt.toUtc().toIso8601String(),
        if (r.extraInfo != null && r.extraInfo!.trim().isNotEmpty)
          'extra_info': r.extraInfo!.trim(),
        if (encodedPhotos.isNotEmpty) 'photos_base64': encodedPhotos,
      }) as Map<String, dynamic>;
      version.value++;
      return res['id'].toString();
    }

    // LocalDb mode
    final user = authNotifier.value;
    if (user == null) throw Exception('Belum login');
    final id = newId();
    final savedPhotos = await PhotoService.saveLocal(id, photos);

    // Hitung skor kepercayaan & clustering laporan sekitar
    final existing = await LocalDbService.loadReports();
    var nearby = 0;
    if (r.lat != null && r.lng != null) {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 60));
      for (final o in existing) {
        if (o.type == r.type &&
            o.status != ReportStatus.ditolak &&
            o.time.isAfter(cutoff) &&
            o.lat != null &&
            o.lng != null &&
            (o.lat! - r.lat!).abs() <= 0.02 &&
            (o.lng! - r.lng!).abs() <= 0.02) {
          nearby++;
        }
      }
    }
    final corroboration = 1 + nearby;
    var score = 25 + (user.trustScore * 0.25).round();
    if (r.lat != null && r.lng != null) score += 20;
    if (savedPhotos.isNotEmpty) score += 15;
    if (r.description.trim().length >= 20) score += 10;
    if (corroboration >= 2) score += 10;
    score = score.clamp(0, 100);

    final created = IncidentReport(
      id: id,
      type: r.type,
      locationText: r.locationText,
      lat: r.lat,
      lng: r.lng,
      description: r.description,
      time: DateTime.now(),
      incidentAt: r.occurredAt,
      extraInfo: r.extraInfo,
      status: ReportStatus.menunggu,
      reporterName: user.name.isEmpty ? user.email : user.name,
      photoPaths: savedPhotos,
      confidenceScore: score,
      corroborationCount: corroboration,
    );
    existing.insert(0, created);
    await LocalDbService.saveReports(existing);

    final owners = await LocalDbService.loadReportOwners();
    owners[id] = user.id;
    await LocalDbService.saveReportOwners(owners);

    await LocalDbService.appendReportHistory(id, {
      'action': 'submitted',
      'actor_name': created.reporterName,
      'actor_role': user.role.code,
      'to_status': 'menunggu',
      'created_at': DateTime.now().toIso8601String(),
    });

    version.value++;
    return id;
  }

  static Future<List<IncidentReport>> mine() async {
    if (Backend.isSupabase) {
      final uid = Backend.client.auth.currentUser?.id;
      if (uid == null) return [];
      final rows = await Backend.client
          .from(_t)
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false);
      return _parseSupabase(rows);
    }
    if (Backend.isRestApi) {
      final rows = await ApiClient.get('/api/reports/mine') as List;
      return rows
          .map((e) => _parseRestRow(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final user = authNotifier.value;
    if (user == null) return [];
    final all = await LocalDbService.loadReports();
    final owners = await LocalDbService.loadReportOwners();
    return all.where((r) => owners[r.id] == user.id).toList();
  }

  static Future<List<IncidentReport>> verified() async {
    if (Backend.isSupabase) {
      final rows = await Backend.client
          .from(_publicView)
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      return _parseSupabase(rows);
    }
    if (Backend.isRestApi) {
      final rows = await ApiClient.get('/api/reports/public') as List;
      return rows
          .map((e) => _parseRestRow(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final all = await LocalDbService.loadReports();
    return all.where((r) => r.status == ReportStatus.terverifikasi).toList();
  }

  static Future<List<IncidentReport>> byStatus(ReportStatus s) async {
    if (Backend.isSupabase) {
      final rows = await Backend.client
          .from(_t)
          .select()
          .eq('status', s.name)
          .order('created_at', ascending: false);
      return _parseSupabase(rows);
    }
    if (Backend.isRestApi) {
      final rows =
          await ApiClient.get('/api/reports/admin?status=${s.name}') as List;
      return rows
          .map((e) => _parseRestRow(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final all = await LocalDbService.loadReports();
    return all.where((r) => r.status == s).toList();
  }

  static Future<void> setStatus(String id, ReportStatus s,
      {String? reason}) async {
    if (Backend.isSupabase) {
      await Backend.client.from(_t).update({
        'status': s.name,
        if (s == ReportStatus.ditolak) 'rejection_reason': reason?.trim(),
      }).eq('id', id);
      version.value++;
      return;
    }
    if (Backend.isRestApi) {
      await ApiClient.patch('/api/reports/$id/status', {
        'status': s.name,
        if (s == ReportStatus.ditolak) 'rejection_reason': reason?.trim(),
      });
      version.value++;
      return;
    }

    // LocalDb mode
    final admin = authNotifier.value;
    if (admin == null || !admin.isAdmin) {
      throw Exception('Akses khusus admin');
    }
    if (s == ReportStatus.ditolak &&
        (reason == null || reason.trim().length < 5)) {
      throw Exception('Alasan penolakan minimal 5 karakter');
    }
    final all = await LocalDbService.loadReports();
    final idx = all.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final old = all[idx];
    final updated = IncidentReport(
      id: old.id,
      type: old.type,
      locationText: old.locationText,
      lat: old.lat,
      lng: old.lng,
      description: old.description,
      time: old.time,
      incidentAt: old.incidentAt,
      extraInfo: old.extraInfo,
      status: s,
      reporterName: old.reporterName,
      reviewerName: admin.name.isEmpty ? admin.email : admin.name,
      reviewedAt: DateTime.now(),
      rejectionReason: s == ReportStatus.ditolak ? reason?.trim() : null,
      photoPaths: old.photoPaths,
      isLiveCapture: old.isLiveCapture,
      confidenceScore: old.confidenceScore,
      corroborationCount: old.corroborationCount,
    );
    all[idx] = updated;
    await LocalDbService.saveReports(all);

    final action = switch (s) {
      ReportStatus.terverifikasi => 'verified',
      ReportStatus.ditolak => 'rejected',
      ReportStatus.menunggu => 'reopened',
    };
    await LocalDbService.appendReportHistory(id, {
      'action': action,
      'actor_name': updated.reviewerName,
      'actor_role': 'admin',
      'from_status': old.status.name,
      'to_status': s.name,
      if (reason != null && reason.trim().isNotEmpty) 'note': reason.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
    await LocalDbService.appendAudit(
      actorName: updated.reviewerName ?? 'Admin',
      actorRole: admin.role.code,
      action: 'report_${s.name}',
      target: '#${old.shortId}',
      details: reason?.trim() ?? '${old.type.label} - ${old.locationText}',
    );
    version.value++;
  }

  static Future<List<ReportEvent>> history(String reportId) async {
    if (Backend.isSupabase) {
      final rows = await Backend.client
          .from('report_history')
          .select()
          .eq('report_id', reportId)
          .order('created_at', ascending: true);
      return (rows as List)
          .map((e) =>
              ReportEvent.fromSupabase(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (Backend.isRestApi) {
      final rows =
          await ApiClient.get('/api/reports/$reportId/history') as List;
      return rows
          .map((e) =>
              ReportEvent.fromSupabase(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return LocalDbService.loadReportHistory(reportId);
  }

  static Future<void> delete(String id,
      {List<String> photoPaths = const []}) async {
    if (Backend.isSupabase) {
      await Backend.client.from(_t).delete().eq('id', id);
      if (photoPaths.isNotEmpty) {
        try {
          await Backend.client.storage.from(photoBucket).remove(photoPaths);
        } catch (_) {}
      }
      version.value++;
      return;
    }
    if (Backend.isRestApi) {
      await ApiClient.delete('/api/reports/$id');
      version.value++;
      return;
    }
    final all = await LocalDbService.loadReports();
    all.removeWhere((r) => r.id == id);
    await LocalDbService.saveReports(all);
    if (photoPaths.isNotEmpty) {
      await PhotoService.deleteLocal(photoPaths);
    }
    final actor = authNotifier.value;
    if (actor != null) {
      await LocalDbService.appendAudit(
        actorName: actor.name,
        actorRole: actor.role.code,
        action: 'report_deleted',
        target: id,
        details: 'Laporan dihapus',
      );
    }
    version.value++;
  }

  static Future<List<String>> signedUrls(List<String> paths) async {
    if (paths.isEmpty) return [];
    if (Backend.isSupabase) {
      final res = await Backend.client.storage
          .from(photoBucket)
          .createSignedUrls(paths, 3600);
      return res.map((e) => e.signedUrl).toList();
    }
    return paths;
  }
}
