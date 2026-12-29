import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Pembuat URI SMS dan pengirim dengan cadangan (salin / bagikan).
class SmsService {
  /// Batas aman satu pesan panjang (sekitar 3-4 SMS gabungan). Di atas ini
  /// pesan lengkap diganti versi ringkas.
  static const maxBodyLength = 480;

  /// Android: `sms:nomor?body=...`, iOS: `sms:nomor&body=...`.
  /// Isi pesan SELALU memakai Uri.encodeComponent (spasi jadi %20). Jangan pakai
  /// Uri(queryParameters:) karena spasi menjadi "+" dan tampil apa adanya.
  static Uri buildUri(String recipients, String body,
      {TargetPlatform? platform}) {
    final p = platform ?? defaultTargetPlatform;
    final sep = p == TargetPlatform.iOS ? '&' : '?';
    return Uri.parse('sms:$recipients${sep}body=${Uri.encodeComponent(body)}');
  }

  /// Pilih pesan lengkap, atau versi ringkas bila terlalu panjang.
  static String pickBody(String full, String compact) =>
      full.length <= maxBodyLength ? full : compact;

  /// Buka aplikasi SMS. Jika gagal, tawarkan salin ke clipboard dan bagikan
  /// lewat share sheet.
  static Future<void> send(BuildContext context,
      {required String recipients,
      required String fullBody,
      required String compactBody}) async {
    final body = pickBody(fullBody, compactBody);
    var launched = false;
    try {
      launched = await launchUrl(buildUri(recipients, body));
    } catch (_) {
      launched = false;
    }
    if (launched || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aplikasi SMS tidak bisa dibuka'),
        content: const Text(
            'Kamu tetap bisa mengirim pesan ini lewat aplikasi lain. '
            'Salin pesannya atau bagikan lewat WhatsApp, Telegram, dan lainnya.'),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: body));
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Pesan disalin ke clipboard.')));
              }
            },
            child: const Text('Salin'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await SharePlus.instance.share(ShareParams(text: body));
            },
            child: const Text('Bagikan'),
          ),
        ],
      ),
    );
  }
}
