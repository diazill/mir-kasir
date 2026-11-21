import 'package:flutter/material.dart';
import '../tokens/mir_palette.dart';

/// Lapis 2: peran warna yang tidak ada di ColorScheme Material.
/// Pakai lewat `context.mir`.
@immutable
class MirColors extends ThemeExtension<MirColors> {
  const MirColors({
    required this.action,
    required this.onAction,
    required this.actionPressed,
    required this.actionSoft,
    required this.onActionSoft,
    required this.selectedBg,
    required this.strongLine,
    required this.badge,
    required this.scrim,
  });

  /// Emas: satu aksi utama per layar, tombol +, lencana jumlah.
  final Color action;
  final Color onAction;
  final Color actionPressed;

  /// Emas muda: lingkaran ikon, tombol aksi kecil.
  final Color actionSoft;
  final Color onActionSoft;

  /// Sorot pilihan (hijau sangat muda).
  final Color selectedBg;
  final Color strongLine;

  /// Lencana jumlah di navigasi.
  final Color badge;
  final Color scrim;

  static const light = MirColors(
    action: MirPalette.gold500,
    onAction: MirPalette.gold900,
    actionPressed: MirPalette.gold600,
    actionSoft: MirPalette.gold100,
    onActionSoft: MirPalette.gold800,
    selectedBg: MirPalette.green50,
    strongLine: MirPalette.ink300,
    badge: MirPalette.maroon,
    scrim: MirPalette.scrim,
  );

  @override
  MirColors copyWith({
    Color? action,
    Color? onAction,
    Color? actionPressed,
    Color? actionSoft,
    Color? onActionSoft,
    Color? selectedBg,
    Color? strongLine,
    Color? badge,
    Color? scrim,
  }) => MirColors(
    action: action ?? this.action,
    onAction: onAction ?? this.onAction,
    actionPressed: actionPressed ?? this.actionPressed,
    actionSoft: actionSoft ?? this.actionSoft,
    onActionSoft: onActionSoft ?? this.onActionSoft,
    selectedBg: selectedBg ?? this.selectedBg,
    strongLine: strongLine ?? this.strongLine,
    badge: badge ?? this.badge,
    scrim: scrim ?? this.scrim,
  );

  @override
  MirColors lerp(MirColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Nada status. Selalu dipakai bersama ikon atau teks, tidak warna saja.
enum MirStatus {
  ok(MirPalette.okText, MirPalette.okBg),
  warning(MirPalette.warnText, MirPalette.warnBg),
  danger(MirPalette.dangerText, MirPalette.dangerBg),
  info(MirPalette.infoText, MirPalette.infoBg),
  neutral(MirPalette.ink600, MirPalette.line);

  const MirStatus(this.fg, this.bg);
  final Color fg;
  final Color bg;
}

extension MirThemeContext on BuildContext {
  MirColors get mir => Theme.of(this).extension<MirColors>() ?? MirColors.light;
}
