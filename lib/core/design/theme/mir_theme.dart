import 'package:flutter/material.dart';

import '../tokens/mir_motion.dart';
import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import 'mir_colors.dart';

/// Lapis 3: tema Material untuk seluruh aplikasi (Mode Kasir dan Mode Gudang).
/// Sumber: docs/design/design-system.md
abstract final class MirTheme {
  static const ColorScheme scheme = ColorScheme(
    brightness: Brightness.light,
    primary: MirPalette.green600,
    onPrimary: MirPalette.white,
    primaryContainer: MirPalette.green50,
    onPrimaryContainer: MirPalette.green700,
    secondary: MirPalette.gold500,
    onSecondary: MirPalette.gold900,
    secondaryContainer: MirPalette.gold100,
    onSecondaryContainer: MirPalette.gold800,
    tertiary: MirPalette.infoText,
    onTertiary: MirPalette.white,
    tertiaryContainer: MirPalette.infoBg,
    onTertiaryContainer: MirPalette.infoText,
    error: MirPalette.dangerText,
    onError: MirPalette.white,
    errorContainer: MirPalette.dangerBg,
    onErrorContainer: MirPalette.dangerText,
    surface: MirPalette.canvas,
    onSurface: MirPalette.ink900,
    onSurfaceVariant: MirPalette.ink600,
    surfaceContainerLowest: MirPalette.white,
    surfaceContainerLow: MirPalette.canvas,
    surfaceContainer: Color(0xFFE8EFE8),
    surfaceContainerHigh: Color(0xFFE1E9E1),
    surfaceContainerHighest: Color(0xFFD9E2D9),
    surfaceTint: Colors.transparent,
    outline: Color(0xFF7C8A80),
    outlineVariant: MirPalette.line,
    inverseSurface: MirPalette.ink900,
    onInverseSurface: MirPalette.white,
    inversePrimary: Color(0xFF8FE3A8),
    scrim: MirPalette.scrim,
  );

  /// Satu-satunya tema. Selalu terang (staf lanjut usia, dipakai di dalam toko).
  static final ThemeData light = _build();

