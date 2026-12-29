import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Warna identitas InaSafe. Dipakai di seluruh aplikasi (theme.dart juga
/// merujuk ke sini) supaya palet tetap satu: navy, merah darurat, oranye
/// waspada, teal informasi.
class Brand {
  static const navy = Color(0xFF0B2A4A);
  static const navyMid = Color(0xFF123E6B);
  static const navyLight = Color(0xFF1F5A96);
  static const red = Color(0xFFD32F2F);
  static const orange = Color(0xFFF57C00);
  static const teal = Color(0xFF00897B);
  static const sky = Color(0xFF4FC3F7);
  static const ink = Color(0xFF10223A);
}

enum IllustrationKind {
  flood,
  earthquake,
  volcano,
  landslide,
  tsunami,
  fire,
  hospital,
  family,
  weather,
  air,
  firstAid,
  guide,
  report,
  profile,
  map,
  facility,
  emergency,
  checklist,
  verified,
  location,
  settings,
  empty,
}

/// Gradien latar yang cocok untuk tiap ilustrasi.
List<Color> illustrationColors(IllustrationKind k) => switch (k) {
      IllustrationKind.flood => const [Color(0xFF0B3C6E), Color(0xFF1E88E5)],
      IllustrationKind.tsunami => const [Color(0xFF053A47), Color(0xFF00838F)],
      IllustrationKind.earthquake => const [Color(0xFF4A2A0B), Color(0xFFEF6C00)],
      IllustrationKind.volcano => const [Color(0xFF3B1209), Color(0xFFD84315)],
      IllustrationKind.landslide => const [Color(0xFF3E2B22), Color(0xFF8D6E63)],
      IllustrationKind.fire => const [Color(0xFF5A0F0F), Color(0xFFD32F2F)],
      IllustrationKind.hospital ||
      IllustrationKind.firstAid ||
      IllustrationKind.facility =>
        const [Color(0xFF7F1414), Color(0xFFE53935)],
      IllustrationKind.emergency => const [Color(0xFF6B0F0F), Color(0xFFD32F2F)],
      IllustrationKind.air ||
      IllustrationKind.weather =>
        const [Color(0xFF0B2A4A), Color(0xFF1F5A96)],
      IllustrationKind.family ||
      IllustrationKind.checklist =>
        const [Color(0xFF0A4D3C), Color(0xFF00897B)],
      _ => const [Color(0xFF0B2A4A), Color(0xFF1F5A96)],
    };

/// Spanduk bergambar: latar bergradien, ilustrasi vektor di kanan, teks di kiri.
/// Seluruh gambar digambar dengan kode (tanpa berkas gambar), jadi ringan,
/// tajam di semua ukuran layar, dan bebas masalah lisensi.
class IllustrationBanner extends StatelessWidget {
  final IllustrationKind kind;
  final String title;
  final String? subtitle;
  final double height;
  final Widget? action;
  const IllustrationBanner({
    super.key,
    required this.kind,
    required this.title,
    this.subtitle,
    this.height = 132,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = illustrationColors(kind);
    return Semantics(
      container: true,
      label: title,
      child: Container(
        // Tinggi minimal (bukan tetap) supaya banner ikut membesar saat
        // ukuran font sistem besar / layar sempit -> tidak ada "BOTTOM OVERFLOWED".
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
              colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Stack(children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: height * 1.35,
            child: ExcludeSemantics(
              child: CustomPaint(painter: IllustrationPainter(kind)),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            height: 1.15,
                            fontWeight: FontWeight.w900)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(subtitle!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5, height: 1.3)),
                    ],
                    if (action != null) ...[const SizedBox(height: 8), action!],
                  ],
                ),
              ),
              SizedBox(width: height * 0.9),
            ]),
          ),
          ),
        ]),
      ),
    );
  }
}

