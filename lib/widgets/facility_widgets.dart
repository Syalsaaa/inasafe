import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/emergency_service.dart';
import '../services/facility_service.dart';
import '../utils/format.dart';
import 'illustrations.dart';
import 'ui.dart';

Color facilityColor(FacilityType t) => switch (t) {
      FacilityType.rumahSakit => Brand.red,
      FacilityType.puskesmas => Brand.teal,
      FacilityType.klinik => const Color(0xFF3949AB),
      FacilityType.kesehatanLain => const Color(0xFF8E24AA),
      FacilityType.damkar => Brand.orange,
      FacilityType.bpbd => Brand.navyMid,
      FacilityType.evakuasi => const Color(0xFF2E7D32),
    };

/// Kartu satu fasilitas: nama, kategori, jarak, alamat, telepon, navigasi.
/// Tombol telepon hanya muncul bila ada nomor yang valid.
class FacilityTile extends StatelessWidget {
  final NearbyFacility item;
  final VoidCallback? onTap;
  const FacilityTile({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final f = item.facility;
    final cs = Theme.of(context).colorScheme;
    final phone = FacilityService.dialable(f.phone);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                GradientIcon(f.type.icon, facilityColor(f.type), size: 44, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(f.type.label,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 12.5)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(item.distanceText,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cs.onPrimaryContainer)),
                ),
              ]),
              if (f.address != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.place_outlined, size: 16, color: cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(f.address!,
                            style: const TextStyle(fontSize: 12.5))),
                  ]),
                ),
              if (phone != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Icon(Icons.call_outlined, size: 16, color: cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text(f.phone!, style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                FilledButton.icon(
                  onPressed: () => EmergencyService.navigateTo(
                      context, f.location.latitude, f.location.longitude,
                      label: f.name),
                  icon: const Icon(Icons.navigation, size: 18),
                  label: const Text('Navigasi'),
                ),
                if (phone != null)
                  OutlinedButton.icon(
                    onPressed: () =>
                        EmergencyService.confirmAndCall(context, f.name, phone),
                    icon: const Icon(Icons.call, size: 18),
                    label: const Text('Telepon'),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Catatan sumber data fasilitas (jujur soal OSM, waktu, dan cache).
class FacilitySourceNote extends StatelessWidget {
  final FacilityResult? result;
  final bool widened;
  const FacilitySourceNote({super.key, required this.result, this.widened = false});

  @override
  Widget build(BuildContext context) {
    final r = result;
    final b = StringBuffer(
        'Sumber: OpenStreetMap contributors (disunting relawan, belum diverifikasi '
        'resmi oleh InaSafe). Jarak = garis lurus, bukan jarak tempuh.');
    if (r?.fetchedAt != null) {
      b.write(' Diambil ${r!.fromCache ? 'dari cache ' : ''}pukul ${hhmm(r.fetchedAt!)}'
          ' (${timeAgo(r.fetchedAt)}).');
    }
    if (r?.failed ?? false) {
      b.write(' Pembaruan gagal; data mungkin sudah usang.');
    }
    if (widened) {
      b.write(' Tidak ada rumah sakit dalam 5 km, jadi pencarian diperluas hingga 15 km.');
    }
    b.write(' Hubungi dulu bila memungkinkan: jam layanan tidak ditampilkan.');
    return Text(b.toString(),
        style: TextStyle(
            fontSize: 11.5,
            fontStyle: FontStyle.italic,
            color: Theme.of(context).colorScheme.onSurfaceVariant));
  }
}
