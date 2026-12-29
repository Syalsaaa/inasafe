import '../models/family_plan.dart';
import 'backend.dart';

/// Sinkronisasi OPSIONAL rencana keluarga ke tabel `family_plans` (RLS: hanya
/// pemilik; admin tidak punya akses). Tidak pernah berjalan otomatis: hanya
/// saat pengguna menekan tombol cadangkan / pulihkan.
class FamilyCloud {
  static bool get available =>
      Backend.isSupabase && Backend.client.auth.currentUser != null;

  static const _t = 'family_plans';

  static Future<void> push(FamilyPlan p) async {
    final uid = Backend.client.auth.currentUser?.id;
    if (uid == null) throw Exception('Belum login');
    await Backend.client.from(_t).upsert({
      'user_id': uid,
      'local_id': p.id,
      'title': p.title,
      'data': p.toCloud(),
    });
  }

  static Future<List<FamilyPlan>> pull() async {
    final rows = await Backend.client.from(_t).select();
    return (rows as List).map((r) {
      final d = Map<String, dynamic>.from(r['data'] as Map);
      return FamilyPlan(
        id: r['local_id'].toString(),
        title: r['title'].toString(),
        updatedAt: DateTime.tryParse((d['updatedAt'] ?? '') as String) ?? DateTime.now(),
        values: ((d['values'] ?? const {}) as Map)
            .map((k, v) => MapEntry(k.toString(), v.toString())),
      );
    }).toList();
  }

  static Future<void> delete(String localId) async {
    final uid = Backend.client.auth.currentUser?.id;
    if (uid == null) return;
    await Backend.client.from(_t).delete().eq('user_id', uid).eq('local_id', localId);
  }
}