/// Ilustrasi untuk keadaan kosong / galat (di tengah halaman).
class EmptyState extends StatelessWidget {
  final IllustrationKind kind;
  final String title;
  final String? message;
  final List<Widget> actions;
  const EmptyState({
    super.key,
    this.kind = IllustrationKind.empty,
    required this.title,
    this.message,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 150,
            height: 120,
            child: ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                      colors: illustrationColors(kind),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: CustomPaint(painter: IllustrationPainter(kind)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, height: 1.35)),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: actions),
          ],
        ]),
      ),
    );
  }
}

/// Painter ilustrasi. Semua koordinat relatif terhadap ukuran kanvas.
class IllustrationPainter extends CustomPainter {
  final IllustrationKind kind;
  const IllustrationPainter(this.kind);

  static final _white = Paint()..color = Colors.white;

  Paint _p(Color c, [double a = 1]) => Paint()..color = c.withValues(alpha: a);

  Paint _stroke(Color c, double w, [double a = 1]) => Paint()
    ..color = c.withValues(alpha: a)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size s) {
    // Lingkaran lembut latar.
    canvas.drawCircle(Offset(s.width * .72, s.height * .42), s.height * .55,
        _p(Colors.white, .08));
    canvas.drawCircle(Offset(s.width * .9, s.height * .85), s.height * .35,
        _p(Colors.white, .06));
    switch (kind) {
      case IllustrationKind.flood:
        _flood(canvas, s);
      case IllustrationKind.tsunami:
        _tsunami(canvas, s);
      case IllustrationKind.earthquake:
        _earthquake(canvas, s);
      case IllustrationKind.volcano:
        _volcano(canvas, s);
      case IllustrationKind.landslide:
        _landslide(canvas, s);
      case IllustrationKind.fire:
        _fire(canvas, s);
      case IllustrationKind.hospital:
        _hospital(canvas, s);
      case IllustrationKind.firstAid:
        _firstAid(canvas, s);
      case IllustrationKind.family:
        _family(canvas, s);
      case IllustrationKind.weather:
        _weather(canvas, s);
      case IllustrationKind.air:
        _air(canvas, s);
      case IllustrationKind.guide:
        _guide(canvas, s);
      case IllustrationKind.report:
        _report(canvas, s);
      case IllustrationKind.profile:
        _profile(canvas, s);
      case IllustrationKind.map:
        _map(canvas, s);
      case IllustrationKind.location:
      case IllustrationKind.facility:
        _facility(canvas, s);
      case IllustrationKind.emergency:
        _emergency(canvas, s);
      case IllustrationKind.checklist:
        _checklist(canvas, s);
      case IllustrationKind.verified:
        _verified(canvas, s);
      case IllustrationKind.settings:
        _settings(canvas, s);
      case IllustrationKind.empty:
        _empty(canvas, s);
    }
  }

  // ---- bantu ----
  Path _wave(Size s, double y, double amp, double phase, {double periods = 2}) {
    final path = Path()..moveTo(0, s.height);
    path.lineTo(0, y);
    const steps = 40;
    for (var i = 0; i <= steps; i++) {
      final x = s.width * i / steps;
      final yy = y + amp * math.sin(i / steps * periods * 2 * math.pi + phase);
      path.lineTo(x, yy);
    }
    path.lineTo(s.width, s.height);
    path.close();
    return path;
  }

  void _house(Canvas c, Offset base, double w, double h, Color wall, Color roof) {
    final body = Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h);
    c.drawRect(body, _p(wall));
    final r = Path()
      ..moveTo(base.dx - w * .62, base.dy - h)
      ..lineTo(base.dx, base.dy - h - h * .55)
      ..lineTo(base.dx + w * .62, base.dy - h)
      ..close();
    c.drawPath(r, _p(roof));
    c.drawRect(
        Rect.fromLTWH(base.dx - w * .12, base.dy - h * .55, w * .24, h * .55),
        _p(Colors.black, .25));
  }

  void _cross(Canvas c, Offset ctr, double a, Paint paint) {
    final w = a * .34;
    final r = Radius.circular(a * .08);
    c.drawRRect(RRect.fromLTRBR(ctr.dx - w, ctr.dy - a, ctr.dx + w, ctr.dy + a, r), paint);
    c.drawRRect(RRect.fromLTRBR(ctr.dx - a, ctr.dy - w, ctr.dx + a, ctr.dy + w, r), paint);
  }

  void _person(Canvas c, Offset base, double h, Color col) {
    c.drawCircle(Offset(base.dx, base.dy - h * .82), h * .16, _p(col));
    final body = RRect.fromLTRBR(base.dx - h * .17, base.dy - h * .62,
        base.dx + h * .17, base.dy, Radius.circular(h * .14));
    c.drawRRect(body, _p(col));
  }

  // ---- adegan ----
  void _flood(Canvas c, Size s) {
    _house(c, Offset(s.width * .62, s.height * .78), s.width * .22, s.height * .3,
        const Color(0xFFFFE0B2), const Color(0xFFBF360C));
    c.drawPath(_wave(s, s.height * .66, 5, 0), _p(const Color(0xFF64B5F6), .75));
    c.drawPath(_wave(s, s.height * .74, 6, 1.6), _p(const Color(0xFF1976D2), .85));
    c.drawPath(_wave(s, s.height * .84, 5, 3.1), _p(const Color(0xFF0D47A1), .9));
    for (var i = 0; i < 5; i++) {
      c.drawCircle(Offset(s.width * (.12 + i * .08), s.height * (.18 + (i % 3) * .1)),
          3, _p(Colors.white, .5));
    }
  }

  void _tsunami(Canvas c, Size s) {
    final p = Path()
      ..moveTo(0, s.height)
      ..lineTo(0, s.height * .6)
      ..cubicTo(s.width * .25, s.height * .55, s.width * .35, s.height * .1,
          s.width * .6, s.height * .12)
      ..cubicTo(s.width * .85, s.height * .14, s.width * .8, s.height * .4,
          s.width * .62, s.height * .38)
      ..cubicTo(s.width * .7, s.height * .5, s.width * .85, s.height * .6,
          s.width, s.height * .62)
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(p, _p(const Color(0xFF80DEEA), .85));
    c.drawPath(_wave(s, s.height * .8, 5, .5), _p(const Color(0xFF006064), .9));
  }

  void _earthquake(Canvas c, Size s) {
    final ground = Path()
      ..moveTo(0, s.height * .8)
      ..lineTo(s.width * .42, s.height * .8)
      ..lineTo(s.width * .5, s.height * .9)
      ..lineTo(s.width * .46, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(ground, _p(const Color(0xFF3E2723)));
    final ground2 = Path()
      ..moveTo(s.width, s.height * .74)
      ..lineTo(s.width * .56, s.height * .74)
      ..lineTo(s.width * .52, s.height * .9)
      ..lineTo(s.width * .56, s.height)
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(ground2, _p(const Color(0xFF4E342E)));
    c.save();
    c.translate(s.width * .3, s.height * .8);
    c.rotate(-.08);
    c.drawRect(Rect.fromLTWH(-s.width * .09, -s.height * .42, s.width * .18, s.height * .42),
        _p(const Color(0xFFFFCC80)));
    c.restore();
    c.save();
    c.translate(s.width * .75, s.height * .74);
    c.rotate(.1);
    c.drawRect(Rect.fromLTWH(-s.width * .08, -s.height * .3, s.width * .16, s.height * .3),
        _p(const Color(0xFFFFE0B2)));
    c.restore();
    final w = Path()..moveTo(s.width * .05, s.height * .3);
    for (var i = 1; i <= 12; i++) {
      w.lineTo(s.width * (.05 + i * .075),
          s.height * (.3 + (i.isEven ? -.12 : .12) * (1 - (i - 6).abs() / 7)));
    }
    c.drawPath(w, _stroke(Colors.white, 3, .85));
  }

  void _volcano(Canvas c, Size s) {
    final m = Path()
      ..moveTo(s.width * .08, s.height)
      ..lineTo(s.width * .46, s.height * .38)
      ..lineTo(s.width * .56, s.height * .38)
      ..lineTo(s.width * .96, s.height)
      ..close();
    c.drawPath(m, _p(const Color(0xFF4E342E)));
    final lava = Path()
      ..moveTo(s.width * .46, s.height * .38)
      ..lineTo(s.width * .56, s.height * .38)
      ..lineTo(s.width * .6, s.height * .62)
      ..lineTo(s.width * .52, s.height * .52)
      ..lineTo(s.width * .45, s.height * .7)
      ..close();
    c.drawPath(lava, _p(const Color(0xFFFFAB00)));
    for (var i = 0; i < 4; i++) {
      c.drawCircle(Offset(s.width * (.5 + i * .04), s.height * (.3 - i * .08)),
          s.height * (.07 + i * .025), _p(Colors.white, .35 - i * .05));
    }
  }

  void _landslide(Canvas c, Size s) {
    final slope = Path()
      ..moveTo(0, s.height * .3)
      ..lineTo(s.width, s.height * .85)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(slope, _p(const Color(0xFF5D4037)));
    for (var i = 0; i < 5; i++) {
      c.drawCircle(Offset(s.width * (.35 + i * .1), s.height * (.5 + i * .09)),
          s.height * (.06 + (i % 2) * .03), _p(const Color(0xFFBCAAA4)));
    }
    c.drawPath(
        Path()
          ..moveTo(s.width * .1, s.height * .42)
          ..lineTo(s.width * .3, s.height * .53),
        _stroke(Colors.white, 3, .7));
  }

  void _fire(Canvas c, Size s) {
    void flame(double cx, double base, double h, Color col) {
      final p = Path()
        ..moveTo(cx, base)
        ..cubicTo(cx - h * .5, base - h * .2, cx - h * .3, base - h * .65, cx,
            base - h)
        ..cubicTo(cx + h * .1, base - h * .6, cx + h * .5, base - h * .5,
            cx + h * .4, base - h * .2)
        ..cubicTo(cx + h * .3, base, cx, base, cx, base)
        ..close();
      c.drawPath(p, _p(col));
    }

    flame(s.width * .5, s.height * .92, s.height * .85, const Color(0xFFFF7043));
    flame(s.width * .62, s.height * .92, s.height * .6, const Color(0xFFFFA726));
    flame(s.width * .5, s.height * .92, s.height * .45, const Color(0xFFFFEE58));
  }

  void _hospital(Canvas c, Size s) {
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .28, s.height * .3, s.width * .46, s.height * .62),
            const Radius.circular(10)),
        _p(Colors.white, .95));
    _cross(c, Offset(s.width * .51, s.height * .5), s.height * .17,
        _p(const Color(0xFFD32F2F)));
    for (var i = 0; i < 3; i++) {
      c.drawRect(
          Rect.fromLTWH(s.width * (.33 + i * .13), s.height * .72, s.width * .07, s.height * .1),
          _p(const Color(0xFF90CAF9)));
    }
    final pulse = Path()
      ..moveTo(s.width * .02, s.height * .18)
      ..lineTo(s.width * .2, s.height * .18)
      ..lineTo(s.width * .26, s.height * .08)
      ..lineTo(s.width * .32, s.height * .26)
      ..lineTo(s.width * .38, s.height * .18)
      ..lineTo(s.width * .55, s.height * .18);
    c.drawPath(pulse, _stroke(Colors.white, 2.5, .8));
  }

  void _firstAid(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(s.width * .3, s.height * .3, s.width * .44, s.height * .56),
        const Radius.circular(14));
    c.drawRRect(r, _p(Colors.white));
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .42, s.height * .2, s.width * .2, s.height * .14),
            const Radius.circular(6)),
        _stroke(Colors.white, 4));
    _cross(c, Offset(s.width * .52, s.height * .58), s.height * .16,
        _p(const Color(0xFFD32F2F)));
  }

  void _family(Canvas c, Size s) {
    _house(c, Offset(s.width * .5, s.height * .62), s.width * .5, s.height * .3,
        const Color(0xFFFFF3E0), const Color(0xFFFFB74D));
    _person(c, Offset(s.width * .3, s.height * .95), s.height * .5, Colors.white);
    _person(c, Offset(s.width * .46, s.height * .95), s.height * .55, const Color(0xFFFFCC80));
    _person(c, Offset(s.width * .62, s.height * .95), s.height * .34, const Color(0xFF80CBC4));
    _person(c, Offset(s.width * .74, s.height * .95), s.height * .44, Colors.white);
  }

  void _weather(Canvas c, Size s) {
    c.drawCircle(Offset(s.width * .42, s.height * .34), s.height * .2,
        _p(const Color(0xFFFFCA28)));
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      c.drawLine(
          Offset(s.width * .42 + math.cos(a) * s.height * .27,
              s.height * .34 + math.sin(a) * s.height * .27),
          Offset(s.width * .42 + math.cos(a) * s.height * .35,
              s.height * .34 + math.sin(a) * s.height * .35),
          _stroke(const Color(0xFFFFCA28), 3));
    }
    _cloud(c, Offset(s.width * .62, s.height * .56), s.height * .42, Colors.white);
    for (var i = 0; i < 4; i++) {
      c.drawLine(Offset(s.width * (.5 + i * .07), s.height * .78),
          Offset(s.width * (.48 + i * .07), s.height * .9),
          _stroke(const Color(0xFF81D4FA), 3));
    }
  }

  void _cloud(Canvas c, Offset ctr, double w, Color col) {
    final p = _p(col);
    c.drawCircle(ctr + Offset(-w * .25, 0), w * .22, p);
    c.drawCircle(ctr + Offset(0, -w * .12), w * .28, p);
    c.drawCircle(ctr + Offset(w * .27, 0), w * .2, p);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: ctr + Offset(0, w * .06), width: w * .8, height: w * .24),
            Radius.circular(w * .12)),
        p);
  }

  void _air(Canvas c, Size s) {
    _cloud(c, Offset(s.width * .5, s.height * .4), s.height * .5, Colors.white70);
    final rnd = math.Random(7);
    for (var i = 0; i < 18; i++) {
      c.drawCircle(
          Offset(s.width * (.15 + rnd.nextDouble() * .7),
              s.height * (.2 + rnd.nextDouble() * .65)),
          1.5 + rnd.nextDouble() * 2.5,
          _p(Colors.white, .35 + rnd.nextDouble() * .4));
    }
    for (var i = 0; i < 3; i++) {
      final y = s.height * (.62 + i * .1);
      c.drawPath(
          Path()
            ..moveTo(s.width * .15, y)
            ..cubicTo(s.width * .35, y - 10, s.width * .5, y + 10, s.width * .8, y),
          _stroke(Colors.white, 2.5, .6));
    }
  }

  void _guide(Canvas c, Size s) {
    final left = Path()
      ..moveTo(s.width * .5, s.height * .3)
      ..lineTo(s.width * .2, s.height * .24)
      ..lineTo(s.width * .2, s.height * .76)
      ..lineTo(s.width * .5, s.height * .82)
      ..close();
    final right = Path()
      ..moveTo(s.width * .5, s.height * .3)
      ..lineTo(s.width * .8, s.height * .24)
      ..lineTo(s.width * .8, s.height * .76)
      ..lineTo(s.width * .5, s.height * .82)
      ..close();
    c.drawPath(left, _p(Colors.white, .95));
    c.drawPath(right, _p(const Color(0xFFE3F2FD)));
    for (var i = 0; i < 4; i++) {
      final y = s.height * (.38 + i * .09);
      c.drawLine(Offset(s.width * .26, y), Offset(s.width * .44, y + 3),
          _stroke(Brand.navyLight, 2, .6));
      c.drawLine(Offset(s.width * .56, y + 3), Offset(s.width * .74, y),
          _stroke(Brand.navyLight, 2, .6));
    }
    _shield(c, Offset(s.width * .5, s.height * .2), s.height * .2, const Color(0xFFD32F2F));
  }

  void _shield(Canvas c, Offset ctr, double r, Color col) {
    final p = Path()
      ..moveTo(ctr.dx, ctr.dy - r)
      ..lineTo(ctr.dx + r * .85, ctr.dy - r * .6)
      ..lineTo(ctr.dx + r * .85, ctr.dy + r * .1)
      ..quadraticBezierTo(ctr.dx + r * .8, ctr.dy + r * .75, ctr.dx, ctr.dy + r)
      ..quadraticBezierTo(ctr.dx - r * .8, ctr.dy + r * .75, ctr.dx - r * .85, ctr.dy + r * .1)
      ..lineTo(ctr.dx - r * .85, ctr.dy - r * .6)
      ..close();
    c.drawPath(p, _p(col));
  }

  void _report(Canvas c, Size s) {
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .28, s.height * .16, s.width * .4, s.height * .72),
            const Radius.circular(12)),
        _p(Colors.white));
    for (var i = 0; i < 4; i++) {
      c.drawLine(Offset(s.width * .34, s.height * (.34 + i * .12)),
          Offset(s.width * .6, s.height * (.34 + i * .12)),
          _stroke(Brand.navyLight, 3, .5));
    }
    _pin(c, Offset(s.width * .68, s.height * .62), s.height * .22, const Color(0xFFD32F2F));
  }

  void _pin(Canvas c, Offset tip, double h, Color col) {
    final r = h * .36;
    final ctr = Offset(tip.dx, tip.dy - h + r);
    final p = Path()
      ..moveTo(tip.dx, tip.dy)
      ..cubicTo(tip.dx - r * 1.6, tip.dy - h * .45, tip.dx - r, ctr.dy - r, ctr.dx,
          ctr.dy - r)
      ..cubicTo(tip.dx + r, ctr.dy - r, tip.dx + r * 1.6, tip.dy - h * .45, tip.dx,
          tip.dy)
      ..close();
    c.drawPath(p, _p(col));
    c.drawCircle(ctr, r * .45, _white);
  }

  void _profile(Canvas c, Size s) {
    _shield(c, Offset(s.width * .5, s.height * .5), s.height * .4, Colors.white);
    c.drawCircle(Offset(s.width * .5, s.height * .42), s.height * .1, _p(Brand.navy));
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .41, s.height * .54, s.width * .18, s.height * .16),
            const Radius.circular(10)),
        _p(Brand.navy));
  }

  void _map(Canvas c, Size s) {
    final a = Offset(s.width * .2, s.height * .3);
    final fold = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(s.width * .4, s.height * .24)
      ..lineTo(s.width * .6, s.height * .32)
      ..lineTo(s.width * .8, s.height * .26)
      ..lineTo(s.width * .8, s.height * .78)
      ..lineTo(s.width * .6, s.height * .84)
      ..lineTo(s.width * .4, s.height * .76)
      ..lineTo(s.width * .2, s.height * .82)
      ..close();
    c.drawPath(fold, _p(Colors.white, .92));
    c.drawLine(Offset(s.width * .4, s.height * .24), Offset(s.width * .4, s.height * .76),
        _stroke(Brand.navyLight, 1.5, .4));
    c.drawLine(Offset(s.width * .6, s.height * .32), Offset(s.width * .6, s.height * .84),
        _stroke(Brand.navyLight, 1.5, .4));
    c.drawPath(
        Path()
          ..moveTo(s.width * .24, s.height * .7)
          ..quadraticBezierTo(s.width * .5, s.height * .4, s.width * .76, s.height * .6),
        _stroke(Brand.teal, 3, .8));
    _pin(c, Offset(s.width * .56, s.height * .62), s.height * .3, const Color(0xFFD32F2F));
  }

  void _facility(Canvas c, Size s) {
    final ctr = Offset(s.width * .5, s.height * .6);
    for (var i = 1; i <= 3; i++) {
      c.drawCircle(ctr, s.height * .14 * i, _stroke(Colors.white, 2, .45 - i * .1));
    }
    _pin(c, Offset(s.width * .5, s.height * .66), s.height * .48, const Color(0xFFD32F2F));
    _cross(c, Offset(s.width * .5, s.height * .4), s.height * .06, _white);
  }

  void _emergency(Canvas c, Size s) {
    final ctr = Offset(s.width * .5, s.height * .62);
    c.drawArc(Rect.fromCenter(center: ctr, width: s.height * .6, height: s.height * .6),
        math.pi, math.pi, true, _p(const Color(0xFFFF8A80)));
    c.drawRect(Rect.fromLTWH(ctr.dx - s.height * .36, ctr.dy, s.height * .72, s.height * .12),
        _p(Colors.white));
    for (var i = 0; i < 5; i++) {
      final a = math.pi + (i + 1) * math.pi / 6;
      c.drawLine(
          ctr + Offset(math.cos(a) * s.height * .38, math.sin(a) * s.height * .38),
          ctr + Offset(math.cos(a) * s.height * .52, math.sin(a) * s.height * .52),
          _stroke(Colors.white, 3, .8));
    }
  }

  void _checklist(Canvas c, Size s) {
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .3, s.height * .22, s.width * .4, s.height * .68),
            const Radius.circular(20)),
        _p(Colors.white));
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s.width * .36, s.height * .52, s.width * .28, s.height * .22),
            const Radius.circular(8)),
        _p(Brand.teal, .5));
    final ck = Path()
      ..moveTo(s.width * .4, s.height * .38)
      ..lineTo(s.width * .47, s.height * .45)
      ..lineTo(s.width * .6, s.height * .3);
    c.drawPath(ck, _stroke(Brand.teal, 4));
  }

  void _verified(Canvas c, Size s) {
    _shield(c, Offset(s.width * .5, s.height * .5), s.height * .4, Colors.white);
    final ck = Path()
      ..moveTo(s.width * .4, s.height * .5)
      ..lineTo(s.width * .47, s.height * .58)
      ..lineTo(s.width * .61, s.height * .4);
    c.drawPath(ck, _stroke(Brand.teal, 5));
  }

  void _settings(Canvas c, Size s) {
    final ctr = Offset(s.width * .5, s.height * .5);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      c.drawCircle(ctr + Offset(math.cos(a) * s.height * .3, math.sin(a) * s.height * .3),
          s.height * .07, _p(Colors.white));
    }
    c.drawCircle(ctr, s.height * .26, _p(Colors.white));
    c.drawCircle(ctr, s.height * .11, _p(Brand.navy));
  }

  void _empty(Canvas c, Size s) {
    final box = Path()
      ..moveTo(s.width * .3, s.height * .42)
      ..lineTo(s.width * .5, s.height * .32)
      ..lineTo(s.width * .7, s.height * .42)
      ..lineTo(s.width * .7, s.height * .7)
      ..lineTo(s.width * .5, s.height * .8)
      ..lineTo(s.width * .3, s.height * .7)
      ..close();
    c.drawPath(box, _p(Colors.white, .9));
    c.drawLine(Offset(s.width * .3, s.height * .42), Offset(s.width * .5, s.height * .52),
        _stroke(Brand.navyLight, 2, .6));
    c.drawLine(Offset(s.width * .7, s.height * .42), Offset(s.width * .5, s.height * .52),
        _stroke(Brand.navyLight, 2, .6));
    c.drawLine(Offset(s.width * .5, s.height * .52), Offset(s.width * .5, s.height * .8),
        _stroke(Brand.navyLight, 2, .6));
  }

  @override
  bool shouldRepaint(IllustrationPainter old) => old.kind != kind;
}

/// Pemetaan jenis bencana -> ilustrasi.
IllustrationKind illustrationForDisaster(String name) => switch (name) {
      'banjir' => IllustrationKind.flood,
      'gempa' => IllustrationKind.earthquake,
      'longsor' => IllustrationKind.landslide,
      'tsunami' => IllustrationKind.tsunami,
      'erupsi' => IllustrationKind.volcano,
      'kebakaran' => IllustrationKind.fire,
      _ => IllustrationKind.guide,
    };
