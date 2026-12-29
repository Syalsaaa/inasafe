import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/app_data.dart';
import '../models/models.dart';
import '../services/emergency_service.dart';
import '../services/location_controller.dart';
import '../services/nearby_facilities.dart';
import '../theme.dart';
import '../widgets/facility_widgets.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/ui.dart';
import 'facilities_screen.dart';
import 'first_aid_screen.dart';
import 'guides_screen.dart';
import 'report_screen.dart';

/// Pusat Darurat: bantuan cepat + fasilitas kesehatan terdekat dari lokasi
/// saat ini. InaSafe TIDAK menghubungi petugas otomatis; semua panggilan
/// dilakukan pengguna sendiri setelah konfirmasi.
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  @override
  void initState() {
    super.initState();
    locationController.refresh(requestPermission: false);
    nearbyFacilities.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tiles = <_Tile>[
      _Tile('Darurat\nMedis', 'Ambulans 119', Icons.medical_services, Brand.red,
          () => EmergencyService.confirmAndCall(context, 'Ambulans', '119')),
      _Tile('Kebakaran', 'Damkar 113', Icons.local_fire_department, Brand.orange,
          () => EmergencyService.confirmAndCall(
              context, 'Pemadam Kebakaran', '113')),
      _Tile('Bencana\nAlam', 'Panduan aman', Icons.warning_amber_rounded,
          const Color(0xFFF9A825), () {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const GuidesScreen()));
      }),
      _Tile('Lapor\nKejadian', 'Kirim laporan', Icons.campaign, Brand.navyLight,
          () {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ReportScreen()));
      }),
    ];

    return Scaffold(
      appBar: const GradientAppBar(title: Text('Pusat Darurat')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const IllustrationBanner(
              kind: IllustrationKind.emergency,
              title: 'Tetap tenang, pilih bantuan',
              subtitle:
                  'Telepon 112 untuk darurat umum. InaSafe membantu menunjukkan '
                  'fasilitas terdekat; panggilan dilakukan olehmu sendiri.',
            ),
            const SizedBox(height: 12),
            const LocationCard(),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05 /
                  MediaQuery.textScalerOf(context)
                      .scale(1.0)
                      .clamp(1.0, 1.5),
              children: [
                for (var i = 0; i < tiles.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 60 * i),
                    child: _EmergencyTile(tile: tiles[i]),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            FadeSlideIn(
              delay: const Duration(milliseconds: 260),
              child: Material(
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xFF00695C), Brand.teal]),
                  ),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      EmergencyService.shareLocation(context);
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(Icons.share_location,
                              color: Colors.white, size: 32),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Bagikan Lokasi Saya',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16)),
                                Text(
                                    'Kirim lokasi ke kontak daruratmu lewat SMS',
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SectionHeader('Fasilitas Kesehatan Darurat Terdekat',
                subtitle: 'Dihitung dari lokasimu saat ini',
                trailing: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const FacilitiesScreen())),
                  child: const Text('Semua'),
                )),
            const _NearestHealth(),
            TextButton.icon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const FirstAidScreen())),
              icon: const Icon(Icons.healing),
              label: const Text('Panduan Pertolongan Pertama'),
            ),
            const SectionHeader('Kontak Darurat Nasional'),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < AppData.contacts.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                    ListTile(
                      leading: GradientIcon(AppData.contacts[i].icon, Brand.red,
                          size: 40, radius: 13),
                      title: Text(AppData.contacts[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(AppData.contacts[i].number),
                      trailing: IconButton.filledTonal(
                        tooltip: 'Telepon ${AppData.contacts[i].name}',
                        icon: const Icon(Icons.call),
                        onPressed: () => EmergencyService.confirmAndCall(
                            context,
                            AppData.contacts[i].name,
                            AppData.contacts[i].number),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rumah sakit, Puskesmas, dan klinik terdekat.
class _NearestHealth extends StatelessWidget {
  const _NearestHealth();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([nearbyFacilities, locationController]),
      builder: (context, _) {
        if (!locationController.hasLocation) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Lokasimu belum diketahui, jadi fasilitas terdekat belum bisa '
                  'ditampilkan. Aktifkan lokasi di kartu di atas. Dalam keadaan '
                  'darurat, langsung telepon 112 atau 119.'),
            ),
          );
        }
        final n = nearbyFacilities;
        if (n.loading && n.result == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (n.failed && n.items.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Data fasilitas tidak dapat dimuat (periksa internet). '
                      'Ini bukan berarti tidak ada fasilitas di dekatmu. '
                      'Telepon 119 untuk ambulans atau 112 untuk darurat umum.'),
                  const SizedBox(height: 8),
                  FilledButton(
                      onPressed: () => n.load(force: true),
                      child: const Text('Coba lagi')),
                ],
              ),
            ),
          );
        }
        final rows = <Widget>[];
        for (final t in const [
          FacilityType.rumahSakit,
          FacilityType.puskesmas,
          FacilityType.klinik,
        ]) {
          final x = n.nearest(t);
          rows.add(Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text('${t.label} terdekat',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13)),
          ));
          rows.add(x != null
              ? FacilityTile(item: x)
              : Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                        'Tidak ditemukan di data OpenStreetMap dalam radius '
                        '${n.widened ? 15 : 5} km. Data bisa belum lengkap.',
                        style: const TextStyle(fontSize: 13)),
                  ),
                ));
        }
        rows.add(const SizedBox(height: 6));
        rows.add(FacilitySourceNote(result: n.result, widened: n.widened));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
      },
    );
  }
}

class _EmergencyTile extends StatelessWidget {
  final _Tile tile;
  const _EmergencyTile({required this.tile});

  @override
  Widget build(BuildContext context) {
    final c = tile.color;
    return Material(
      color: c.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.mediumImpact();
          tile.onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GradientIcon(tile.icon, c, size: 56, radius: 18),
              const SizedBox(height: 10),
              Text(tile.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              Text(tile.hint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile {
  final String title;
  final String hint;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  _Tile(this.title, this.hint, this.icon, this.color, this.onTap);
}
