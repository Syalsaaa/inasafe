import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';

/// Warna khas tiap jenis bencana (dipakai chip, ikon, dan aksen kartu).
extension DisasterTypeColor on DisasterType {
  Color get color => switch (this) {
        DisasterType.banjir => const Color(0xFF1E88E5),
        DisasterType.gempa => const Color(0xFFEF6C00),
        DisasterType.longsor => const Color(0xFF8D6E63),
        DisasterType.tsunami => const Color(0xFF00838F),
        DisasterType.erupsi => const Color(0xFFD84315),
        DisasterType.kebakaran => const Color(0xFFC62828),
        DisasterType.lainnya => const Color(0xFF607D8B),
      };
}

/// Ikon putih di atas kotak bergradien dengan bayangan lembut.
class GradientIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double radius;
  const GradientIcon(this.icon, this.color,
      {super.key, this.size = 46, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(color);
    final dark = hsl
        .withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0))
        .toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [color, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Judul bagian dengan garis aksen, subjudul, dan aksi opsional.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Row(children: [
        Container(
          width: 5,
          height: subtitle == null ? 20 : 34,
          decoration: BoxDecoration(
            color: t.colorScheme.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: t.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              if (subtitle != null)
                Text(subtitle!,
                    style: t.textTheme.bodySmall
                        ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Muncul dengan memudar dan naik sedikit. Dilewati bila pengguna mematikan
/// animasi di pengaturan aksesibilitas.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  const FadeSlideIn(
      {super.key, required this.child, this.delay = Duration.zero});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _curve =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
            .animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Lingkaran konsentris yang merambat pelan seperti gelombang seismik.
class SeismicRings extends StatefulWidget {
  final Alignment center;
  final Color color;
  const SeismicRings(
      {super.key,
      this.center = const Alignment(0.95, -0.9),
      this.color = Colors.white});

  @override
  State<SeismicRings> createState() => _SeismicRingsState();
}

class _SeismicRingsState extends State<SeismicRings>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 7));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c.stop();
      _started = false;
    } else if (!_started) {
      _c.repeat();
      _started = true;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            painter: _RingsPainter(
                _c.isAnimating ? _c.value : 0.35, widget.center, widget.color),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  final double t;
  final Alignment center;
  final Color color;
  _RingsPainter(this.t, this.center, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = center.alongSize(size);
    final maxR = math.max(size.width, size.height) * 0.85;
    for (var i = 0; i < 4; i++) {
      final p = (t + i / 4) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: 0.16 * (1 - p));
      canvas.drawCircle(c, 30 + maxR * p, paint);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t;
}

/// Cincin kemajuan beranimasi dengan isi di tengah.
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final Color color;
  final Widget child;
  const ProgressRing(
      {super.key,
      required this.value,
      required this.child,
      this.size = 64,
      this.color = const Color(0xFF2E7D32)});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: 7,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Logo, header bermotif, dan AppBar gradien
// =====================================================================

/// Lambang InaSafe: perisai (perlindungan) + pin lokasi (berbasis lokasi) +
/// palang merah di dalam pin (tanggap darurat). Koordinat mengikuti kotak 512x512
/// yang sama dengan assets/branding/*.svg, jadi ikon peluncur dan logo di dalam
/// aplikasi identik.
Path inaShieldPath() => Path()
  ..moveTo(256, 40)
  ..lineTo(430, 100)
  ..lineTo(430, 250)
  ..cubicTo(430, 365, 350, 440, 256, 478)
  ..cubicTo(162, 440, 82, 365, 82, 250)
  ..lineTo(82, 100)
  ..close();

Path inaPinPath() => Path()
  ..moveTo(256, 345)
  ..cubicTo(215, 300, 178, 262, 178, 215)
  ..arcToPoint(const Offset(334, 215),
      radius: const Radius.circular(78), largeArc: true, clockwise: true)
  ..cubicTo(334, 262, 297, 300, 256, 345)
  ..close();

class _LogoPainter extends CustomPainter {
  final bool onDark;
  const _LogoPainter(this.onDark);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.scale(s.width / 512, s.height / 512);
    final shield = inaShieldPath();
    canvas.drawShadow(shield, Colors.black54, 6, true);
    final rect = const Rect.fromLTWH(82, 40, 348, 438);
    // Identitas perisai merah InaSafe agar konsisten di latar terang maupun gelap.
    canvas.drawPath(
      shield,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEF5350), Color(0xFFD32F2F), Color(0xFFB71C1C)],
        ).createShader(rect),
    );
    // Garis dalam putih tipis supaya perisai terlihat berlapis.
    canvas.drawPath(
      Path()
        ..moveTo(256, 70)
        ..lineTo(404, 120)
        ..lineTo(404, 250)
        ..cubicTo(404, 350, 335, 415, 256, 448)
        ..cubicTo(177, 415, 108, 350, 108, 250)
        ..lineTo(108, 120)
        ..close(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.drawPath(inaPinPath(), Paint()..color = Colors.white);
    final cross = Paint()..color = const Color(0xFFD32F2F);
    canvas.drawRRect(
        RRect.fromLTRBR(226, 203, 286, 227, const Radius.circular(5)), cross);
    canvas.drawRRect(
        RRect.fromLTRBR(244, 185, 268, 245, const Radius.circular(5)), cross);
    // Titik jejak di bawah pin (menandai "lokasi kamu").
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(256, 372), width: 70, height: 14),
        Paint()..color = Colors.white.withValues(alpha: 0.35));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter o) => o.onDark != onDark;
}

