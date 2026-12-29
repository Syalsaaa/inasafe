import 'package:flutter/material.dart';
import 'widgets/illustrations.dart' show Brand;

/// Gaya kartu, jarak, sudut membulat, dan target sentuh diatur di sini, bukan
/// per layar. Layar hanya menimpa warna bila memang bermakna (mis. status).
class AppTheme {
  static const radiusCard = 20.0;
  static const radiusControl = 16.0;
  static const radiusSheet = 28.0;

  /// Gradien utama (header Beranda): navy dalam ke biru.
  static const heroGradient = LinearGradient(
    colors: [Color(0xFF071C33), Brand.navy, Brand.navyLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Gradien tombol darurat (SOS).
  static const sosGradient = LinearGradient(
    colors: [Color(0xFFB71C1C), Brand.red, Color(0xFFEF5350)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Target sentuh minimum (dp) sesuai pedoman aksesibilitas Android.
  static const minTouch = 48.0;

  /// Lebar maksimum konten di tablet / layar lebar.
  static const maxContentWidth = 840.0;

  static ThemeData build(Brightness b) {
    final dark = b == Brightness.dark;
    // Identitas InaSafe: navy (kepercayaan), merah (darurat), oranye (waspada),
    // teal (informasi). Permukaan netral kebiruan agar teks mudah dibaca.
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.navyLight,
      brightness: b,
    ).copyWith(
      primary: dark ? const Color(0xFF8FC1F2) : Brand.navyMid,
      onPrimary: dark ? const Color(0xFF06223F) : Colors.white,
      secondary: dark ? const Color(0xFFFF8A80) : Brand.red,
      onSecondary: dark ? const Color(0xFF410002) : Colors.white,
      tertiary: dark ? const Color(0xFF4DB6AC) : Brand.teal,
      error: dark ? const Color(0xFFFF8A80) : Brand.red,
      surface: dark ? const Color(0xFF0E1621) : const Color(0xFFF5F8FC),
      surfaceContainerLowest:
          dark ? const Color(0xFF0A111A) : const Color(0xFFFFFFFF),
      surfaceContainerLow:
          dark ? const Color(0xFF152233) : const Color(0xFFFFFFFF),
    );
    final controlShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusControl));
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusCard),
      side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.6 : 0.55)),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
            color: scheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shadowColor: Brand.navy,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusControl)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, minTouch), shape: controlShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, minTouch), shape: controlShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(minTouch, minTouch)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(minTouch, minTouch)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard)),
        minVerticalPadding: 8,
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSheet)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(radiusSheet))),
        backgroundColor: scheme.surfaceContainerLowest,
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
            )),
      ),
    );
  }
}

/// Membatasi lebar konten di tablet supaya baris teks tetap nyaman dibaca.
class ContentWidth extends StatelessWidget {
  final Widget child;
  const ContentWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
          child: child,
        ),
      ),
    );
  }
}

/// Mengalikan ukuran tetap dengan skala font, supaya baris berukuran tetap
/// (chip, kartu kecil) tidak terpotong saat font diperbesar.
double scaled(BuildContext context, double base) =>
    base * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
