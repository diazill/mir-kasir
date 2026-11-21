import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Token jarak (kelipatan 4/8).
class Space {
  Space._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

/// Token sudut (M3 Expressive: kontainer 16–28, tombol pill).
class Radii {
  Radii._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
}

/// Tinggi minimum tombol utama. PRD: tombol besar, nyaman satu tangan.
const double kButtonHeight = 56;

/// Kurva "emphasized" Material 3.
const Curve kEmphasized = Cubic(0.2, 0, 0, 1);

/// Angka harga: digit sama lebar supaya total tidak bergeser saat berubah.
const List<FontFeature> kTabularFigures = [FontFeature.tabularFigures()];

class AppTheme {
  AppTheme._();

  static const ColorScheme scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondaryContainer,
    onSecondaryContainer: AppColors.onSecondaryContainer,
    tertiary: AppColors.tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.tertiaryContainer,
    onTertiaryContainer: AppColors.onTertiaryContainer,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorContainer,
    onErrorContainer: AppColors.onErrorContainer,
    surface: AppColors.surface,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    surfaceContainerLowest: AppColors.surfaceLowest,
    surfaceContainerLow: AppColors.surfaceLow,
    surfaceContainer: AppColors.surfaceMid,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainerHighest: AppColors.surfaceHighest,
    surfaceTint: Colors.transparent,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,
    inverseSurface: Color(0xFF253029),
    onInverseSurface: Color(0xFFEDF3EC),
    inversePrimary: Color(0xFF8FD8A6),
  );

  /// Satu-satunya tema. Sengaja selalu terang: mudah dibaca di toko
  /// dan untuk pengguna lanjut usia.
  static ThemeData get light {
    const cs = scheme;
    final base = ThemeData(colorScheme: cs, useMaterial3: true);
    const pill = StadiumBorder();
    final rMd = BorderRadius.circular(Radii.md);

    final text = base.textTheme
        .copyWith(
          displaySmall: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -0.5),
          headlineMedium: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.3),
          headlineSmall: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          titleLarge: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          titleMedium: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          titleSmall: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          bodyLarge: const TextStyle(fontSize: 18, height: 1.4),
          bodyMedium: const TextStyle(fontSize: 16, height: 1.4),
          bodySmall: const TextStyle(fontSize: 15, height: 1.35),
          labelLarge: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          labelMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          labelSmall: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.2),
        )
        .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);

    return base.copyWith(
      scaffoldBackgroundColor: cs.surface,
      textTheme: text,
      iconTheme: IconThemeData(color: cs.onSurface, size: 24),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black12,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      // Kartu putih mengambang di atas latar abu: bayangan lembut, tanpa garis tepi.
      cardTheme: CardThemeData(
        color: cs.surfaceContainerLowest,
        elevation: 3,
        shadowColor: const Color(0x590B1F14),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, kButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: pill,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, kButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: pill,
          foregroundColor: cs.onSurface,
          side: BorderSide(color: cs.outline, width: 1.5),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(48, 48))),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 2,
        extendedTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md + 4)),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide.none,
        backgroundColor: cs.surfaceContainerLowest,
        elevation: 1,
        shadowColor: Colors.black26,
        selectedColor: cs.primaryContainer,
        labelStyle: text.labelMedium?.copyWith(color: cs.onSurface),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
          selectedBackgroundColor: cs.primaryContainer,
          selectedForegroundColor: cs.onPrimaryContainer,
          side: BorderSide(color: cs.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        labelStyle: TextStyle(fontSize: 17, color: cs.onSurfaceVariant),
        floatingLabelStyle: TextStyle(fontSize: 17, color: cs.primary, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(fontSize: 17, color: cs.onSurfaceVariant),
        helperStyle: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
        errorStyle: TextStyle(fontSize: 15, color: cs.error, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(borderRadius: rMd),
        enabledBorder: OutlineInputBorder(
          borderRadius: rMd,
          borderSide: BorderSide(color: cs.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: rMd,
          borderSide: BorderSide(color: cs.primary, width: 2.5),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(2),
        shadowColor: const WidgetStatePropertyAll(Color(0x590B1F14)),
        backgroundColor: WidgetStatePropertyAll(cs.surfaceContainerLowest),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        hintStyle: WidgetStatePropertyAll(text.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: cs.surfaceContainerLowest,
        indicatorColor: cs.primaryContainer,
        indicatorShape: pill,
        elevation: 8,
        shadowColor: Colors.black,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 14,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? cs.onSurface : cs.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 26,
            color: s.contains(WidgetState.selected) ? cs.onPrimaryContainer : cs.onSurfaceVariant,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: cs.outline,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerLowest,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: 12,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        iconColor: cs.onSurfaceVariant,
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded) : null,
        ),
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        contentTextStyle: text.bodyMedium?.copyWith(color: cs.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: cs.error,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}
