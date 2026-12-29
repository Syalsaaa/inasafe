import 'dart:convert';

/// Satu rencana siaga keluarga yang tersimpan di HP.
class FamilyPlan {
  /// Isian rencana: kunci -> [label, petunjuk]. Urutan dipakai di form & pesan.
  static const fields = <String, List<String>>{
    'meet_near': ['Titik kumpul dekat rumah', 'Mis. lapangan RT / halaman masjid'],
    'meet_far': ['Titik kumpul di luar lingkungan', 'Bila area sekitar tidak aman'],
    'route': ['Jalur evakuasi dari rumah', 'Rute ke tempat yang lebih tinggi / aman'],
    'outside_contact': ['Kontak di luar kota', 'Nama dan nomor kerabat sebagai pusat kabar'],
    'special': ['Anggota yang butuh bantuan khusus', 'Lansia, balita, penyandang disabilitas'],
    'meds': ['Obat dan dokumen penting', 'Lokasi penyimpanan obat, KK, KTP, dll.'],
    'duties': ['Pembagian tugas saat darurat', 'Mis. Ayah: matikan listrik & gas; Ibu: bawa tas siaga'],
  };

  /// Langkah-langkah pengisian (dipakai editor): judul, penjelasan, kunci isian.
  static const steps = <(String, String, List<String>)>[
    ('Tempat berkumpul', 'Tentukan di mana keluarga bertemu bila terpisah.', ['meet_near', 'meet_far']),
    ('Jalur evakuasi', 'Rute keluar rumah menuju tempat yang lebih aman.', ['route']),
    ('Kontak & bantuan', 'Siapa yang dihubungi dan siapa yang perlu dibantu.', ['outside_contact', 'special']),
    ('Perlengkapan & tugas', 'Obat, dokumen penting, dan pembagian peran.', ['meds', 'duties']),
  ];

  double get progress => filled / fields.length;

  final String id;
  final String title;
  final DateTime updatedAt;
  final Map<String, String> values;

  const FamilyPlan({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.values,
  });

  int get filled => fields.keys.where((k) => (values[k] ?? '').isNotEmpty).length;

  FamilyPlan copyWith(
          {String? title, DateTime? updatedAt, Map<String, String>? values}) =>
      FamilyPlan(
        id: id,
        title: title ?? this.title,
        updatedAt: updatedAt ?? this.updatedAt,
        values: values ?? this.values,
      );

  /// Teks yang dikirim ke keluarga (SMS / aplikasi lain / salin).
  String toShareText() {
    final b = StringBuffer('RENCANA SIAGA BENCANA KELUARGA\n');
    if (title.trim().isNotEmpty) b.writeln(title.trim());
    for (final e in fields.entries) {
      final v = values[e.key] ?? '';
      if (v.isNotEmpty) b.writeln('- ${e.value[0]}: $v');
    }
    b.write('Dikirim lewat InaSafe.');
    return b.toString();
  }

  /// Peta untuk disimpan di kolom jsonb `family_plans.data` (sinkronisasi opsional).
  Map<String, dynamic> toCloud() => {'values': values, 'updatedAt': updatedAt.toIso8601String()};

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'values': values,
      };

  factory FamilyPlan.fromJson(Map<String, dynamic> j) => FamilyPlan(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? 'Rencana Keluarga') as String,
        updatedAt:
            DateTime.tryParse((j['updatedAt'] ?? '') as String) ?? DateTime.now(),
        values: ((j['values'] ?? const {}) as Map)
            .map((k, v) => MapEntry(k.toString(), v.toString())),
      );

  static String encodeList(List<FamilyPlan> l) =>
      jsonEncode(l.map((e) => e.toJson()).toList());

  static List<FamilyPlan> decodeList(String raw) => (jsonDecode(raw) as List)
      .map((e) => FamilyPlan.fromJson(e as Map<String, dynamic>))
      .toList();
}
