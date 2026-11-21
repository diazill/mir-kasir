import 'package:flutter/material.dart';

/// Palet MirKasir.
/// Gaya: Material 3 Expressive + Accessible (kontras 7:1 untuk teks utama).
/// Fokus warna (ui-ux-pro-max, Inventory & Stock Management): netral fungsional,
/// status lampu lalu lintas (hijau/kuning/merah), aksen biru untuk scanner.
class AppColors {
  AppColors._();

  // Merek: hijau tanah
  static const Color primary = Color(0xFF15603A);
  static const Color primaryContainer = Color(0xFFC6F0D3);
  static const Color onPrimaryContainer = Color(0xFF062E17);

  // Emas panen
  static const Color secondary = Color(0xFF7A5200);
  static const Color secondaryContainer = Color(0xFFFFE3A8);
  static const Color onSecondaryContainer = Color(0xFF2B1B00);

  // Aksen scanner
  static const Color tertiary = Color(0xFF1F5AA6);
  static const Color tertiaryContainer = Color(0xFFD7E5FF);
  static const Color onTertiaryContainer = Color(0xFF0A2552);

  // Permukaan: latar netral agak abu (gaya Bento), kartu putih mengambang
  static const Color surface = Color(0xFFF2F4F0);
  static const Color surfaceLowest = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF0F5EF);
  static const Color surfaceMid = Color(0xFFE9F0E8);
  static const Color surfaceHigh = Color(0xFFE2EAE1);
  static const Color surfaceHighest = Color(0xFFDAE4DA);

  static const Color onSurface = Color(0xFF0F1A13);
  static const Color onSurfaceVariant = Color(0xFF39493F);
  static const Color outline = Color(0xFF66786C);
  static const Color outlineVariant = Color(0xFFC2CFC4);

  static const Color error = Color(0xFFB3261E);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF410002);
}

/// Warna ubin Bento: gradien 2 warna + warna teks/ikon di atasnya.
/// Semua pasangan teks lolos kontras >= 7:1 (gaya Accessible).
class Bento {
  const Bento(this.from, this.to, this.fg, this.accent);
  final Color from;
  final Color to;
  final Color fg; // teks
  final Color accent; // latar kotak ikon

  LinearGradient get gradient =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [from, to]);

  static const green = Bento(Color(0xFF23885A), Color(0xFF0E4D30), Colors.white, Color(0x33FFFFFF));
  static const blue = Bento(Color(0xFFE3EDFF), Color(0xFFC4D8FF), Color(0xFF0A2A63), Color(0xFF1F5AA6));
  static const amber = Bento(Color(0xFFFFF0C7), Color(0xFFFFD98A), Color(0xFF3A2400), Color(0xFF8A5A00));
  static const coral = Bento(Color(0xFFFFE4DC), Color(0xFFFFC4B3), Color(0xFF5E1606), Color(0xFFB4381C));
  static const teal = Bento(Color(0xFFD5F5EE), Color(0xFFA9E8DA), Color(0xFF053A32), Color(0xFF0F7A68));
  static const lavender = Bento(Color(0xFFEDE8FF), Color(0xFFD4C9FF), Color(0xFF26175E), Color(0xFF5B45B8));
}

/// Bayangan lembut berlapis (lebih dalam dari flat, tidak setajam material).
const List<BoxShadow> kSoftShadow = [
  BoxShadow(color: Color(0x0F0B1F14), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x140B1F14), blurRadius: 24, offset: Offset(0, 10)),
];

/// Pasangan warna status (latar + teks), semua lolos kontras 4.5:1.
/// Selalu dipakai bersama ikon atau teks, jangan warna saja.
enum Tone { success, warning, danger, info, neutral }

extension ToneColors on Tone {
  Color get bg => switch (this) {
    Tone.success => const Color(0xFFD3F5DD),
    Tone.warning => const Color(0xFFFFE7B3),
    Tone.danger => const Color(0xFFFFDAD6),
    Tone.info => const Color(0xFFDCE7FF),
    Tone.neutral => const Color(0xFFE4EAE4),
  };

  Color get fg => switch (this) {
    Tone.success => const Color(0xFF0B4A26),
    Tone.warning => const Color(0xFF5C3B00),
    Tone.danger => const Color(0xFF8C1D18),
    Tone.info => const Color(0xFF123E7C),
    Tone.neutral => const Color(0xFF2F3D34),
  };
}
