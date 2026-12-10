/// Perintah ESC/POS untuk printer thermal (tanpa paket tambahan).
/// Kertas 80 mm = 576 titik per baris (203 dpi). Teks Font A: 48 huruf per baris.
library;

import '../utils/ean13.dart';

enum PosAlign { left, center, right }

class EscPos {
  EscPos({this.dotsPerLine = 576, this.charsPerLine = 48});

  /// Lebar area cetak dalam titik (80 mm = 576, 58 mm = 384).
  final int dotsPerLine;
  final int charsPerLine;

  final List<int> _b = [];
  List<int> get bytes => List.unmodifiable(_b);

  /// ESC @ : kembali ke pengaturan awal printer.
  EscPos init() => _add([0x1B, 0x40]);

  EscPos align(PosAlign a) => _add([0x1B, 0x61, a.index]);

  EscPos bold(bool on) => _add([0x1B, 0x45, on ? 1 : 0]);

  /// GS ! : perbesar huruf (1–8 kali lebar/tinggi).
  EscPos size({int width = 1, int height = 1}) =>
      _add([0x1D, 0x21, ((width.clamp(1, 8) - 1) << 4) | (height.clamp(1, 8) - 1)]);

  /// Satu baris teks. Huruf di luar ASCII diganti padanannya (kode halaman bawaan printer berbeda-beda).
  EscPos line([String text = '']) => _add([...asciiOnly(text).codeUnits, 0x0A]);

  /// Teks panjang dipotong per kata sesuai lebar baris (maks [maxLines] baris).
  EscPos wrapped(String text, {int? width, int maxLines = 3}) {
    for (final l in wrap(asciiOnly(text), width ?? charsPerLine).take(maxLines)) {
      line(l);
    }
    return this;
  }

  /// Dua kolom dalam satu baris: [left] rata kiri, [right] rata kanan.
  /// Teks kiri yang terlalu panjang turun ke baris sendiri, angka kanan tetap utuh.
  EscPos cols(String left, String right) {
    final l = asciiOnly(left), r = asciiOnly(right);
    final room = charsPerLine - r.length - 1;
    if (l.length <= room) return line('$l${' ' * (charsPerLine - l.length - r.length)}$r');
    for (final part in wrap(l, charsPerLine)) {
      line(part);
    }
    return line(r.padLeft(charsPerLine));
  }

  /// Garis pemisah selebar kertas.
  EscPos rule([String ch = '-']) => line(ch * charsPerLine);

  /// ESC d n : maju n baris.
  EscPos feed([int lines = 1]) => _add([0x1B, 0x64, lines.clamp(0, 255)]);

  /// Barcode EAN-13 sebagai gambar raster (GS v 0): pasti tercetak di printer ESC/POS apa pun,
  /// lebar garis tepat [moduleDots] titik, dengan tepi putih kiri-kanan untuk pemindai.
  EscPos ean13(String code, {int moduleDots = 3, int heightDots = 96}) {
    final modules = ean13Modules(code);
    final barWidth = modules.length * moduleDots;
    final left = ((dotsPerLine - barWidth) / 2).floor().clamp(0, dotsPerLine);
    final widthBytes = (dotsPerLine + 7) ~/ 8;
    final row = List<int>.filled(widthBytes, 0);
    for (var m = 0; m < modules.length; m++) {
      if (!modules[m]) continue;
      for (var d = 0; d < moduleDots; d++) {
        final x = left + m * moduleDots + d;
        if (x >= dotsPerLine) continue;
        row[x >> 3] |= 0x80 >> (x & 7);
      }
    }
    // Dikirim per pita 24 baris: printer portabel kecil kadang gagal menerima gambar besar sekaligus.
    for (var y = 0; y < heightDots; y += 24) {
      final h = (heightDots - y).clamp(1, 24);
      _add([0x1D, 0x76, 0x30, 0x00, widthBytes & 0xFF, widthBytes >> 8, h & 0xFF, h >> 8]);
      for (var i = 0; i < h; i++) {
        _add(row);
      }
    }
    return this;
  }

