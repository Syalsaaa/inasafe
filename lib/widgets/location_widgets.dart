import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../screens/location_picker_screen.dart';
import '../services/location_controller.dart';
import '../services/location_service.dart';
import '../utils/format.dart';
import 'illustrations.dart';

bool _requestingPermission = false;

void _toast(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      duration: const Duration(seconds: 4),
    ));
}

/// Aksi pintar satu-ketuk untuk mengaktifkan & mengambil lokasi asli HP:
/// - Jika izin lokasi belum dideklarasikan di AndroidManifest.xml -> beri tahu jelas.
/// - Jika izin belum ada -> tampilkan pop-up izin sistem Android.
/// - Jika pop-up ditolak permanen ATAU ditekan tapi Android tidak menampilkan
///   dialog (mis. diblokir OEM) -> otomatis buka Pengaturan Aplikasi HP.
/// - Jika Lokasi HP mati -> otomatis buka Pengaturan Lokasi HP (begitu dinyalakan
///   lalu kembali ke InaSafe, posisi otomatis masuk).
/// - Jika semua aktif -> langsung ambil lokasi HP & mulai pelacakan.
Future<void> requestLocationWithRationale(BuildContext context) async {
  if (_requestingPermission) return;
  _requestingPermission = true;
  final c = locationController;
  try {
    if (!c.enabled) {
      await c.setEnabled(true, autoRefresh: false);
    }

    var res = await LocationService.checkPermissionDetailed();
    if (res.manifestMissing) {
      c.setStatus(LocationStatus.manifestMissing);
      if (context.mounted) {
        _toast(
          context,
          'Izin lokasi belum ada di AndroidManifest.xml. Tambahkan ACCESS_FINE_LOCATION & ACCESS_COARSE_LOCATION lalu Run ulang.',
        );
      }
      return;
    }

    if (res.permission == LocationPermission.denied) {
      res = await LocationService.requestPermissionDetailed();
      if (res.manifestMissing) {
        c.setStatus(LocationStatus.manifestMissing);
        if (context.mounted) {
          _toast(
            context,
            'Izin lokasi belum ada di AndroidManifest.xml. Jalankan patch_android.py lalu Run ulang.',
          );
        }
        return;
      }
      if (res.requestInProgress) return;
    }

    if (res.permission == LocationPermission.deniedForever ||
        res.dialogSuppressed) {
      c.setStatus(LocationStatus.deniedForever);
      if (context.mounted) {
        _toast(
          context,
          'Buka Pengaturan Aplikasi > Izin > Lokasi lalu pilih "Izinkan saat aplikasi digunakan".',
        );
      }
      await LocationService.openAppSettings();
      return;
    }

    if (!res.granted) {
      c.setStatus(LocationStatus.denied);
      if (context.mounted) {
        _toast(context,
            'Izin lokasi ditolak. Ketuk lagi atau aktifkan di Pengaturan Aplikasi.');
      }
      return;
    }

    if (!await LocationService.serviceEnabled()) {
      c.setStatus(LocationStatus.serviceOff);
      if (context.mounted) {
        _toast(
          context,
          'Nyalakan Lokasi HP, lalu kembali ke InaSafe — posisi otomatis terdeteksi.',
        );
      }
      await LocationService.openLocationSettings();
      return;
    }

    await c.refresh(requestPermission: false);
    await c.startTracking();
  } finally {
    _requestingPermission = false;
  }
}

/// Buka peta untuk memilih lokasi secara manual bila diinginkan pengguna.
Future<void> pickManualLocation(BuildContext context) async {
  final picked = await Navigator.push<LatLng>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          const LocationPickerScreen(title: 'Pilih lokasimu di peta'),
    ),
  );
  if (picked != null) {
    await locationController.setManual(picked);
  }
}

