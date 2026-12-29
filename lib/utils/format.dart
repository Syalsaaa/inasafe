import 'package:flutter/material.dart';

String timeAgo(DateTime? dt) {
  if (dt == null) return '';
  final d = DateTime.now().toUtc().difference(dt.toUtc());
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} menit lalu';
  if (d.inHours < 24) return '${d.inHours} jam lalu';
  return '${d.inDays} hari lalu';
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Color magnitudeColor(double m) {
  // Dipakai sebagai latar teks putih: dipilih agar kontras cukup.
  if (m < 4) return const Color(0xFF2E7D32);
  if (m < 5) return const Color(0xFFB26A00);
  if (m < 6) return const Color(0xFFD84315);
  return const Color(0xFFC62828);
}

String fmtDateTime(DateTime? d) {
  if (d == null) return '-';
  final l = d.toLocal();
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(l.day)}/${p(l.month)}/${l.year} ${p(l.hour)}:${p(l.minute)}';
}
