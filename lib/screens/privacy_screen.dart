import 'package:flutter/material.dart';
import '../widgets/ui.dart';

/// Kebijakan Privasi singkat. Sebelum rilis ke Play Store, isi kontak
/// pengelola di bagian akhir dan sediakan salinan di web (Play Console
/// mewajibkan URL kebijakan privasi).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = <(String, List<String>)>[
    (
      'Data yang tersimpan di HP kamu',
      [
        'Profil darurat (nama, catatan medis), lokasi rumah (opsional), satu lokasi terakhir (bukan riwayat), kontak darurat '
            'pribadi, rencana keluarga, centang tas siaga, dan laporan yang kamu '
            'buat dalam mode lokal (termasuk foto) disimpan hanya di HP ini.',
        'Cache data gempa, peringatan cuaca, dan fasilitas disimpan agar aplikasi '
            'tetap berguna saat sinyal lemah.',
        'Semua data ini bisa dihapus lewat Pengaturan > Hapus semua data lokal.',
      ]
    ),
    (
      'Lokasi',
      [
        'Lokasi dipakai hanya saat kamu menggunakan fitur yang membutuhkannya: '
            'cuaca di lokasimu, fasilitas terdekat, jarak gempa, melampirkan lokasi '
            'laporan, dan Bagikan Lokasi. Lokasi diperbarui hanya selama aplikasi terbuka; tidak ada pelacakan di latar belakang, riwayat lokasi tidak disimpan maupun dikirim. Kamu bisa mematikannya di Profil.',
        'Saat mencari fasilitas terdekat, koordinatmu dikirim ke layanan '
            'OpenStreetMap (Overpass API). Saat melihat cuaca, koordinat dikirim ke '
            'Open-Meteo. Untuk menampilkan nama wilayah, koordinatmu dikirim ke Nominatim (OpenStreetMap) untuk reverse geocoding. Peta memuat ubin dari server OpenStreetMap, yang melihat alamat IP-mu.',
        'Bagikan Lokasi hanya membuka aplikasi SMS dengan pesan yang sudah terisi. '
            'Pesan baru terkirim setelah kamu menekan kirim, ke penerima pilihanmu.',
      ]
    ),
    (
      'Data yang dikirim ke server InaSafe (opsional)',
      [
        'Hanya jika aplikasi diaktifkan dengan server Supabase dan kamu membuat akun: '
            'email, nama, dan kata sandi (disimpan terenkripsi oleh Supabase Auth).',
        'Saat mengirim laporan: jenis kejadian, lokasi, deskripsi, koordinat, dan '
            'maksimal 3 foto (disimpan di penyimpanan privat). Nama pelapor dicatat di '
            'server tetapi tidak ditampilkan di daftar publik.',
        'Laporan menunggu hanya terlihat olehmu dan admin. Setelah diverifikasi, '
            'isi laporan dan fotonya bisa dilihat pengguna lain tanpa nama pelapor.',
        'Kamu bisa menghapus laporan yang masih menunggu verifikasi. Untuk menghapus '
            'akun atau laporan lain, hubungi pengelola.',
      ]
    ),
    (
      'Notifikasi',
      [
        'Jika kamu mengaktifkannya, aplikasi memeriksa data gempa BMKG secara berkala '
            'di latar belakang. Tidak ada data pribadi yang dikirim untuk ini.',
      ]
    ),
    (
      'Sumber data dan pihak ketiga',
      [
        'Data gempa dan peringatan cuaca: BMKG. Prakiraan cuaca dan kualitas udara: '
            'Open-Meteo. Peta dan fasilitas: © OpenStreetMap contributors. '
            'InaSafe tidak menjual data pengguna dan tidak memakai iklan.',
      ]
    ),
    (
      'Kontak',
      [
        'Pertanyaan tentang privasi: [ISI ALAMAT EMAIL PENGELOLA SEBELUM RILIS].',
      ]
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(fontWeight: FontWeight.bold);
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Kebijakan Privasi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final s in _sections) ...[
            Text(s.$1, style: titleStyle),
            const SizedBox(height: 6),
            for (final p in s.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(p),
              ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
