// Membuat ikon aplikasi Android dari logo di kode (MirCrown / MirLogoMark),
// tanpa paket tambahan. Jalankan ulang bila logo berubah:
//
//   flutter test tool/generate_icons_test.dart
//
// Hasil: mipmap-*/ic_launcher.png (ikon lama) dan
// mipmap-*/ic_launcher_foreground.png + ic_launcher_background.png (ikon adaptif Android 8+).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/design/tokens/mir_palette.dart';
import 'package:mirkasir/core/design/widgets/mir_logo.dart';

const _res = 'android/app/src/main/res';

/// Kepadatan layar → skala terhadap mdpi.
const _densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

const _gradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF158A4A), MirPalette.green600, MirPalette.green700],
);

Future<void> _render(WidgetTester tester, Widget child, double logical, double scale, String path) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.square(dimension: logical, child: child),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: scale);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(path)..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('buat ikon aplikasi', (tester) async {
    for (final MapEntry(key: name, value: scale) in _densities.entries) {
      final dir = '$_res/mipmap-$name';

      // Ikon lama (Android < 8): ubin hijau bersudut bulat + mahkota, 48 dp.
      await _render(tester, const MirLogoMark(size: 48), 48, scale, '$dir/ic_launcher.png');

      // Ikon adaptif: kanvas 108 dp, area aman lingkaran 66 dp di tengah.
      await _render(
        tester,
        const DecoratedBox(decoration: BoxDecoration(gradient: _gradient)),
        108,
        scale,
        '$dir/ic_launcher_background.png',
      );
      await _render(
        tester,
        const Center(
          child: Padding(padding: EdgeInsets.only(bottom: 3), child: MirCrown(size: 50)),
        ),
        108,
        scale,
        '$dir/ic_launcher_foreground.png',
      );
    }
  });
}
