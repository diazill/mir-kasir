/// Jarak (kelipatan 4). Sumber: docs/design/design-system.md §4
abstract final class MirSpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  /// Tepi kiri-kanan layar.
  static const double screen = 16;

  /// Jarak antar kartu.
  static const double gap = 12;
}

/// Ukuran sentuh dan ikon.
abstract final class MirSize {
  static const double tapMin = 48;
  static const double buttonH = 56;
  static const double buttonXLH = 64;
  static const double buttonSecondaryH = 52;
  static const double fieldH = 52;
  static const double chipH = 40;
  static const double navH = 80;
  static const double iconBtn = 48;

  static const double iconS = 20;
  static const double iconM = 24;
  static const double iconL = 28;

  /// Lebar minimal tablet (rel navigasi + panel nota).
  static const double tabletBreakpoint = 840;
  static const double mediumBreakpoint = 600;
  static const double sidePanelW = 380;
  static const double dialogMaxW = 560;
}
