import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/format.dart';
import '../theme/mir_colors.dart';
import '../tokens/mir_motion.dart';
import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import 'mir_buttons.dart';
import 'mir_motion_widgets.dart';

/// Harga rupiah dengan digit sama lebar.
class MirPrice extends StatelessWidget {
  const MirPrice(this.amount, {super.key, this.style, this.color});
  final num amount;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      rupiah(amount),
      maxLines: 1,
      style: (style ?? MirType.price).copyWith(color: color ?? Theme.of(context).colorScheme.onSurface),
    );
  }
}

/// Foto produk. Tanpa foto: bingkai netral, bukan ikon tiruan produk.
class MirProductImage extends StatelessWidget {
  const MirProductImage({super.key, this.image, this.radius = MirRadius.media, this.showLabel = true});
  final ImageProvider? image;
  final double radius;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: MirPalette.canvas,
      // Mengecil bila bingkai sempit atau teks sistem diperbesar.
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(MirSpace.s8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.image_outlined, color: MirPalette.ink600, size: 28),
                if (showLabel) ...[
                  const SizedBox(height: 4),
                  Text('Foto belum ada', style: MirType.caption.copyWith(color: MirPalette.ink600)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: image == null
          ? placeholder
          : Image(
              image: image!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
              // Foto dari internet: tampilkan kotak kosong dulu, lalu foto memudar masuk.
              frameBuilder: (context, child, frame, sync) => sync
                  ? child
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: MirPalette.canvas),
                        AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: MirMotion.of(context, MirMotion.base),
                          curve: MirMotion.curve,
                          child: child,
                        ),
                      ],
                    ),
            ),
    );
  }
}

/// Kartu produk untuk grid Jual.
class MirProductCard extends StatelessWidget {
  const MirProductCard({
    super.key,
    required this.name,
    required this.price,
    required this.onAdd,
    this.onTap,
    this.image,
    this.caption,
    this.captionStatus,
    this.qtyLabel,
    this.soldOut = false,
  });

  final String name;
  final num price;
  final VoidCallback? onAdd;
  final VoidCallback? onTap;
  final ImageProvider? image;

  /// Baris kecil di bawah nama, mis. "per kg · stok 220".
  final String? caption;
  final MirStatus? captionStatus;

  /// Jumlah di keranjang, mis. "2 kg". Tampil sebagai lencana di sudut foto.
  final String? qtyLabel;
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final mir = context.mir;
    final cs = Theme.of(context).colorScheme;

    return MirPressable(
      onTap: onTap ?? onAdd,
      color: MirPalette.white,
      shape: RoundedRectangleBorder(borderRadius: MirRadius.cardAll),
      semanticLabel: '$name, ${rupiah(price)}${qtyLabel == null ? '' : ', di keranjang $qtyLabel'}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(MirSpace.s8, MirSpace.s8, MirSpace.s8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: soldOut ? 0.45 : 1,
                    child: MirProductImage(image: image),
                  ),
                  // Lencana jumlah "muncul" saat barang ditambah, dan muncul ulang
                  // setiap jumlahnya berubah: tanda bahwa ketukan tercatat.
                  Positioned(
                    top: MirSpace.s8,
                    right: MirSpace.s8,
                    child: MirPop(
                      id: qtyLabel,
                      alignment: Alignment.topRight,
                      child: qtyLabel == null
                          ? null
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: 4),
                              decoration: ShapeDecoration(color: mir.action, shape: const StadiumBorder()),
                              child: Text(
                                qtyLabel!,
                                style: MirType.caption.copyWith(color: mir.onAction, fontWeight: FontWeight.w800),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: MirSpace.s8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MirSpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MirType.item.copyWith(color: cs.onSurface),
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
                  const SizedBox(height: MirSpace.s4),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: MirPrice(price),
                        ),
                      ),
                      const SizedBox(width: MirSpace.s4),
                      // Tombol + punya area sentuh sendiri: tambah cepat satu satuan.
                      Tooltip(
                        message: soldOut ? 'Stok habis' : 'Tambah $name',
                        child: MirPressable(
                          onTap: soldOut ? null : onAdd,
                          color: soldOut ? MirPalette.line : mir.action,
                          shape: const CircleBorder(),
                          semanticLabel: soldOut ? 'Stok habis' : 'Tambah $name',
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.add_rounded, color: soldOut ? MirPalette.ink600 : mir.onAction),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ubin beranda: lingkaran ikon, angka atau panah, label.
class MirStatTile extends StatelessWidget {
  const MirStatTile({super.key, required this.icon, required this.label, required this.onTap, this.count});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Angka di kanan atas. Kosong → panah.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final mir = context.mir;
    final cs = Theme.of(context).colorScheme;
    return MirPressable(
      onTap: onTap,
      color: MirPalette.white,
      shape: RoundedRectangleBorder(borderRadius: MirRadius.cardAll),
      semanticLabel: count == null ? label : '$count $label',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: mir.actionSoft, shape: BoxShape.circle),
                  child: Icon(icon, color: mir.onActionSoft),
                ),
                const Spacer(),
                if (count != null)
                  MirSwap(
                    id: count!,
                    alignment: Alignment.centerRight,
                    child: Text('$count', style: MirType.numberL.copyWith(color: cs.onSurface)),
                  )
                else
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: MirSpace.s8),
            Text(label, style: MirType.item.copyWith(color: cs.onSurface)),
          ],
        ),
      ),
    );
  }
}

