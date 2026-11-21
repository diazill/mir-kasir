import 'package:flutter/material.dart';

import '../tokens/mir_palette.dart';
import '../tokens/mir_type.dart';

/// Mahkota emas dari logo MIR, digambar ulang sebagai vektor
/// (file logo asli `mir-logo.webp` hanya ±2 KB dan buram bila diperbesar).
class MirCrown extends StatelessWidget {
  const MirCrown({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.82,
      child: const CustomPaint(painter: _CrownPainter()),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size s) {
    double x(double v) => v * s.width;
    double y(double v) => v * s.height;

    final gold = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFBCB5C), MirPalette.gold500, MirPalette.gold600],
        stops: [0, 0.55, 1],
      ).createShader(Offset.zero & s);

    // Badan: tiga tanduk, yang tengah paling tinggi; lekuk ke dalam di antaranya.
    final body = Path()
      ..moveTo(x(0.16), y(0.80))
      ..lineTo(x(0.06), y(0.30))
      ..quadraticBezierTo(x(0.22), y(0.52), x(0.34), y(0.56))
      ..lineTo(x(0.50), y(0.16))
      ..lineTo(x(0.66), y(0.56))
      ..quadraticBezierTo(x(0.78), y(0.52), x(0.94), y(0.30))
      ..lineTo(x(0.84), y(0.80))
      ..close();
    canvas.drawPath(body, gold);

    // Pita dasar, sedikit lebih gelap.
    final band = RRect.fromLTRBR(x(0.14), y(0.80), x(0.86), y(0.97), Radius.circular(s.height * 0.04));
    canvas.drawRRect(band, Paint()..color = MirPalette.gold600);

    // Bola di ujung tanduk.
    final r = s.width * 0.075;
    for (final c in [Offset(x(0.06), y(0.24)), Offset(x(0.50), y(0.10)), Offset(x(0.94), y(0.24))]) {
      canvas.drawCircle(c, r, gold);
      // Kilau kecil agar terasa logam.
      canvas.drawCircle(c - Offset(r * 0.3, r * 0.3), r * 0.32, Paint()..color = const Color(0x66FFFFFF));
    }

    // Garis kilau di badan.
    canvas.drawPath(
      Path()
        ..moveTo(x(0.50), y(0.30))
        ..lineTo(x(0.43), y(0.74)),
      Paint()
        ..color = const Color(0x40FFFFFF)
        ..strokeWidth = s.width * 0.035
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tanda merek: ubin hijau logo dengan mahkota emas.
class MirLogoMark extends StatelessWidget {
  const MirLogoMark({super.key, this.size = 88});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF158A4A), MirPalette.green600, MirPalette.green700],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: EdgeInsets.only(bottom: size * 0.04),
        child: MirCrown(size: size * 0.66),
      ),
    );
  }
}

/// Logo lengkap: tanda + "MIR" + "Pakan Ternak & Petshop".
class MirLogoLockup extends StatelessWidget {
  const MirLogoLockup({super.key, this.markSize = 88});
  final double markSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MIR Pakan Ternak dan Petshop',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MirLogoMark(size: markSize),
          const SizedBox(height: 16),
          Text('MIR', style: MirType.display.copyWith(letterSpacing: 8, height: 1, color: MirPalette.green700)),
          const SizedBox(height: 6),
          Text(
            'PAKAN TERNAK & PETSHOP',
            textAlign: TextAlign.center,
            style: MirType.caption.copyWith(fontWeight: FontWeight.w700, letterSpacing: 2.4, color: MirPalette.ink600),
          ),
        ],
      ),
    );
  }
}
