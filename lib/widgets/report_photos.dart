import 'dart:io';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/backend.dart';
import '../services/remote_reports.dart';

/// Deretan foto laporan. Mendukung bucket private Supabase, URL HTTP,
/// maupun file lokal di perangkat secara otomatis.
class ReportPhotos extends StatelessWidget {
  final List<String> paths;
  final bool remote;
  const ReportPhotos({super.key, required this.paths, required this.remote});

  @override
  Widget build(BuildContext context) {
    if (paths.isEmpty) return const SizedBox.shrink();
    final needsSigned = remote &&
        Backend.isSupabase &&
        paths.any((p) => !p.startsWith('http') && !p.startsWith('/'));
    if (!needsSigned) {
      return _strip(context, [
        for (final raw in paths)
          (() {
            final p = ApiClient.resolveAssetUrl(raw);
            return p.startsWith('http://') || p.startsWith('https://')
                ? NetworkImage(p) as ImageProvider
                : FileImage(File(p)) as ImageProvider;
          })(),
      ]);
    }
    return FutureBuilder<List<String>>(
      future: RemoteReports.signedUrls(paths),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          );
        }
        if (snap.hasError || snap.data == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Foto tidak dapat dimuat.',
                style: TextStyle(fontStyle: FontStyle.italic)),
          );
        }
        return _strip(context, [for (final u in snap.data!) NetworkImage(u)]);
      },
    );
  }

  Widget _strip(BuildContext context, List<ImageProvider> images) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < images.length; i++)
            Semantics(
              button: true,
              label: 'Foto laporan ${i + 1}, ketuk untuk memperbesar',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(context, images[i]),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image(
                    image: images[i],
                    width: 96,
                    height: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                        width: 96,
                        height: 96,
                        child: Icon(Icons.broken_image)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _open(BuildContext context, ImageProvider image) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        child: Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
                child: Image(image: image, fit: BoxFit.contain)),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton.filledTonal(
                tooltip: 'Tutup',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