  static ThemeData _build() {
    const cs = scheme;
    const mir = MirColors.light;
    const pill = StadiumBorder();

    TextStyle on(TextStyle s, [Color? c]) => s.copyWith(color: c ?? cs.onSurface);

    final text = TextTheme(
      displaySmall: on(MirType.numberXL),
      headlineLarge: on(MirType.screenTitle),
      headlineMedium: on(MirType.numberL),
      headlineSmall: on(MirType.headline),
      titleLarge: on(MirType.title),
      titleMedium: on(MirType.section),
      titleSmall: on(MirType.item),
      bodyLarge: on(MirType.body),
      bodyMedium: on(MirType.body),
      bodySmall: on(MirType.caption),
      labelLarge: on(MirType.button),
      labelMedium: on(MirType.caption.copyWith(fontWeight: FontWeight.w700)),
      labelSmall: on(MirType.nav),
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: MirRadius.mediaAll,
      borderSide: const BorderSide(color: MirPalette.line, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      fontFamily: MirType.family,
      fontFamilyFallback: MirType.fallback,
      textTheme: text,
      scaffoldBackgroundColor: cs.surface,
      extensions: const [mir],
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      iconTheme: const IconThemeData(color: MirPalette.ink900, size: MirSize.iconM),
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
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),

      // Soft UI: kartu putih hangat bergaris tipis, tanpa bayangan.
      cardTheme: CardThemeData(
        color: MirPalette.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: MirRadius.cardAll,
          side: const BorderSide(color: MirPalette.line),
        ),
      ),

      // Tombol utama: emas. Satu per layar.
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, MirSize.buttonH)),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: MirSpace.s24)),
          shape: const WidgetStatePropertyAll(pill),
          textStyle: WidgetStatePropertyAll(MirType.button),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return MirPalette.line;
            if (s.contains(WidgetState.pressed)) return mir.actionPressed;
            return mir.action;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? MirPalette.ink600 : mir.onAction,
          ),
          overlayColor: WidgetStatePropertyAll(MirPalette.gold900.withValues(alpha: 0.1)),
        ),
      ),

      // Tombol sekunder: hijau, teks putih.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, MirSize.buttonSecondaryH)),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: MirSpace.s24)),
          shape: const WidgetStatePropertyAll(pill),
          textStyle: WidgetStatePropertyAll(MirType.button),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return MirPalette.line;
            if (s.contains(WidgetState.pressed)) return MirPalette.green700;
            return cs.primary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? MirPalette.ink600 : cs.onPrimary,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, MirSize.buttonSecondaryH),
          padding: const EdgeInsets.symmetric(horizontal: MirSpace.s24),
          shape: pill,
          backgroundColor: MirPalette.white,
          foregroundColor: cs.onSurface,
          side: const BorderSide(color: MirPalette.ink300, width: 1.5),
          textStyle: MirType.button,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(MirSize.tapMin, MirSize.tapMin),
          shape: pill,
          foregroundColor: cs.primary,
          textStyle: MirType.bodyStrong,
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(MirSize.iconBtn, MirSize.iconBtn)),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: mir.action,
        foregroundColor: mir.onAction,
        elevation: 2,
        shape: pill,
        extendedTextStyle: MirType.button,
      ),

      chipTheme: ChipThemeData(
        shape: pill,
        side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(color: s.contains(WidgetState.selected) ? cs.primary : MirPalette.line),
        ),
        backgroundColor: MirPalette.card,
        selectedColor: cs.primary,
        showCheckmark: false,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: MirSpace.s8),
        labelStyle: MirType.bodyStrong.copyWith(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? cs.onPrimary : cs.onSurface),
        ),
        iconTheme: IconThemeData(
          size: MirSize.iconS,
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(MirSize.tapMin, MirSize.tapMin),
          textStyle: MirType.bodyStrong,
          backgroundColor: MirPalette.white,
          foregroundColor: cs.onSurface,
          selectedBackgroundColor: cs.primary,
          selectedForegroundColor: cs.onPrimary,
          side: const BorderSide(color: MirPalette.ink300),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MirPalette.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: MirSpace.s16, vertical: MirSpace.s16),
        labelStyle: MirType.body.copyWith(color: cs.onSurfaceVariant),
        floatingLabelStyle: MirType.bodyStrong.copyWith(color: cs.primary),
        hintStyle: MirType.body.copyWith(color: cs.onSurfaceVariant),
        helperStyle: MirType.caption.copyWith(color: cs.onSurfaceVariant),
        errorStyle: MirType.caption.copyWith(color: cs.error, fontWeight: FontWeight.w700),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(borderSide: BorderSide(color: cs.primary, width: 2.5)),
        errorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: cs.error, width: 1.5)),
        focusedErrorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: cs.error, width: 2.5)),
      ),

      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: const WidgetStatePropertyAll(MirPalette.white),
        shape: const WidgetStatePropertyAll(pill),
        constraints: const BoxConstraints(minHeight: MirSize.fieldH),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: MirSpace.s16)),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        hintStyle: WidgetStatePropertyAll(text.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
      ),

      navigationBarTheme: NavigationBarThemeData(
        height: MirSize.navH,
        backgroundColor: MirPalette.white,
        indicatorColor: cs.primary,
        indicatorShape: pill,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          return MirType.nav.copyWith(
            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
            color: on ? cs.onSurface : cs.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: MirSize.iconM,
            color: s.contains(WidgetState.selected) ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cs.primary,
        indicatorColor: mir.action,
        selectedIconTheme: IconThemeData(color: mir.onAction),
        unselectedIconTheme: const IconThemeData(color: MirPalette.white),
        selectedLabelTextStyle: MirType.nav.copyWith(color: MirPalette.white, fontWeight: FontWeight.w800),
        unselectedLabelTextStyle: MirType.nav.copyWith(color: MirPalette.white),
        labelType: NavigationRailLabelType.all,
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: MirPalette.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: MirPalette.ink300,
        modalBarrierColor: MirPalette.scrim,
        shape: RoundedRectangleBorder(borderRadius: MirRadius.sheetTop),
        // Tablet/jendela lebar: lembar tetap selebar HP besar, di tengah.
        constraints: BoxConstraints(maxWidth: 640),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: MirPalette.white,
        barrierColor: MirPalette.scrim,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MirRadius.sheet)),
      ),

      listTileTheme: ListTileThemeData(
        minVerticalPadding: MirSpace.s12,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        iconColor: cs.onSurfaceVariant,
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MirPalette.ink900,
        contentTextStyle: MirType.body.copyWith(color: MirPalette.white),
        actionTextColor: MirPalette.gold500,
        shape: RoundedRectangleBorder(borderRadius: MirRadius.mediaAll),
      ),

      badgeTheme: BadgeThemeData(backgroundColor: mir.badge, textColor: MirPalette.white, textStyle: MirType.badge),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: mir.action,
        linearTrackColor: MirPalette.line,
        circularTrackColor: MirPalette.gold100,
      ),

      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded) : null,
        ),
      ),

      checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),

      dividerTheme: const DividerThemeData(color: MirPalette.line, space: 1, thickness: 1),
    );
  }

  /// Durasi dan kurva standar untuk AnimatedFoo.
  static const Duration motionBase = MirMotion.base;
  static const Curve motionCurve = MirMotion.curve;
}
