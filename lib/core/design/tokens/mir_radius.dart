import 'package:flutter/painting.dart';

/// Sudut bertingkat. Sumber: docs/design/design-system.md §4
abstract final class MirRadius {
  /// Tombol, kolom cari, chip, lencana, bilah ganda.
  static const double pill = 999;

  /// Kartu dan ubin.
  static const double card = 24;

  /// Foto di dalam kartu, kolom isian, snackbar.
  static const double media = 16;

  /// Foto kecil di daftar.
  static const double thumb = 14;

  /// Lembar bawah dan dialog.
  static const double sheet = 28;

  /// Sudut bawah kepala hijau.
  static const double head = 30;

  static final cardAll = BorderRadius.circular(card);
  static final mediaAll = BorderRadius.circular(media);
  static final thumbAll = BorderRadius.circular(thumb);
  static const sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
  static const headBottom = BorderRadius.vertical(bottom: Radius.circular(head));
}

/// Elevasi. Kartu tanpa bayangan; hanya bilah mengambang yang punya.
abstract final class MirElevation {
  static const floatingBar = [
    BoxShadow(color: Color(0x59000000), blurRadius: 26, spreadRadius: -12, offset: Offset(0, 16)),
  ];
}
