import 'package:flutter/painting.dart';

/// Lapis 1: warna mentah. Jangan dipakai langsung di layar;
/// pakai `Theme.of(context).colorScheme` atau `context.mir`.
/// Sumber: docs/design/design-system.md §2.1
abstract final class MirPalette {
  // Hijau dari logo MIR, sedikit digelapkan untuk gaya Soft UI (kontras teks putih 6,7:1).
  static const green600 = Color(0xFF0F6B3A);
  static const green700 = Color(0xFF0B5A30);
  static const green50 = Color(0xFFDCEBDF);
  static const green100 = Color(0xFFC9DFCD);

  static const gold500 = Color(0xFFEBA73A);
  static const gold600 = Color(0xFFD4932B);
  static const gold100 = Color(0xFFFBE9C6);
  static const gold800 = Color(0xFF6B4300);
  static const gold900 = Color(0xFF2A1A00);

  static const ink900 = Color(0xFF13251A);
  static const ink600 = Color(0xFF4A5B50);
  static const ink300 = Color(0xFFC6CDC4);
  static const line = Color(0xFFD9E3D6);
  // Latar hijau pucat bertint, kartu putih hangat (Soft UI).
  static const canvas = Color(0xFFEAF0E8);
  static const card = Color(0xFFFBFCFA);
  static const white = Color(0xFFFFFFFF);

  static const okText = Color(0xFF1D6A3C);
  static const okBg = Color(0xFFE3F3E8);
  static const warnText = Color(0xFF8A5200);
  static const warnBg = Color(0xFFFDEFD3);
  static const dangerText = Color(0xFF9B1C1C);
  static const dangerBg = Color(0xFFFBE4E2);
  static const infoText = Color(0xFF1F4F7A);
  static const infoBg = Color(0xFFE4EEF7);

  static const maroon = Color(0xFF8A2D35);
  static const scrim = Color(0x99081E12);
}
