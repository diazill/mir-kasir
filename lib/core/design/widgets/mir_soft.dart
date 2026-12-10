import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/mir_colors.dart';
import '../tokens/mir_motion.dart';
import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import 'mir_buttons.dart';
import 'mir_data.dart';
import 'mir_motion_widgets.dart';

// Komponen gaya Soft UI (disetujui pemilik 18 Nov 2026, docs/design/soft-ui.html):
// latar hijau pucat, kartu putih bergaris tipis tanpa bayangan, data sebagai pusat,
// navigasi pil melayang dengan tombol tengah.

/// Kartu Soft UI: putih hangat, garis tipis, sudut 24, tanpa bayangan.
class MirSoftCard extends StatelessWidget {
  const MirSoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(MirSpace.s16), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  static final shape = RoundedRectangleBorder(
    borderRadius: MirRadius.cardAll,
    side: const BorderSide(color: MirPalette.line),
  );

  @override
  Widget build(BuildContext context) {
    final inner = Padding(padding: padding, child: child);
    if (onTap == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: MirPalette.card, shape: shape),
        child: inner,
      );
    }
    return MirPressable(onTap: onTap, color: MirPalette.card, shape: shape, child: inner);
  }
}

/// Kotak ikon hijau muda bersudut (bukan lingkaran).
class MirIconBox extends StatelessWidget {
  const MirIconBox(this.icon, {super.key, this.size = 46});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: MirPalette.green50, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: size * 0.5),
    );
  }
}

/// Label kecil berlatar hijau muda di pojok kartu, mis. "Penjualan hari ini".
class MirTag extends StatelessWidget {
  const MirTag(this.label, {super.key, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: 7),
      decoration: BoxDecoration(color: MirPalette.green50, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: MirPalette.green700), const SizedBox(width: 6)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MirType.caption.copyWith(color: MirPalette.green700, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kepala layar Soft UI: keterangan kecil, sapaan/judul besar, dan aksi di kanan.
class MirGreetingHeader extends StatelessWidget {
  const MirGreetingHeader({super.key, required this.caption, required this.title, this.trailing = const []});
  final String caption;
  final String title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(MirSpace.s4, MirSpace.s4, 0, MirSpace.s4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MirSwap(
                  id: caption,
                  offsetY: 0,
                  child: Text(caption, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ),
                Text(title, style: MirType.screenTitle.copyWith(color: cs.onSurface)),
              ],
            ),
          ),
          if (trailing.isNotEmpty) ...[
            const SizedBox(width: MirSpace.s8),
            // Pil mode dan avatar menyusut bila teks sistem diperbesar.
            // Align: tetap menempel di kanan walau layar lebar (bukan berhenti di tengah).
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, w) in trailing.indexed) ...[if (i > 0) const SizedBox(width: MirSpace.s8), w],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Avatar inisial hijau muda.
class MirSoftAvatar extends StatelessWidget {
  const MirSoftAvatar({super.key, required this.initials, this.onTap});
  final String initials;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Akun dan pengaturan',
      child: MirPressable(
        onTap: onTap,
        color: MirPalette.green50,
        shape: const CircleBorder(side: BorderSide(color: MirPalette.green100)),
        semanticLabel: 'Akun dan pengaturan',
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Text(initials, style: MirType.bodyStrong.copyWith(color: MirPalette.green700)),
          ),
        ),
      ),
    );
  }
}