/// Logo InaSafe (lambang saja). [onDark]/[onRed] true: versi untuk latar gelap
/// atau berwarna (perisai terang, pin navy).
class AppLogo extends StatelessWidget {
  final double size;
  final bool onRed;
  final bool onDark;
  const AppLogo(
      {super.key, this.size = 72, this.onRed = false, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo InaSafe',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter(onRed || onDark)),
      ),
    );
  }
}

/// Logo utama: lambang + tulisan "InaSafe" (+ tagline opsional).
class AppLogoWordmark extends StatelessWidget {
  final double height;
  final bool onDark;
  final bool tagline;
  const AppLogoWordmark(
      {super.key, this.height = 44, this.onDark = false, this.tagline = false});

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : const Color(0xFF0B2A4A);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AppLogo(size: height, onDark: onDark),
      SizedBox(width: height * .25),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Ina', style: TextStyle(color: fg)),
              const TextSpan(
                  text: 'Safe', style: TextStyle(color: Color(0xFFE53935))),
            ]),
            style: TextStyle(
                fontSize: height * .5,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                height: 1.05),
          ),
          if (tagline)
            Text('Siaga Bencana & Tanggap Darurat',
                style: TextStyle(
                    fontSize: height * .22,
                    color: fg.withValues(alpha: 0.75),
                    fontWeight: FontWeight.w600)),
        ],
      ),
    ]);
  }
}

/// Motif lingkaran konsentris tipis (statis) untuk latar header.
class HeaderPattern extends StatelessWidget {
  const HeaderPattern({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _PatternPainter(), size: Size.infinite);
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width * 0.92, s.height * 0.1);
    for (var i = 1; i <= 5; i++) {
      canvas.drawCircle(
          c,
          s.height * (0.5 + i * 0.45),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.12 - i * 0.015));
    }
    canvas.drawCircle(Offset(s.width * 0.08, s.height * 1.1), s.height * 0.8,
        Paint()..color = Colors.white.withValues(alpha: 0.06));
  }

  @override
  bool shouldRepaint(_PatternPainter o) => false;
}

class _ThemedBottom extends StatelessWidget implements PreferredSizeWidget {
  final PreferredSizeWidget child;
  const _ThemedBottom(this.child);

  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Theme(
      data: t.copyWith(
        tabBarTheme: t.tabBarTheme.copyWith(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          dividerColor: Colors.transparent,
        ),
      ),
      child: child,
    );
  }
}

/// AppBar merah bergradien dengan motif, dipakai di semua layar.
class GradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final PreferredSizeWidget? bottom;
  const GradientAppBar(
      {super.key, this.title, this.actions, this.leading, this.bottom});

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      bottom: bottom == null ? null : _ThemedBottom(bottom!),
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(
          color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      backgroundColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF071C33), Color(0xFF0B2A4A), Color(0xFF1F5A96)],
          ),
        ),
        child: HeaderPattern(),
      ),
    );
  }
}
