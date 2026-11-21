import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/warehouse/warehouse_models.dart';

/// Kamera tersedia (Android/iOS). Di Windows hanya ketik barcode dan galeri.
bool get kHasCamera =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Jumlah dengan satuan: "162,5 kg".
String qtyUnit(double v, String unit) => '${qty(v)} ${unit.toLowerCase()}';

/// "3 karung + 12,5 kg" untuk barang berkemasan; null bila satu satuan.
String? packBreakdown(WhProduct p) {
  final big = p.units.where((u) => !u.isBase && u.conversionQty > 1).toList()
    ..sort((a, b) => b.conversionQty.compareTo(a.conversionQty));
  if (big.isEmpty || p.currentStock <= 0) return null;
  final u = big.first;
  final n = (p.currentStock / u.conversionQty).floor();
  final rest = p.currentStock - n * u.conversionQty;
  if (n == 0) return null;
  return rest > 0.0005
      ? '${qty(n)} ${u.name.toLowerCase()} + ${qtyUnit(rest, p.baseUnitName)}'
      : '${qty(n)} ${u.name.toLowerCase()}';
}

/// Penanda kelengkapan: ikon + teks (bukan hanya warna).
class WhPill extends StatelessWidget {
  const WhPill({super.key, required this.label, required this.status});
  final String label;
  final MirStatus status;

  @override
  Widget build(BuildContext context) {
    final icon = switch (status) {
      MirStatus.ok => Icons.check_rounded,
      MirStatus.danger => Icons.close_rounded,
      _ => Icons.inventory_2_outlined,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: status.bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: status.fg),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MirType.caption.copyWith(color: status.fg, fontWeight: FontWeight.w800, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Status barcode, foto, dan stok satu barang.
class WhStatusRow extends StatelessWidget {
  const WhStatusRow({super.key, required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        WhPill(label: 'Barcode', status: p.hasBarcode ? MirStatus.ok : MirStatus.danger),
        WhPill(label: 'Foto', status: p.hasPhoto ? MirStatus.ok : MirStatus.danger),
        WhPill(
          label: 'Stok ${qtyUnit(p.currentStock, p.baseUnitName)}',
          status: p.stockEmpty ? MirStatus.warning : MirStatus.ok,
        ),
      ],
    );
  }
}

/// Foto barang dari server (diperkecil saat didekode), atau penampung.
ImageProvider? whImage(WhProduct p, {int width = 200}) =>
    p.imageUrl == null ? null : ResizeImage(NetworkImage(p.imageUrl!), width: width, policy: ResizeImagePolicy.fit);

/// Penghitung − angka + . Angka bisa diketuk untuk diketik (menghitung 120 bungkus
/// dengan tombol + terlalu lama). Tombol 48dp.
class WhCounter extends StatelessWidget {
  const WhCounter({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.allowDecimal = false,
    this.step = 1,
    this.min = 0,
  });

  final double value;
  final ValueChanged<double> onChanged;

  /// Untuk pembaca layar dan judul dialog ketik, mis. "Karung utuh".
  final String label;
  final bool allowDecimal;
  final double step;
  final double min;

  Future<void> _type(BuildContext context) async {
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _TypeQtyDialog(label: label, initial: value, allowDecimal: allowDecimal),
    );
    if (result != null) onChanged(result < min ? min : (allowDecimal ? result : result.roundToDouble()));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
      message: tip,
      child: MirPressable(
        onTap: onTap,
        color: onTap == null ? MirPalette.green700.withValues(alpha: 0.4) : MirPalette.green700,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        semanticLabel: tip,
        child: SizedBox(width: 48, height: 48, child: Icon(icon, color: cs.onPrimary)),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, 'Kurangi $label', value - step < min - 1e-9 ? null : () => onChanged(value - step)),
          Semantics(
            button: true,
            label: '$label ${qty(value)}, ketuk untuk mengetik',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => _type(context),
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: MirSwap(
                      id: value,
                      child: Text(qty(value), style: MirType.numberM.copyWith(color: cs.onPrimary, fontSize: null)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          btn(Icons.add_rounded, 'Tambah $label', () => onChanged(value + step)),
        ],
      ),
    );
  }
}

/// Dialog ketik jumlah. Controller dimiliki dialog sendiri, supaya tidak dibuang
/// saat animasi tutup dialog masih memakainya.
class _TypeQtyDialog extends StatefulWidget {
  const _TypeQtyDialog({required this.label, required this.initial, required this.allowDecimal});
  final String label;
  final double initial;
  final bool allowDecimal;

  @override
  State<_TypeQtyDialog> createState() => _TypeQtyDialogState();
}

class _TypeQtyDialogState extends State<_TypeQtyDialog> {
  late final _ctrl = TextEditingController(text: widget.initial == 0 ? '' : qty(widget.initial));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() {
    // Format Indonesia: titik ribuan, koma desimal.
    final v = double.tryParse(_ctrl.text.trim().replaceAll('.', '').replaceAll(',', '.'));
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.label),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(decimal: widget.allowDecimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(widget.allowDecimal ? r'[0-9.,]' : r'[0-9]'))],
        style: MirType.numberM,
        textAlign: TextAlign.center,
        onSubmitted: (_) => _done(),
        decoration: const InputDecoration(hintText: '0'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _done, child: const Text('Pakai')),
      ],
    );
  }
}

/// Pesan di lembar (gagal simpan, stok tidak cukup) dekat tombol aksi.
class WhInlineMessage extends StatelessWidget {
  const WhInlineMessage({super.key, required this.text, this.danger = true});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? MirPalette.dangerText : MirPalette.infoText;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(MirSpace.s12),
        decoration: BoxDecoration(
          color: danger ? MirPalette.dangerBg : MirPalette.infoBg,
          borderRadius: MirRadius.mediaAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(danger ? Icons.error_outline_rounded : Icons.info_outline_rounded, color: fg, size: 22),
            const SizedBox(width: MirSpace.s8),
            Expanded(
              child: Text(
                text,
                style: MirType.caption.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kepala lembar bawah: pegangan + judul + tombol tutup.
class WhSheetHeader extends StatelessWidget {
  const WhSheetHeader({super.key, required this.title, this.subtitle, required this.onClose});
  final String title;
  final String? subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: 44,
          height: 5,
          margin: const EdgeInsets.only(bottom: MirSpace.s8),
          decoration: BoxDecoration(color: MirPalette.ink300, borderRadius: BorderRadius.circular(3)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: MirType.title.copyWith(color: cs.onSurface)),
                  if (subtitle != null) Text(subtitle!, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            IconButton(tooltip: 'Tutup', onPressed: onClose, icon: const Icon(Icons.close_rounded)),
          ],
        ),
      ],
    );
  }
}

/// Konfirmasi buang isian lembar.
Future<bool> confirmDiscard(BuildContext context) => showMirConfirm(
  context,
  title: 'Buang isian?',
  message: 'Angka yang sudah diisi belum disimpan.',
  confirmLabel: 'Buang',
  cancelLabel: 'Lanjut isi',
  destructive: true,
);