/// Kartu ajakan: ikon, judul + keterangan, dan satu tombol emas.
class MirActionCard extends StatelessWidget {
  const MirActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mir = context.mir;
    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(14, MirSpace.s12, MirSpace.s12, MirSpace.s12),
      // Tombol: ±40% lebar kartu di HP, paling lebar 240 di layar lebar.
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            MirIconBox(icon),
            const SizedBox(width: MirSpace.s12),
            Expanded(
              child: MirSwap(
                id: title,
                offsetY: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: MirType.item.copyWith(color: cs.onSurface, fontWeight: FontWeight.w700),
                    ),
                    Text(subtitle, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: MirSpace.s8),
            // Tombol boleh menyusut bila teks sistem diperbesar.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: (box.maxWidth * 0.42).clamp(96, 240), minWidth: 96),
              child: MirPressable(
                onTap: onAction,
                color: mir.action,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                semanticLabel: actionLabel,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MirSwap(
                          id: actionLabel,
                          alignment: Alignment.center,
                          child: Text(actionLabel, style: MirType.button.copyWith(color: mir.onAction)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grafik garis kumulatif (mis. penjualan per jam). Titik terakhir diberi label.
class MirLineChart extends StatelessWidget {
  const MirLineChart({super.key, required this.points, required this.xLabels, this.lastLabel, this.height = 120});

  /// Titik (x 0..1, y 0..1), urut dari kiri.
  final List<Offset> points;
  final List<String> xLabels;
  final String? lastLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: MirMotion.of(context, const Duration(milliseconds: 700)),
            curve: MirMotion.curve,
            builder: (context, t, _) => CustomPaint(
              painter: _LinePainter(points: points, progress: t, color: cs.primary, label: lastLabel),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final l in xLabels)
              Flexible(
                child: Text(
                  l,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.points, required this.progress, required this.color, this.label});
  final List<Offset> points;
  final double progress;
  final Color color;
  final String? label;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const top = 26.0;
    const bottom = 6.0;
    final h = size.height - top - bottom;
    Offset map(Offset p) => Offset(p.dx * size.width, top + (1 - p.dy * progress) * h);

    canvas.drawLine(
      Offset(0, size.height - bottom),
      Offset(size.width, size.height - bottom),
      Paint()..color = MirPalette.line,
    );

    final pts = points.map(map).toList();
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(pts.last.dx, size.height - bottom)
      ..lineTo(pts.first.dx, size.height - bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final last = pts.last;
    final dash = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var y = last.dy + 8; y < size.height - bottom; y += 7) {
      canvas.drawLine(Offset(last.dx, y), Offset(last.dx, y + 3), dash);
    }
    canvas.drawCircle(last, 7, Paint()..color = MirPalette.white);
    canvas.drawCircle(last, 5, Paint()..color = color);

    if (label != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: MirType.caption.copyWith(color: MirPalette.ink900, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = tp.width + 20;
      var x = last.dx + 10;
      if (x + w > size.width) x = last.dx - w - 10;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, w, 28), const Radius.circular(10));
      canvas.drawRRect(r, Paint()..color = MirPalette.white);
      canvas.drawRRect(
        r,
        Paint()
          ..color = MirPalette.line
          ..style = PaintingStyle.stroke,
      );
      tp.paint(canvas, Offset(x + 10, 14 - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.progress != progress || old.points != points || old.label != label;
}

/// Cincin progres besar dengan angka di tengah.
class MirRing extends StatelessWidget {
  const MirRing({super.key, required this.value, required this.center, required this.caption, this.size = 150});
  final double value;
  final String center;
  final String caption;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: MirMotion.of(context, const Duration(milliseconds: 700)),
            curve: MirMotion.curve,
            builder: (context, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: 14,
              strokeCap: StrokeCap.round,
              color: cs.primary,
              backgroundColor: MirPalette.green50,
              semanticsLabel: caption,
              semanticsValue: '${(value * 100).round()}%',
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(center, style: MirType.display.copyWith(color: cs.onSurface)),
                  Text(caption, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu angka dalam baris ringkasan.
class MirStat {
  const MirStat(this.icon, this.label, this.value, [this.unit = '']);
  final IconData icon;
  final String label;
  final String value;
  final String unit;
}

/// Baris ringkasan 3 angka dipisah garis, mis. Nota · Tunai · Bon.
class MirStatsRow extends StatelessWidget {
  const MirStatsRow({super.key, required this.stats});
  final List<MirStat> stats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MirSoftCard(
      padding: const EdgeInsets.symmetric(vertical: MirSpace.s12, horizontal: MirSpace.s4),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, s) in stats.indexed) ...[
              if (i > 0) const VerticalDivider(width: 1, color: MirPalette.line),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(s.icon, size: 16, color: cs.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MirSwap(
                          id: '${s.value}${s.unit}',
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: s.value),
                                if (s.unit.isNotEmpty)
                                  TextSpan(
                                    text: ' ${s.unit}',
                                    style: MirType.caption.copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            style: MirType.numberM.copyWith(color: cs.onSurface),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu angka kecil: ikon, angka besar, judul, keterangan.
class MirMiniStat extends StatelessWidget {
  const MirMiniStat({
    super.key,
    required this.icon,
    required this.value,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String value;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MirSoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MirIconBox(icon, size: 42),
          const SizedBox(height: 10),
          MirSwap(
            id: value,
            child: Text(value, style: MirType.numberM.copyWith(color: cs.onSurface)),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: MirType.item.copyWith(color: cs.onSurface, fontWeight: FontWeight.w700),
          ),
          Text(subtitle, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Baris produk Soft UI: foto, nama, keterangan, harga; tombol + atau − jumlah +.
class MirProductRow extends StatelessWidget {
  const MirProductRow({
    super.key,
    required this.name,
    required this.price,
    required this.onTap,
    required this.onAdd,
    required this.onMinus,
    this.image,
    this.caption,
    this.captionStatus,
    this.qtyLabel,
    this.soldOut = false,
    this.onQtyTap,
  });

  final String name;
  final num price;

  /// Ketuk angka jumlah → ketik jumlah (mis. 37,5 kg).
  final VoidCallback? onQtyTap;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;
  final VoidCallback? onMinus;
  final ImageProvider? image;
  final String? caption;
  final MirStatus? captionStatus;

  /// Jumlah di nota. Ada isinya → tombol berubah menjadi − jumlah +.
  final String? qtyLabel;
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MirSoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            height: 66,
            child: Opacity(
              opacity: soldOut ? 0.45 : 1,
              child: MirProductImage(image: image, showLabel: false),
            ),
          ),
          const SizedBox(width: MirSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Dua baris: nama produk asli panjang dan bedanya sering di ujung
                // ("… Salmon Flavor 800gr" vs "… Tuna Flavor 800gr").
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MirType.item.copyWith(color: cs.onSurface, fontWeight: FontWeight.w700, height: 1.2),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MirType.caption.copyWith(
                      color: captionStatus?.fg ?? cs.onSurfaceVariant,
                      fontWeight: captionStatus == null ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 2),
                MirPrice(price, style: MirType.price),
              ],
            ),
          ),
          const SizedBox(width: MirSpace.s8),
          AnimatedSwitcher(
            duration: MirMotion.of(context, MirMotion.base),
            switchInCurve: MirMotion.curve,
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c),
            ),
            child: qtyLabel == null
                ? _AddBox(key: const ValueKey('add'), soldOut: soldOut, name: name, onTap: onAdd)
                : _QtyBox(
                    key: const ValueKey('qty'),
                    label: qtyLabel!,
                    name: name,
                    onAdd: onAdd,
                    onMinus: onMinus,
                    onTap: onQtyTap,
                  ),
          ),
        ],
      ),
    );
  }
}

class _AddBox extends StatelessWidget {
  const _AddBox({super.key, required this.soldOut, required this.name, required this.onTap});
  final bool soldOut;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: soldOut ? 'Stok habis' : 'Tambah $name',
      child: MirPressable(
        onTap: soldOut ? null : onTap,
        color: soldOut ? MirPalette.line : MirPalette.green50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: soldOut ? MirPalette.line : MirPalette.green100),
        ),
        semanticLabel: soldOut ? 'Stok habis' : 'Tambah $name',
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(Icons.add_rounded, color: soldOut ? MirPalette.ink600 : MirPalette.green700),
        ),
      ),
    );
  }
}

class _QtyBox extends StatelessWidget {
  const _QtyBox({
    super.key,
    required this.label,
    required this.name,
    required this.onAdd,
    required this.onMinus,
    this.onTap,
  });
  final String label;
  final String name;
  final VoidCallback? onAdd;
  final VoidCallback? onMinus;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget btn(IconData i, String tip, VoidCallback? f) => Tooltip(
      message: tip,
      child: MirPressable(
        onTap: f == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                f();
              },
        color: const Color(0x29FFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        semanticLabel: tip,
        child: SizedBox(width: 40, height: 40, child: Icon(i, color: cs.onPrimary, size: 20)),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, 'Kurangi $name', onMinus),
          MirPressable(
            onTap: onTap,
            semanticLabel: 'Jumlah $name $label, ketuk untuk mengetik',
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: MirPop(
                    id: label,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: MirType.bodyStrong.copyWith(
                        color: cs.onPrimary,
                        fontWeight: FontWeight.w800,
                        decoration: onTap == null ? null : TextDecoration.underline,
                        decorationColor: cs.onPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          btn(Icons.add_rounded, 'Tambah $name', onAdd),
        ],
      ),
    );
  }
}

/// Satu tujuan di dok navigasi.
class MirDockItem {
  const MirDockItem({required this.icon, required this.label, this.activeIcon, this.badge = 0, this.center = false});
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final int badge;

  /// Tombol tengah yang lebih besar (Jual / Scan).
  final bool center;
}

/// Navigasi bawah: pil gelap melayang, hanya ikon (nama tab ada di tooltip
/// dan pembaca layar). Lingkaran terang meluncur ke tab aktif; tombol tengah
/// putih bercincin emas (Jual / Scan).
class MirDockNav extends StatelessWidget {
  const MirDockNav({super.key, required this.items, required this.currentIndex, required this.onTap});
  final List<MirDockItem> items;

  /// Indeks tab aktif di [items]; -1 bila tidak ada yang aktif.
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double height = 64;

  /// Lebar maksimum pil di layar lebar.
  static const double maxWidth = 520;
  static const double bottomGap = 16;

  /// Warna pil: hijau sangat gelap dari palet (bukan hitam murni).
  static const Color surface = MirPalette.ink900;
  static const double _dot = 44;

  /// Ruang yang perlu disisakan di bawah isi layar agar tidak tertutup dok.
  static double reservedHeight(BuildContext context) =>
      height + bottomGap + MediaQuery.paddingOf(context).bottom + MirSpace.s8;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    final d = MirMotion.of(context, const Duration(milliseconds: 320));

    return Padding(
      padding: EdgeInsets.fromLTRB(MirSpace.screen, 0, MirSpace.screen, bottomGap + safe),
      // Di tablet/jendela lebar dok tidak ikut melebar: tetap pil di tengah.
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: MirSpace.s8),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(color: Color(0x4D13251A), blurRadius: 24, spreadRadius: -10, offset: Offset(0, 10)),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / items.length;
                return Stack(
                  children: [
                    // Lingkaran terang yang meluncur ke tab aktif (bukan untuk tombol tengah).
                    if (currentIndex >= 0 && !items[currentIndex].center)
                      AnimatedPositioned(
                        duration: d,
                        curve: MirMotion.curve,
                        left: slot * currentIndex + (slot - _dot) / 2,
                        top: (height - _dot) / 2,
                        child: Container(
                          width: _dot,
                          height: _dot,
                          decoration: const BoxDecoration(color: Color(0x24FFFFFF), shape: BoxShape.circle),
                        ),
                      ),
                    Row(
                      children: [
                        for (final (i, it) in items.indexed)
                          Expanded(
                            child: _DockSlot(
                              item: it,
                              selected: i == currentIndex,
                              duration: d,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onTap(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DockSlot extends StatelessWidget {
  const _DockSlot({required this.item, required this.selected, required this.duration, required this.onTap});
  final MirDockItem item;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mir = context.mir;
    final icon = AnimatedSwitcher(
      duration: duration,
      child: Icon(
        selected ? (item.activeIcon ?? item.icon) : item.icon,
        key: ValueKey(selected),
        color: item.center ? cs.primary : (selected ? MirPalette.white : MirPalette.white.withValues(alpha: 0.62)),
        size: item.center ? 28 : 26,
      ),
    );
    final withBadge = item.badge > 0 ? Badge.count(count: item.badge, backgroundColor: mir.badge, child: icon) : icon;

    return Semantics(
      button: true,
      selected: selected,
      label: item.badge > 0 ? '${item.label}, ${item.badge} baru' : item.label,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          highlightColor: const Color(0x14FFFFFF),
          splashColor: const Color(0x22FFFFFF),
          child: Center(
            child: item.center
                ? AnimatedContainer(
                    duration: duration,
                    curve: MirMotion.curve,
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: MirPalette.white,
                      shape: BoxShape.circle,
                      // Cincin emas; menebal saat halaman Jual/Scan sedang dibuka.
                      border: Border.all(color: MirPalette.gold500, width: selected ? 4 : 3),
                    ),
                    child: Center(child: withBadge),
                  )
                : SizedBox(width: 48, height: 48, child: Center(child: withBadge)),
          ),
        ),
      ),
    );
  }
}
