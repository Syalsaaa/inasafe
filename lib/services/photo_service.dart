import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Foto laporan: pilih dari galeri, kompres ke JPEG (sisi terpanjang 1280 px,
/// kualitas 75, jauh di bawah batas 1 MB bucket), dan simpan lokal untuk mode
/// tanpa server.
class PhotoService {
  static const maxPhotos = 3;
  static const maxSide = 1280;
  static const quality = 75;

  /// Dijalankan di isolate terpisah supaya UI tidak macet.
  static Uint8List compress(Uint8List input) {
    final decoded = img.decodeImage(input);
    if (decoded == null) throw const FormatException('Bukan gambar.');
    final longest =
        decoded.width > decoded.height ? decoded.width : decoded.height;
    final resized = longest > maxSide
        ? (decoded.width >= decoded.height
            ? img.copyResize(decoded, width: maxSide)
            : img.copyResize(decoded, height: maxSide))
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
  }

  /// Memilih foto dari galeri. Mengembalikan foto yang sudah dikompres.
  static Future<List<Uint8List>> pick({required int remaining}) async {
    if (remaining <= 0) return [];
    final picker = ImagePicker();
    final List<XFile> files;
    if (remaining == 1) {
      final one = await picker.pickImage(source: ImageSource.gallery);
      files = one == null ? [] : [one];
    } else {
      files = await picker.pickMultiImage(limit: remaining);
    }
    final out = <Uint8List>[];
    for (final f in files.take(remaining)) {
      out.add(await compute(compress, await f.readAsBytes()));
    }
    return out;
  }

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/report_photos');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Mode lokal: simpan ke penyimpanan aplikasi, kembalikan path-nya.
  static Future<List<String>> saveLocal(
      String reportId, List<Uint8List> photos) async {
    final d = await _dir();
    final paths = <String>[];
    for (var i = 0; i < photos.length; i++) {
      final f = File('${d.path}/${reportId}_${i + 1}.jpg');
      await f.writeAsBytes(photos[i], flush: true);
      paths.add(f.path);
    }
    return paths;
  }

  static Future<void> deleteLocal(Iterable<String> paths) async {
    for (final p in paths) {
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  /// Hapus semua foto laporan lokal (dipakai "Hapus semua data lokal").
  static Future<void> deleteAllLocal() async {
    try {
      final base = await getApplicationDocumentsDirectory();
      final d = Directory('${base.path}/report_photos');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }
}
