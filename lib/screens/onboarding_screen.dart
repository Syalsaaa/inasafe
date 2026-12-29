import 'package:flutter/material.dart';
import '../widgets/ui.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Page {
  final IconData icon;
  final List<Color> colors;
  final String title;
  final String text;
  const _Page(this.icon, this.colors, this.title, this.text);
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _pc = PageController();
  int _page = 0;

  // Ikon "melayang" pelan; dimatikan bila animasi dinonaktifkan sistem.
  late final AnimationController _bob = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat(reverse: true);

  static const _pages = [
    _Page(Icons.vibration, [Color(0xFFBF360C), Color(0xFFFF7043)],
        'Pantau Gempa Terkini',
        'Lihat informasi gempa terbaru langsung dari BMKG, lengkap dengan '
            'magnitudo, kedalaman, dan potensi tsunami.'),
    _Page(Icons.sos, [Color(0xFF7F0000), Color(0xFFE53935)],
        'Bantuan Darurat Cepat',
        'Satu tombol untuk menghubungi layanan darurat, membagikan lokasi '
            'ke keluargamu, dan membuka panduan keselamatan.'),
    _Page(Icons.shield, [Color(0xFF004D40), Color(0xFF26A69A)],
        'Siap Siaga Setiap Saat',
        'Siapkan tas siaga, simpan kontak darurat, dan pelajari langkah '
            'keselamatan sebelum bencana terjadi.\n\nLokasi hanya dipakai saat '
            'kamu menggunakan fitur yang membutuhkannya.'),
  ];

  @override
  void dispose() {
    _pc.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    final still = MediaQuery.disableAnimationsOf(context);
    final colors = _pages[_page].colors;

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: widget.onDone,
                  child: const Text('Lewati'),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pc,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    for (final p in _pages)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                                minHeight:
                                    MediaQuery.sizeOf(context).height * 0.6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 240,
                                  height: 240,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      const SeismicRings(
                                          center: Alignment.center,
                                          color: Colors.white),
                                      AnimatedBuilder(
                                        animation: _bob,
                                        builder: (_, child) =>
                                            Transform.translate(
                                          offset: Offset(
                                              0, still ? 0 : -8 * _bob.value),
                                          child: child,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(30),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white
                                                .withValues(alpha: 0.2),
                                            border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.6),
                                                width: 2),
                                          ),
                                          child: Icon(p.icon,
                                              size: 76, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Text(p.title,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900)),
                                const SizedBox(height: 14),
                                Text(p.text,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge
                                        ?.copyWith(
                                            color: Colors.white,
                                            height: 1.4)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.all(4),
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: colors.first,
                      textStyle: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    onPressed: last
                        ? widget.onDone
                        : () => _pc.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut),
                    child: Text(last ? 'Mulai' : 'Lanjut'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
