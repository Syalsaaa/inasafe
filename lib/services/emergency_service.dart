import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'location_controller.dart';
import 'location_service.dart';
import 'profile_store.dart';
import 'sms_service.dart';

class EmergencyService {
  /// Menampilkan konfirmasi dulu supaya panggilan tidak terkirim tanpa sengaja.
  static Future<void> confirmAndCall(
      BuildContext context, String label, String number) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hubungi $label?'),
        content: Text('Aplikasi akan menelepon $number.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Telepon')),
        ],
      ),
    );
    if (ok != true) return;

    final launched = await launchUrl(Uri(scheme: 'tel', path: number));
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka aplikasi telepon.')),
      );
    }
  }

  /// Berbagi lokasi via SMS setelah pengguna memberi izin & mengonfirmasi.
  /// Jika ada kontak pribadi tersimpan, SMS langsung diarahkan ke kontak itu.
  static Future<void> shareLocation(BuildContext context,
      {String emergencyType = 'Darurat'}) async {
    final profile = await ProfileStore.loadProfile();
    final contacts = await ProfileStore.loadContacts();
    if (!context.mounted) return;

    final nameCtrl = TextEditingController(text: profile.name);
    final noteCtrl = TextEditingController();
    final recipientsText = contacts.isEmpty
        ? 'Kamu akan memilih penerima sendiri di aplikasi pesan. '
            '(Tambahkan kontak darurat di tab Profil agar otomatis terisi.)'
        : 'Penerima: ${contacts.map((c) => c.name).join(', ')}.';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bagikan Lokasi Saya'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$recipientsText\n\nLokasi dikirim lewat SMS dan baru terkirim '
                'setelah kamu menekan kirim. Aplikasi ini tidak mengirim '
                'lokasi ke petugas secara otomatis.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama kamu'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Kondisi singkat'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lanjut')),
        ],
      ),
    );
    if (ok != true) return;

    final pos = await LocationService.getCurrentPosition(maxAge: Duration.zero);
    if (!context.mounted) return;
    if (pos == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Lokasi tidak tersedia. Nyalakan Lokasi HP dan beri izin.')));
      return;
    }

    final name = nameCtrl.text.trim().isEmpty ? '-' : nameCtrl.text.trim();
    final note = noteCtrl.text.trim().isEmpty ? '-' : noteCtrl.text.trim();
    final now = DateTime.now().toString().substring(0, 16);
    final link = 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';
    final area = locationController.place?.full ?? '';
    final full = StringBuffer()
      ..writeln('DARURAT ($emergencyType)')
      ..writeln('Nama: $name')
      ..writeln('Kondisi: $note');
    if (profile.notes.isNotEmpty) {
      full.writeln('Catatan medis: ${profile.notes}');
    }
    full
      ..writeln('Waktu: $now');
    if (area.isNotEmpty) full.writeln('Wilayah: $area');
    full.write('Lokasi: $link');
    // Versi ringkas (lokasi, nama, kondisi) bila pesan lengkap terlalu panjang.
    final shortNote = note.length > 80 ? '${note.substring(0, 80)}...' : note;
    final compact = 'DARURAT ($emergencyType) $name. $shortNote. Lokasi: $link';

    final recipients = contacts
        .map((c) => c.phone.replaceAll(RegExp(r'[^0-9+]'), ''))
        .where((n) => n.isNotEmpty)
        .join(',');
    await SmsService.send(context,
        recipients: recipients,
        fullBody: full.toString(),
        compactBody: compact);
  }

  /// Buka navigasi ke koordinat. Google Maps (tautan web / aplikasi) lebih dulu,
  /// lalu aplikasi peta apa pun lewat skema geo:. Mengembalikan false bila tak ada
  /// aplikasi yang bisa membukanya.
  static Future<bool> openRoute(double lat, double lng, {String? label}) async {
    final web = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
    try {
      if (await launchUrl(web, mode: LaunchMode.externalApplication)) return true;
    } catch (_) {}
    final q = label == null ? '' : '(${Uri.encodeComponent(label)})';
    try {
      return await launchUrl(Uri.parse('geo:$lat,$lng?q=$lat,$lng$q'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<void> navigateTo(BuildContext context, double lat, double lng,
      {String? label}) async {
    final ok = await openRoute(lat, lng, label: label);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tidak ada aplikasi peta yang bisa membuka navigasi.')));
    }
  }
}