/// Menu cepat ketika pengguna mengetuk kartu lokasi yang sudah aktif.
Future<void> _showLocationSheet(BuildContext context) async {
  final c = locationController;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.my_location, color: Brand.red),
            title: Text(c.place?.title ?? 'Lokasi saat ini',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(
              c.place != null && c.place!.full.isNotEmpty
                  ? '${c.place!.full}\n${c.coordsText}'
                  : c.coordsText,
            ),
            isThreeLine: c.place != null && c.place!.full.isNotEmpty,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.gps_fixed),
            title: const Text('Perbarui lokasi HP sekarang'),
            subtitle: const Text('Baca ulang posisi asli perangkat'),
            onTap: () {
              Navigator.pop(ctx);
              requestLocationWithRationale(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Pengaturan Lokasi HP'),
            subtitle: const Text('Cek toggle Lokasi & akurasi tinggi'),
            onTap: () async {
              Navigator.pop(ctx);
              await LocationService.openLocationSettings();
            },
          ),
          ListTile(
            leading: const Icon(Icons.map_outlined),
            title: const Text('Pilih titik manual di peta'),
            subtitle: const Text('Tentukan sendiri lokasi di peta'),
            onTap: () {
              Navigator.pop(ctx);
              pickManualLocation(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

class _Problem {
  final String title;
  final String message;
  final String actionLabel;
  final Future<void> Function(BuildContext) action;
  const _Problem(this.title, this.message, this.actionLabel, this.action);
}

_Problem? _problemFor(LocationStatus s) {
  switch (s) {
    case LocationStatus.manifestMissing:
      return _Problem(
          'Izin AndroidManifest belum dipasang',
          'Tambahkan ACCESS_FINE_LOCATION & ACCESS_COARSE_LOCATION di AndroidManifest.xml (atau jalankan patch_android.py) lalu Run ulang.',
          'Cek ulang',
          requestLocationWithRationale);
    case LocationStatus.serviceOff:
      return _Problem(
          'Lokasi HP mati',
          'Nyalakan Lokasi di HP. Setelah menyala, posisimu otomatis masuk.',
          'Nyalakan Lokasi',
          requestLocationWithRationale);
    case LocationStatus.denied:
      return _Problem(
          'Izin lokasi belum aktif',
          'Ketuk Izinkan lokasi agar InaSafe langsung membaca posisi asli HP kamu.',
          'Izinkan lokasi',
          requestLocationWithRationale);
    case LocationStatus.deniedForever:
      return _Problem(
          'Izin lokasi diblokir',
          'Aktifkan izin Lokasi di Pengaturan aplikasi, lalu kembali ke InaSafe.',
          'Buka pengaturan',
          requestLocationWithRationale);
    case LocationStatus.unavailable:
      return _Problem(
          'Lokasi belum terkunci',
          'Pastikan Lokasi HP menyala lalu ketuk untuk coba lagi.',
          'Coba lagi',
          requestLocationWithRationale);
    case LocationStatus.disabledByUser:
      return _Problem(
          'Fitur lokasi dimatikan',
          'Kamu mematikan lokasi di Pengaturan InaSafe.',
          'Aktifkan lokasi',
          requestLocationWithRationale);
    case LocationStatus.idle:
    case LocationStatus.loading:
    case LocationStatus.ready:
      return null;
  }
}

/// Kartu lokasi saat ini (Beranda, Profil, Peta, Fasilitas, Darurat).
/// Seluruh kartu dapat diketuk langsung (responsif & tanpa dead-click).
class LocationCard extends StatelessWidget {
  final bool onDark;
  final bool compact;
  const LocationCard({super.key, this.onDark = false, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = locationController;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final fg = onDark ? Colors.white : cs.onSurface;
        final sub = onDark ? Colors.white70 : cs.onSurfaceVariant;
        final problem = _problemFor(c.status);
        final busy = c.status == LocationStatus.loading;

        String title;
        String detail;
        String badge;
        Color badgeColor;
        if (c.position != null) {
          title = c.place?.title ?? 'Lokasi saat ini';
          final full = c.place?.full ?? '';
          detail = full.isNotEmpty && full != title
              ? full
              : (c.geocoding
                  ? 'Mencari nama wilayah...'
                  : 'Ketuk untuk opsi lokasi • ${c.coordsText}');
          if (c.fromSaved || c.lastKnown) {
            badge = c.fromSaved ? 'TERSIMPAN' : 'LOKASI HP';
            badgeColor = Brand.orange;
          } else {
            badge = 'LIVE';
            badgeColor = const Color(0xFF2E7D32);
          }
        } else if (busy) {
          title = 'Mencari lokasimu...';
          detail = 'Mengambil posisi asli perangkat...';
          badge = '';
          badgeColor = Colors.transparent;
        } else if (c.status == LocationStatus.idle) {
          title = 'Ketuk untuk aktifkan lokasi';
          detail = 'Nyalakan Lokasi HP agar posisi aslimu langsung masuk.';
          badge = '';
          badgeColor = Colors.transparent;
        } else {
          title = problem?.title ?? 'Lokasi belum tersedia';
          detail = problem?.message ?? 'Ketuk untuk mengambil lokasi HP.';
          badge = '';
          badgeColor = Colors.transparent;
        }

        Future<void> onCardTap() async {
          if (busy) return;
          if (problem != null) {
            await problem.action(context);
          } else if (c.position == null) {
            await requestLocationWithRationale(context);
          } else {
            await _showLocationSheet(context);
          }
        }

        final radius = BorderRadius.circular(18);
        final card = Material(
          color: onDark
              ? Colors.white.withValues(alpha: 0.14)
              : cs.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
                color: onDark
                    ? Colors.white.withValues(alpha: 0.24)
                    : cs.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onCardTap,
            borderRadius: radius,
            splashColor: onDark ? Colors.white24 : null,
            child: Padding(
              padding: EdgeInsets.all(compact ? 10 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    Icon(
                        c.position != null
                            ? Icons.my_location
                            : Icons.location_off,
                        color: onDark ? Colors.white : cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('LOKASI SAAT INI',
                              style: TextStyle(
                                  color: sub,
                                  fontSize: 10.5,
                                  letterSpacing: .8,
                                  fontWeight: FontWeight.w800)),
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: fg,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    if (badge.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(badge,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                      ),
                    IconButton(
                      tooltip: 'Perbarui lokasi HP',
                      onPressed: busy
                          ? null
                          : () => requestLocationWithRationale(context),
                      icon: busy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: onDark ? Colors.white : null))
                          : Icon(Icons.refresh, color: fg),
                    ),
                  ]),
                  if (detail.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Text(detail,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: sub, fontSize: 12.5, height: 1.3)),
                    ),
                  if (c.position != null && !compact)
                    Padding(
                      padding: const EdgeInsets.only(left: 34, top: 4),
                      child: Text(
                        '${c.coordsText}'
                        '${c.updatedAt != null ? ' • ${timeAgo(c.updatedAt)}' : ''}'
                        '${c.fromSaved ? ' • belum diperbarui sejak aplikasi dibuka' : ''}',
                        style: TextStyle(color: sub, fontSize: 11.5),
                      ),
                    ),
                  if ((problem != null || c.status == LocationStatus.idle) &&
                      !busy)
                    Padding(
                      padding: const EdgeInsets.only(left: 34, top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonal(
                            style: onDark
                                ? FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Brand.navy)
                                : null,
                            onPressed: () => problem != null
                                ? problem.action(context)
                                : requestLocationWithRationale(context),
                            child: Text(problem?.actionLabel ?? 'Ambil lokasi'),
                          ),
                          if (c.position == null)
                            OutlinedButton(
                              style: onDark
                                  ? OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                          color: Colors.white54))
                                  : null,
                              onPressed: () => pickManualLocation(context),
                              child: const Text('Pilih di peta'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        return Semantics(container: true, button: true, child: card);
      },
    );
  }
}

/// Keadaan kosong untuk layar yang butuh lokasi tetapi belum ada
/// (Cuaca, Fasilitas, Emergency). [extra] = tombol tambahan (mis. pilih kota).
class LocationRequiredView extends StatelessWidget {
  final String purpose;
  final List<Widget> extra;
  const LocationRequiredView(
      {super.key, required this.purpose, this.extra = const []});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: locationController,
      builder: (context, _) {
        final s = locationController.status;
        final p = _problemFor(s);
        final busy = s == LocationStatus.loading;
        return EmptyState(
          kind: IllustrationKind.location,
          title: busy
              ? 'Mencari lokasimu...'
              : (p?.title ?? 'Lokasi belum tersedia'),
          message: busy
              ? 'Mengambil posisi asli perangkat untuk $purpose...'
              : '${p?.message ?? 'Nyalakan Lokasi di HP untuk mengambil posisimu.'}\nDibutuhkan untuk $purpose.',
          actions: [
            if (busy)
              const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3))
            else ...[
              FilledButton(
                onPressed: () => p != null
                    ? p.action(context)
                    : requestLocationWithRationale(context),
                child: Text(p?.actionLabel ?? 'Ambil lokasi'),
              ),
              OutlinedButton.icon(
                onPressed: () => pickManualLocation(context),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Pilih di peta'),
              ),
            ],
            ...extra,
          ],
        );
      },
    );
  }
}
