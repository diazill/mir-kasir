import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock/mock_data.dart';
import '../theme/app_colors.dart';
import '../design/widgets/mir_data.dart';
import '../theme/app_theme.dart';

/// Membungkus widget agar mengecil sedikit saat ditekan (0.97).
/// Tidak beranimasi bila pengguna menyalakan "kurangi animasi".
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap, this.semanticLabel});
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down && !reduce ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: kEmphasized,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Ubin Bento: gradien, sudut 24, bayangan lembut.
class BentoTile extends StatelessWidget {
  const BentoTile({
    super.key,
    required this.color,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.padding = const EdgeInsets.all(Space.md + 2),
    this.minHeight = 0,
  });

  final Bento color;
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final EdgeInsets padding;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: padding,
        decoration: BoxDecoration(
          gradient: color.gradient,
          borderRadius: BorderRadius.circular(Radii.lg),
          boxShadow: kSoftShadow,
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: color.fg),
          child: IconTheme.merge(
            data: IconThemeData(color: color.fg),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Kotak ikon di dalam ubin Bento.
class BentoIcon extends StatelessWidget {
  const BentoIcon(this.icon, {super.key, required this.color, this.size = 48});
  final IconData icon;
  final Bento color;
  final double size;

  @override
  Widget build(BuildContext context) {
    const onAccent = Colors.white;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.accent, borderRadius: BorderRadius.circular(size * 0.33)),
      child: Icon(icon, color: onAccent, size: size * 0.54),
    );
  }
}

/// Kartu putih mengambang (dipakai di luar Card bila perlu dekorasi khusus).
BoxDecoration softCard(BuildContext context, {double radius = Radii.lg, Color? color}) => BoxDecoration(
  color: color ?? Theme.of(context).colorScheme.surfaceContainerLowest,
  borderRadius: BorderRadius.circular(radius),
  boxShadow: kSoftShadow,
);

/// Visual per kategori produk, dipakai sebagai "gambar" sampai foto dari API tersedia.
({Bento color, IconData icon}) categoryVisual(String category) => switch (category) {
  'Ayam' => (color: Bento.amber, icon: Icons.egg_alt_rounded),
  'Sapi & Kambing' => (color: Bento.teal, icon: Icons.agriculture_rounded),
  'Ikan' => (color: Bento.blue, icon: Icons.set_meal_rounded),
  'Bahan baku' => (color: Bento.coral, icon: Icons.grass_rounded),
  _ => (color: Bento.lavender, icon: Icons.inventory_2_rounded),
};

/// Gambar produk. Pakai foto bila ada URL, jika tidak: panel gradien + ikon kategori.
class ProductImage extends StatelessWidget {
  const ProductImage(this.product, {super.key, this.radius = Radii.md + 2});
  final Product product;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final asset = product.imageAsset;
    return MirProductImage(image: asset == null ? null : AssetImage(asset), radius: radius, showLabel: false);
  }
}

/// Titik + teks stok singkat untuk ubin produk.
class StockDot extends StatelessWidget {
  const StockDot(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final (tone, text, icon) = switch (product.level) {
      StockLevel.ok => (Tone.success, product.stockShort, Icons.check_circle_rounded),
      StockLevel.low => (Tone.warning, 'Sisa ${product.stockShort}', Icons.warning_rounded),
      StockLevel.empty => (Tone.danger, 'Habis', Icons.block_rounded),
    };
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(icon, size: 16, color: tone.fg),
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.fg),
    );
  }
}