/// Tumpukan foto bundar untuk kartu "Nota berjalan".
class MirPhotoStack extends StatelessWidget {
  const MirPhotoStack({super.key, required this.images, this.size = 44});
  final List<ImageProvider?> images;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = images.take(3).toList();
    return SizedBox(
      width: size + (shown.length - 1).clamp(0, 2) * (size - 14),
      height: size,
      child: Stack(
        children: [
          for (final (i, img) in shown.indexed)
            Positioned(
              left: i * (size - 14),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: MirPalette.white, width: 3),
                ),
                child: MirProductImage(image: img, radius: size, showLabel: false),
              ),
            ),
        ],
      ),
    );
  }
}

/// Cincin progres untuk kartu "Opname berjalan".
class MirProgressRing extends StatelessWidget {
  const MirProgressRing({super.key, required this.value, this.size = 48});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        value: value,
        strokeWidth: 7,
        strokeCap: StrokeCap.round,
        color: Theme.of(context).colorScheme.primary,
        backgroundColor: MirPalette.line,
        semanticsLabel: 'Progres',
        semanticsValue: '${(value * 100).round()}%',
      ),
    );
  }
}

/// Kartu pekerjaan yang sedang berjalan (nota atau opname).
class MirRunningCard extends StatelessWidget {
  const MirRunningCard({
    super.key,
    required this.leading,
    required this.caption,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final Widget leading;
  final String caption;
  final String title;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, MirSpace.s12, MirSpace.s12, MirSpace.s12),
      decoration: BoxDecoration(
        color: MirPalette.card,
        borderRadius: MirRadius.cardAll,
        border: Border.all(color: MirPalette.line),
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: MirSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MirSwap(
                    id: title,
                    child: Text(title, style: MirType.section.copyWith(color: cs.onSurface)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: MirSpace.s8),
          MirPressable(
            onTap: onAction,
            color: cs.primary,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: MirSpace.s12),
              child: Text(actionLabel, style: MirType.button.copyWith(color: cs.onPrimary)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog ketik jumlah (mis. 37,5 kg) dengan keyboard angka. Titik dan koma sama-sama desimal.
/// Null = batal atau isian tidak sah.
Future<double?> showMirQtyInput(
  BuildContext context, {
  required String title,
  required String unit,
  double? value,
  bool allowDecimal = false,
  double min = 0,
}) async {
  final v = value;
  final ctrl = TextEditingController(
    text: v == null ? '' : (v % 1 == 0 ? v.toInt().toString() : v.toString().replaceAll('.', ',')),
  );
  ctrl.selection = TextSelection(baseOffset: 0, extentOffset: ctrl.text.length);
  double? parse(String s) {
    final n = double.tryParse(s.trim().replaceAll(',', '.'));
    if (n == null || n <= 0 || n < min) return null;
    return allowDecimal ? n : n.roundToDouble();
  }

  final res = await showDialog<double>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final ok = parse(ctrl.text) != null;
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(allowDecimal ? r'[0-9.,]' : r'[0-9]'))],
            style: MirType.numberL,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              suffixText: unit,
              helperText: allowDecimal ? 'Boleh pecahan, mis. 37,5' : 'Bilangan bulat',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (s) {
              final n = parse(s);
              if (n != null) Navigator.pop(ctx, n);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(onPressed: ok ? () => Navigator.pop(ctx, parse(ctrl.text)) : null, child: const Text('Pakai')),
          ],
        );
      },
    ),
  );
  return res;
}

/// Jumlah: tombol − dan +, dan angkanya bisa diketik (kotak putih bergaris + ikon pensil).
class MirQtyField extends StatelessWidget {
  const MirQtyField({
    super.key,
    required this.value,
    required this.unit,
    required this.onChanged,
    this.step = 1,
    this.min = 0,
    this.allowDecimal = false,
  });

  final double value;
  final String unit;
  final ValueChanged<double> onChanged;
  final double step;
  final double min;

  /// Mengikuti `allow_decimal_qty` dari backend.
  final bool allowDecimal;

  Future<void> _type(BuildContext context) async {
    final res = await showMirQtyInput(
      context,
      title: 'Jumlah ($unit)',
      unit: unit,
      value: value,
      allowDecimal: allowDecimal,
      min: min,
    );
    if (res != null) onChanged(res);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: const ShapeDecoration(color: MirPalette.canvas, shape: StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MirCircleButton(
            icon: Icons.remove_rounded,
            tooltip: 'Kurangi',
            onPressed: value - step < min ? null : () => onChanged(value - step),
          ),
          MirPressable(
            onTap: () => _type(context),
            semanticLabel: 'Jumlah ${qty(value)} $unit, ketuk untuk mengetik',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 84, minHeight: 44),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: MirSpace.s8, vertical: 6),
                decoration: BoxDecoration(
                  color: MirPalette.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MirPalette.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${qty(value)} $unit', style: MirType.price.copyWith(color: cs.onSurface)),
                    const SizedBox(width: 4),
                    Icon(Icons.edit_rounded, size: 16, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ),
          MirCircleButton(
            icon: Icons.add_rounded,
            tooltip: 'Tambah',
            style: MirCircleStyle.primary,
            onPressed: () => onChanged(value + step),
          ),
        ],
      ),
    );
  }
}