  /// Barcode selain EAN-13 (UPC, kode pabrik lain): perintah CODE128 bawaan printer (GS k 73).
  EscPos code128(String code, {int moduleDots = 2, int heightDots = 96}) {
    final data = [0x7B, 0x42, ...asciiOnly(code).codeUnits]; // "{B" = set huruf/angka
    return _add([
      0x1D, 0x68, heightDots.clamp(1, 255), // tinggi
      0x1D, 0x77, moduleDots.clamp(2, 6), // lebar garis
      0x1D, 0x48, 0x00, // angka dicetak sendiri di bawah
      0x1D, 0x6B, 73, data.length, ...data,
      0x0A,
    ]);
  }

  /// EAN-13 valid → gambar raster; selain itu → CODE128.
  EscPos barcode(String code) => isValidEan13(code) ? ean13(code) : code128(code);

  EscPos _add(List<int> b) {
    _b.addAll(b);
    return this;
  }

  static const _replacements = {
    '·': '-',
    '×': 'x',
    '–': '-',
    '—': '-',
    '‘': "'",
    '’': "'",
    '“': '"',
    '”': '"',
    '…': '...',
    '²': '2',
    '³': '3',
    '½': '1/2',
    'é': 'e',
    'è': 'e',
    'á': 'a',
    'ó': 'o',
    'ñ': 'n',
    ' ': ' ', // spasi tak terputus (format rupiah)
    ' ': ' ',
  };

  static String asciiOnly(String s) {
    final b = StringBuffer();
    for (final ch in s.characters) {
      final r = _replacements[ch];
      if (r != null) {
        b.write(r);
      } else if (ch.codeUnitAt(0) >= 0x20 && ch.codeUnitAt(0) < 0x7F && ch.length == 1) {
        b.write(ch);
      } else {
        b.write('?');
      }
    }
    return b.toString();
  }

  static List<String> wrap(String text, int width) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final lines = <String>[];
    var cur = '';
    for (var w in words) {
      while (w.length > width) {
        if (cur.isNotEmpty) {
          lines.add(cur);
          cur = '';
        }
        lines.add(w.substring(0, width));
        w = w.substring(width);
      }
      if (cur.isEmpty) {
        cur = w;
      } else if (cur.length + 1 + w.length <= width) {
        cur = '$cur $w';
      } else {
        lines.add(cur);
        cur = w;
      }
    }
    if (cur.isNotEmpty) lines.add(cur);
    return lines;
  }
}

extension on String {
  /// Pecah per karakter (titik kode), cukup untuk teks label.
  Iterable<String> get characters => runes.map(String.fromCharCode);
}

/// Angka di bawah barcode: EAN-13 dikelompokkan seperti di kemasan ("2  000000  000305").
String barcodeText(String code) =>
    isValidEan13(code) ? '${code[0]}  ${code.substring(1, 7)}  ${code.substring(7)}' : code;

/// Label barcode untuk ditempel di kemasan/rak: nama, kemasan, barcode, angka barcode.
List<int> labelBytes({
  required String title,
  required String unitLine,
  required String barcode,
  int copies = 1,
  int dotsPerLine = 576,
}) {
  final p = EscPos(dotsPerLine: dotsPerLine, charsPerLine: dotsPerLine >= 576 ? 48 : 32)..init();
  for (var i = 0; i < copies.clamp(1, 50); i++) {
    p
      ..align(PosAlign.center)
      ..bold(true)
      ..size(height: 2)
      ..wrapped(title, maxLines: 2)
      ..size()
      ..bold(false)
      ..line(unitLine)
      ..feed(1)
      ..barcode(barcode)
      ..bold(true)
      ..line(barcodeText(barcode))
      ..bold(false)
      // Jarak antar label untuk disobek/digunting.
      ..feed(4);
  }
  return p.bytes;
}
