import 'package:flutter/material.dart';

import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';

/// Kerangka (skeleton) untuk data yang sedang dimuat dari API.
///
/// Cara kerja kilau: semua "tulang" di bawah [MirShimmer] diwarnai satu gradien
/// yang bergeser, jadi kilaunya menyapu seluruh daftar sekaligus, bukan per kotak.
/// Bila "kurangi animasi" aktif, tulang tampil diam.
abstract final class MirSkeletonColors {
  /// Warna tulang: sedikit lebih gelap dari kanvas agar terlihat di kartu putih.
  static const bone = Color(0xFFE1E8DE);
  static const shine = Color(0xFFF3F6F1);
}

class MirShimmer extends StatefulWidget {
  const MirShimmer({super.key, required this.child});
  final Widget child;

  @override
  State<MirShimmer> createState() => _MirShimmerState();
}

class _MirShimmerState extends State<MirShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) {
          // Pita terang bergerak dari kiri luar ke kanan luar, sedikit miring.
          final t = _c.value * 2 - 0.5; // -0.5 .. 1.5
          return LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [MirSkeletonColors.bone, MirSkeletonColors.shine, MirSkeletonColors.bone],
            stops: [(t - 0.25).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.25).clamp(0.0, 1.0)],
          ).createShader(rect);
        },
        child: child,
      ),
    );
  }
}

/// Satu tulang: kotak abu-hijau membulat.
class MirSkeletonBox extends StatelessWidget {
  const MirSkeletonBox({super.key, this.width, required this.height, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: MirSkeletonColors.bone, borderRadius: BorderRadius.circular(radius)),
    );
  }
}

/// Tulang setinggi satu baris teks [style] (ikut membesar bila teks sistem diperbesar),
/// supaya tata letak tidak meloncat saat data asli masuk.
class MirSkeletonLine extends StatelessWidget {
  const MirSkeletonLine({super.key, required this.style, this.widthFactor = 1});
  final TextStyle style;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final size = scaler.scale(style.fontSize ?? 16);
    final line = size * (style.height ?? 1.2);
    return SizedBox(
      height: line,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: widthFactor,
          child: MirSkeletonBox(height: size * 0.72, radius: size * 0.36),
        ),
      ),
    );
  }
}

/// Kerangka [MirProductRow]: ukuran dan jarak sama persis.
/// [shell] = kartu saja; tanpa [shell] = tulang saja (dipakai di bawah [MirShimmer]).
class MirProductRowSkeleton extends StatelessWidget {
  const MirProductRowSkeleton({super.key, this.shell = false, this.seed = 0});
  final bool shell;

  /// Variasi lebar nama agar tidak terlihat seperti cetakan.
  final int seed;

  @override
  Widget build(BuildContext context) {
    const widths = [0.78, 0.6, 0.9, 0.52, 0.7];
    final bones = !shell;
    Widget bone(Widget w) => Opacity(opacity: bones ? 1 : 0, child: w);

    // DecoratedBox (bukan Container): garis tepi tidak menambah tinggi, sama seperti kartu asli.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: shell ? MirPalette.card : Colors.transparent,
        borderRadius: MirRadius.cardAll,
        border: Border.all(color: shell ? MirPalette.line : Colors.transparent),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            bone(const MirSkeletonBox(width: 66, height: 66, radius: MirRadius.media)),
            const SizedBox(width: MirSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  bone(MirSkeletonLine(style: MirType.item.copyWith(height: 1.2), widthFactor: widths[seed % 5])),
                  bone(MirSkeletonLine(style: MirType.caption, widthFactor: 0.55)),
                  const SizedBox(height: 2),
                  bone(MirSkeletonLine(style: MirType.price, widthFactor: 0.34)),
                ],
              ),
            ),
            const SizedBox(width: MirSpace.s8),
            bone(const MirSkeletonBox(width: 48, height: 48, radius: 14)),
          ],
        ),
      ),
    );
  }
}

/// Daftar kerangka siap pakai: kartu diam di bawah, tulang berkilau di atas.
class MirSkeletonList extends StatelessWidget {
  const MirSkeletonList({
    super.key,
    this.count = 6,
    this.padding = const EdgeInsets.fromLTRB(MirSpace.screen, 0, MirSpace.screen, MirSpace.s24),
    this.label = 'Memuat data',
  });

  final int count;
  final EdgeInsets padding;

  /// Dibacakan pembaca layar.
  final String label;

  Widget _list(bool shell) => ListView.separated(
    physics: const NeverScrollableScrollPhysics(),
    padding: padding,
    itemCount: count,
    separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s12),
    itemBuilder: (_, i) => MirProductRowSkeleton(shell: shell, seed: i),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: Stack(
        children: [
          _list(true),
          MirShimmer(child: _list(false)),
        ],
      ),
    );
  }
}

/// Kerangka deret chip (mis. kategori yang belum dimuat).
class MirSkeletonChips extends StatelessWidget {
  const MirSkeletonChips({super.key, this.widths = const [92, 84, 104, 80]});
  final List<double> widths;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.textScalerOf(context).scale(17) + 22;
    return ExcludeSemantics(
      child: MirShimmer(
        child: Row(
          children: [
            for (final w in widths) ...[
              MirSkeletonBox(width: w, height: h, radius: 999),
              const SizedBox(width: MirSpace.s8),
            ],
          ],
        ),
      ),
    );
  }
}
