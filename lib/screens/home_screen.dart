import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/app_data.dart';
import '../data/checklist_data.dart';
import '../services/bmkg_service.dart';
import '../services/emergency_service.dart';
import '../services/nowcast_service.dart';
import '../services/profile_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../services/location_controller.dart';
import '../services/report_status_watcher.dart';
import '../services/weather_service.dart';
import '../widgets/location_widgets.dart';
import '../widgets/quake_widgets.dart';
import '../widgets/ui.dart';
import '../models/models.dart';
import 'bencana_screen.dart';
import 'checklist_screen.dart';
import 'emergency_screen.dart';
import 'facilities_screen.dart';
import 'first_aid_screen.dart';
import 'guides_screen.dart';
import 'report_screen.dart';
import 'settings_screen.dart';
import 'family_plan_screen.dart';
import 'links_screen.dart';
import 'my_reports_screen.dart';
import 'volcano_screen.dart';
import 'admin_screen.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  void _go(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total =
    prepChecklist.values.fold<int>(0, (sum, l) => sum + l.length);
    final tip = AppData.tips[DateTime.now().day % AppData.tips.length];

    final menus = <_Menu>[
      _Menu('Info Bencana', Icons.warning_amber_rounded, const Color(0xFFE53935),
          navIndex: 2),
      _Menu('Cuaca & Udara', Icons.wb_cloudy, const Color(0xFF1E88E5),
          navIndex: 3),
      _Menu('Fasilitas Terdekat', Icons.local_hospital, const Color(0xFF00897B),
          page: const FacilitiesScreen()),
      _Menu('Lapor Kejadian', Icons.campaign, const Color(0xFFF57C00),
          page: const ReportScreen()),
      _Menu('Panduan Bencana', Icons.menu_book, const Color(0xFF3949AB),
          page: const GuidesScreen()),
      _Menu('Pertolongan Pertama', Icons.healing, const Color(0xFFD81B60),
          page: const FirstAidScreen()),
      _Menu('Gunung Api', Icons.terrain, const Color(0xFFD84315),
          page: const VolcanoScreen()),
      _Menu('Tas Siaga', Icons.backpack, const Color(0xFF6D4C41),
          page: const ChecklistScreen()),
      _Menu('Rencana Keluarga', Icons.family_restroom, const Color(0xFF43A047),
          page: const FamilyPlanScreen()),
      _Menu('Laporan Saya', Icons.assignment_turned_in, const Color(0xFF8E24AA),
          page: const MyReportsScreen()),
      _Menu('Sumber Resmi', Icons.verified, const Color(0xFF00838F),
          page: const LinksScreen()),
      _Menu('Pengaturan & Tentang', Icons.tune, const Color(0xFF546E7A),
          page: const SettingsScreen()),
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Hero(
          greeting: _greeting(),
          onOpenSettings: () => _go(context, const SettingsScreen()),
          onQuakeTap: () {
            disasterSelectedNotifier.value = DisasterType.gempa;
            onNavigate(2);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _BroadcastBanner(),
              const _AdminQuickStrip(),
              const _ReportUpdateCard(),
              _AlertBanner(onTap: () {
                conditionTabNotifier.value = 2;
                onNavigate(3);
              }),
              _WeatherSummary(onTap: () {
                conditionTabNotifier.value = 0;
                onNavigate(3);
              }),

              // ---------- Aksi cepat ----------
              const SectionHeader('Butuh bantuan?'),
              FadeSlideIn(
                child:
                _PulseButton(onTap: () => _go(context, const EmergencyScreen())),
              ),
              const SizedBox(height: 14),
              Row(children: [
                _QuickAction(
                  icon: Icons.call,
                  label: 'Telepon 112',
                  color: const Color(0xFFE53935),
                  onTap: () => EmergencyService.confirmAndCall(
                      context, 'Darurat Umum', '112'),
                ),
                const SizedBox(width: 10),
                _QuickAction(
                  icon: Icons.my_location,
                  label: 'Bagikan Lokasi',
                  color: const Color(0xFF43A047),
                  onTap: () => EmergencyService.shareLocation(context),
                ),
                const SizedBox(width: 10),
                _QuickAction(
                  icon: Icons.campaign,
                  label: 'Lapor Kejadian',
                  color: const Color(0xFFF57C00),
                  onTap: () => _go(context, const ReportScreen()),
                ),
                const SizedBox(width: 10),
                _QuickAction(
                  icon: Icons.local_hospital,
                  label: 'Fasilitas',
                  color: const Color(0xFF00897B),
                  onTap: () => _go(context, const FacilitiesScreen()),
                ),
              ]),

              // ---------- Kesiapan ----------
              const SectionHeader('Kesiapanmu'),
              FadeSlideIn(
                delay: const Duration(milliseconds: 80),
                child: ValueListenableBuilder<int>(
                  valueListenable: checklistDoneNotifier,
                  builder: (_, done, __) {
                    final p = total == 0 ? 0.0 : done / total;
                    final (msg, col) = _readiness(p);
                    return Card(
                      child: InkWell(
                        onTap: () => _go(context, const ChecklistScreen()),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            ProgressRing(
                              value: p,
                              color: col,
                              child: Text('${(p * 100).round()}%',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15)),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Kesiapan Tas Siaga',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 2),
                                  Text('$done dari $total barang siap. $msg',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: cs.onSurfaceVariant)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              FadeSlideIn(
                delay: const Duration(milliseconds: 140),
                child: _TipCard(tip: tip),
              ),

              // ---------- Jenis bencana ----------
              const SectionHeader('Jenis Bencana',
                  subtitle: 'Ketuk untuk info, status, dan langkah aman'),
              SizedBox(
                height: scaled(context, 96),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  children: [
                    for (final t in const [
                      DisasterType.gempa,
                      DisasterType.tsunami,
                      DisasterType.erupsi,
                      DisasterType.banjir,
                      DisasterType.longsor,
                      DisasterType.kebakaran,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _DisasterChip(
                          type: t,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            disasterSelectedNotifier.value = t;
                            onNavigate(2);
                          },
                        ),
                      ),
                  ],
                ),
              ),

              // ---------- Menu ----------
              const SectionHeader('Menu Utama'),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.92 /
                    MediaQuery.textScalerOf(context)
                        .scale(1.0)
                        .clamp(1.0, 1.6),
                children: [
                  for (var i = 0; i < menus.length; i++)
                    FadeSlideIn(
                      delay: Duration(milliseconds: 40 * (i % 6) + 60 * (i ~/ 3)),
                      child: _MenuTile(
                        menu: menus[i],
                        onTap: () => menus[i].page != null
                            ? _go(context, menus[i].page!)
                            : onNavigate(menus[i].navIndex!),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Card(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'InaSafe adalah aplikasi informasi dan bantuan awal (proyek '
                        'kuliah), bukan aplikasi resmi BNPB, dan tidak terhubung '
                        'otomatis dengan petugas penyelamat. Data gempa dan peringatan '
                        'cuaca bersumber dari BMKG, indeks bahaya dari BNPB InaRISK. Dalam keadaan darurat, hubungi 112.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Pesan penyemangat dan warna cincin sesuai kemajuan.
  static (String, Color) _readiness(double p) {
    if (p >= 1) return ('Tas siagamu lengkap, hebat!', const Color(0xFF2E7D32));
    if (p >= 0.5) return ('Sedikit lagi lengkap.', const Color(0xFF2E7D32));
    if (p > 0) return ('Lanjutkan, sedikit demi sedikit.', const Color(0xFFEF6C00));
    return ('Yuk mulai siapkan.', const Color(0xFFC62828));
  }
}

class _Menu {
  final String title;
  final IconData icon;
  final Color color;
  final Widget? page;
  final int? navIndex;
  _Menu(this.title, this.icon, this.color, {this.page, this.navIndex});
}

// =====================================================================
// Header bergradien dengan gelombang seismik dan kartu gempa kaca.
// =====================================================================
class _Hero extends StatelessWidget {
  final String greeting;
  final VoidCallback onOpenSettings;
  final VoidCallback onQuakeTap;
  const _Hero(
      {required this.greeting,
        required this.onOpenSettings,
        required this.onQuakeTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: SeismicRings()),
          Padding(
            padding: EdgeInsets.fromLTRB(
                20, MediaQuery.of(context).padding.top + 10, 12, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const AppLogo(size: 40, onRed: true),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('InaSafe',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2)),
                  ),
                  IconButton(
                    tooltip: 'Pengaturan',
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.tune, color: Colors.white),
                  ),
                ]),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ValueListenableBuilder<String>(
                    valueListenable: profileNameNotifier,
                    builder: (_, name, __) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$greeting,',
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                                fontWeight: FontWeight.w500)),
                        Text(name.isEmpty ? 'Sahabat Siaga' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                height: 1.15,
                                fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Tetap waspada, tetap siaga.',
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: LocationCard(onDark: true, compact: true),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _QuakeGlassCard(onTap: onQuakeTap),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu gempa terbaru bergaya kaca (transparan) di atas gradien.
class _QuakeGlassCard extends StatelessWidget {
  final VoidCallback onTap;
  const _QuakeGlassCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: quakeRepo,
      builder: (context, _) {
        final g = quakeRepo.latest;
        final live = g != null && !quakeRepo.offline;

        Widget body;
        if (g == null) {
          body = quakeRepo.error != null
              ? Row(children: [
            const Icon(Icons.cloud_off, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
                child: Text(quakeRepo.error!,
                    style: const TextStyle(color: Colors.white))),
            TextButton(
                style:
                TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: quakeRepo.refresh,
                child: const Text('Coba lagi')),
          ])
              : const Row(children: [
            SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Expanded(
              child: Text('Memuat info gempa terbaru dari BMKG...',
                  style: TextStyle(color: Colors.white)),
            ),
          ]);
        } else {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                _LiveDot(live: live),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'GEMPA TERBARU • ${timeAgo(g.dateTime)}'.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8)),
                ),
                const Icon(Icons.chevron_right, color: Colors.white70),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                MagnitudeBadge(g.magnitude, size: 62),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.wilayah,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              height: 1.25)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        _GlassChip(Icons.south, g.kedalaman),
                        if (g.tsunami)
                          const _GlassChip(Icons.waves, 'Berpotensi tsunami',
                              strong: true)
                        else
                          const _GlassChip(Icons.check, 'Tanpa potensi tsunami'),
                      ]),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Text(
                  quakeRepo.offline
                      ? 'Sumber: BMKG • data tersimpan (offline)'
                      : 'Sumber: BMKG',
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          );
        }

        return Semantics(
          button: g != null,
          label: g == null
              ? null
              : 'Gempa terbaru magnitudo ${g.magnitude.toStringAsFixed(1)}, '
              '${g.wilayah}. Ketuk untuk detail.',
          child: Material(
            color: Colors.white.withValues(alpha: g?.tsunami == true ? 0.26 : 0.15),
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: g == null ? null : onTap,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3), width: 1),
                ),
                child: body,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Titik status: berdenyut hijau bila data BMKG langsung, abu bila offline.
class _LiveDot extends StatefulWidget {
  final bool live;
  const _LiveDot({required this.live});

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.live ? const Color(0xFF69F0AE) : Colors.white54;
    return Semantics(
      label: widget.live ? 'Terhubung ke BMKG' : 'Mode offline',
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: widget.live
                ? [
              BoxShadow(
                  color: color.withValues(alpha: 0.7 * _c.value),
                  blurRadius: 8,
                  spreadRadius: 3 * _c.value)
            ]
                : null,
          ),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool strong;
  const _GlassChip(this.icon, this.text, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    final fg = strong ? const Color(0xFFB71C1C) : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? Colors.white : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: fg),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              style: TextStyle(
                  color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

// =====================================================================
// Komponen beranda
// =====================================================================
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction(
      {required this.icon,
        required this.label,
        required this.color,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GradientIcon(icon, color, size: 44, radius: 14),
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DisasterChip extends StatelessWidget {
  final DisasterType type;
  final VoidCallback onTap;
  const _DisasterChip({required this.type, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = type.color;
    final name = type == DisasterType.erupsi
        ? 'Gunung Api'
        : type.label.replaceAll(' Bumi', '').replaceAll('Tanah ', '');
    return SizedBox(
      width: scaled(context, 92),
      child: Material(
        borderRadius: BorderRadius.circular(22),
        color: c.withValues(alpha: 0.12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: c.withValues(alpha: 0.25)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GradientIcon(type.icon, c, size: 40, radius: 13),
                const SizedBox(height: 7),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final _Menu menu;
  final VoidCallback onTap;
  const _MenuTile({required this.menu, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GradientIcon(menu.icon, menu.color, size: 48, radius: 16),
              const SizedBox(height: 9),
              Text(menu.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final String tip;
  const _TipCard({required this.tip});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.tertiaryContainer,
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(
          right: -10,
          bottom: -14,
          child: Icon(Icons.lightbulb,
              size: 84, color: cs.onTertiaryContainer.withValues(alpha: 0.08)),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.tips_and_updates, color: cs.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tips hari ini',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: cs.onTertiaryContainer)),
                    const SizedBox(height: 3),
                    Text(tip,
                        style: TextStyle(
                            height: 1.35, color: cs.onTertiaryContainer)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Banner peringatan dini cuaca BMKG (tampil hanya jika ada peringatan aktif).
class _AlertBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _AlertBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: alertRepo,
      builder: (context, _) {
        final n = alertRepo.alerts.length;
        if (n == 0) return const SizedBox.shrink();
        final stale = !alertRepo.fresh;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Material(
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Ink(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xFFFFB300), Color(0xFFF57C00)]),
                ),
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.black87, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Peringatan dini cuaca BMKG',
                            style: TextStyle(
                                color: Colors.black87,
                                fontWeight: FontWeight.w900)),
                        Text(
                            stale
                                ? '$n peringatan (data tersimpan, belum diperbarui). Ketuk untuk melihat.'
                                : '$n peringatan aktif. Ketuk untuk melihat.',
                            style: const TextStyle(
                                color: Colors.black87, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.black87),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tombol EMERGENCY: gradien merah, cincin denyut, dan ikon SOS.
class _PulseButton extends StatefulWidget {
  final VoidCallback onTap;
  const _PulseButton({required this.onTap});

  @override
  State<_PulseButton> createState() => _PulseButtonState();
}

class _PulseButtonState extends State<_PulseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: 'Emergency. Ketuk untuk membuka bantuan darurat.',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final v = still ? 0.4 : _c.value;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD32F2F).withValues(alpha: 0.25 + 0.2 * v),
                  blurRadius: 14 + 14 * v,
                  spreadRadius: 1 + 4 * v,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFB71C1C), Color(0xFFE53935)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: InkWell(
              onTap: () {
                HapticFeedback.mediumImpact();
                widget.onTap();
              },
              child: Stack(children: [
                const Positioned.fill(
                    child: SeismicRings(center: Alignment(-0.85, 0))),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 108),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.2),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.sos,
                            size: 38, color: Colors.white),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('EMERGENCY',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.4)),
                            Text('Telepon, kirim lokasi, dan panduan darurat',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios,
                          color: Colors.white, size: 18),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}


/// Ringkasan cuaca di lokasi saat ini. Tidak tampil bila lokasi belum ada
/// (tidak ada kota contoh). Dimuat ulang bila pengguna berpindah >= 1 km.
class _WeatherSummary extends StatefulWidget {
  final VoidCallback onTap;
  const _WeatherSummary({required this.onTap});

  @override
  State<_WeatherSummary> createState() => _WeatherSummaryState();
}

class _WeatherSummaryState extends State<_WeatherSummary> {
  Future<WeatherData>? _f;

  @override
  void initState() {
    super.initState();
    locationController.moveEpoch.addListener(_load);
    locationController.addListener(_maybeFirst);
    _load();
  }

  @override
  void dispose() {
    locationController.moveEpoch.removeListener(_load);
    locationController.removeListener(_maybeFirst);
    super.dispose();
  }

  void _maybeFirst() {
    if (_f == null && locationController.hasLocation) _load();
  }

  void _load() {
    final ll = locationController.latLng;
    if (!mounted) return;
    // Jangan pakai `setState(() => _f = ...)`: arrow function mengembalikan nilai
    // assignment (sebuah Future) sehingga Flutter melempar error
    // "setState() callback argument returned a Future".
    final next =
    ll == null ? null : WeatherService.weather(ll.latitude, ll.longitude);
    setState(() {
      _f = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    if (f == null) return const SizedBox.shrink();
    return FutureBuilder<WeatherData>(
      future: f,
      builder: (context, snap) {
        final w = snap.data;
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
              padding: EdgeInsets.only(top: 14),
              child: LinearProgressIndicator());
        }
        if (w == null) return const SizedBox.shrink();
        final info = weatherInfo(w.code);
        final prob = w.days.isEmpty ? null : w.days.first.rainProb;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Card(
            child: ListTile(
              onTap: widget.onTap,
              leading: Icon(info.icon, size: 34),
              title: Text('${w.temp.toStringAsFixed(0)}°C • ${info.label}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(
                  'Lembap ${w.humidity}%${prob == null ? '' : ' • peluang hujan $prob%'}'
                      '${w.fromCache ? '\nData tersimpan (${hhmm(w.fetchedAt)})' : ''}'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        );
      },
    );
  }
}

/// Kartu pemberitahuan di dalam aplikasi saat status laporan berubah.
class _ReportUpdateCard extends StatelessWidget {
  const _ReportUpdateCard();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<IncidentReport>>(
      valueListenable: reportUpdatesNotifier,
      builder: (context, list, _) {
        if (list.isEmpty) return const SizedBox.shrink();
        final r = list.first;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const MyReportsScreen())),
              leading: const Icon(Icons.notifications_active),
              title: Text(list.length == 1
                  ? 'Laporan ${r.type.label}: ${r.status.label}'
                  : '${list.length} laporanmu berubah status',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Ketuk untuk melihat detail'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        );
      },
    );
  }
}


/// Banner siaran peringatan dini langsung dari Panel Admin InaSafe.
class _BroadcastBanner extends StatelessWidget {
  const _BroadcastBanner();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminService.broadcastVersion,
      builder: (_, __, ___) => FutureBuilder<List<BroadcastAlert>>(
        future: AdminService.listBroadcasts(activeOnly: true),
        builder: (context, snap) {
          final list = snap.data ?? const [];
          if (list.isEmpty) return const SizedBox.shrink();
          final b = list.first;
          return Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: b.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: b.color.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: b.color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'SIARAN ${b.severityLabel}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      b.regionName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: b.color),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(b.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(b.message, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Pintasan cepat ke Panel Admin di Beranda khusus jika akun login adalah Admin/Petugas.
class _AdminQuickStrip extends StatelessWidget {
  const _AdminQuickStrip();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppUser?>(
      valueListenable: authNotifier,
      builder: (context, user, _) {
        if (user == null || !user.isAdmin) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Card(
            color: const Color(0xFF0B2A4A),
            child: ListTile(
              leading: const Icon(Icons.admin_panel_settings,
                  color: Colors.white),
              title: Text(
                'Command Center (${user.role.label})',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Moderasi laporan, kelola admin & kirim siaran peringatan',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AdminScreen())),
            ),
          ),
        );
      },
    );
  }
}