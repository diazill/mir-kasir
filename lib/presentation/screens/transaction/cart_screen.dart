import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/mock/cart_controller.dart';
import '../../widgets/held_notes.dart';

/// Nota berjalan (POS-03). Total di sini perkiraan; angka final dari server.
///
/// Pilihan pelanggan disembunyikan: harga langganan dan bon ditunda pemilik,
/// jadi semua nota tercatat sebagai pembeli umum.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showMirConfirm(
      context,
      icon: Icons.delete_sweep_outlined,
      title: 'Kosongkan nota?',
      message: 'Semua barang di nota ini akan dihapus.',
      confirmLabel: 'Kosongkan',
      destructive: true,
    );
    if (ok) CartController.instance.clear();
  }

  void _back(BuildContext context) => context.canPop() ? context.pop() : context.go('/sell');

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: MirPalette.canvas,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Kepala: kembali, judul + jumlah barang, Kosongkan.
                Padding(
                  padding: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s8, MirSpace.s8, MirSpace.s8),
                  child: MirCentered(
                    maxWidth: 720,
                    child: Row(
                      children: [
                        MirCircleButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Kembali',
                          onPressed: () => _back(context),
                        ),
                        const SizedBox(width: MirSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cart.activeLabel == null ? 'Nota' : 'Nota ${cart.activeLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MirType.title.copyWith(color: cs.onSurface),
                              ),
                              Text(
                                cart.isEmpty ? 'Belum ada barang' : '${cart.itemCount} barang',
                                style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (!cart.isEmpty)
                          // Pelanggan masih memilih: tahan nota, layani pelanggan berikutnya.
                          TextButton.icon(
                            onPressed: () async {
                              if (await holdCurrentNote(context) && context.mounted) _back(context);
                            },
                            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                            icon: const Icon(Icons.pause_rounded),
                            label: const Text('Tahan'),
                          ),
                        if (!cart.isEmpty)
                          // Ikon saja (ada konfirmasi): ruang kepala dipakai juga oleh "Tahan".
                          IconButton(
                            tooltip: 'Kosongkan nota',
                            onPressed: () => _confirmClear(context),
                            color: MirPalette.dangerText,
                            style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                            icon: const Icon(Icons.delete_sweep_outlined),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: cart.isEmpty
                      ? MirEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'Nota masih kosong',
                          message: 'Scan barcode atau cari barang untuk mulai menjual.',
                          actionLabel: 'Cari barang',
                          onAction: () => context.go('/sell'),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            MirSpace.screen,
                            MirSpace.s4,
                            MirSpace.screen,
                            MirSpace.s24,
                          ),
                          children: [
                            for (final (i, line) in cart.lines.indexed) ...[
                              MirCentered(
                                maxWidth: 720,
                                child: _LineCard(key: ObjectKey(line), line: line, index: i),
                              ),
                              const SizedBox(height: MirSpace.s12),
                            ],
                            MirCentered(
                              maxWidth: 720,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => context.go('/sell'),
                                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Tambah barang lain'),
                                ),
                              ),
                            ),
                            const SizedBox(height: MirSpace.s8),
                            if (cart.held.isNotEmpty)
                              MirCentered(
                                maxWidth: 720,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: MirSpace.s8),
                                  child: Text(
                                    '${cart.held.length} nota lain sedang ditahan. Lanjutkan dari layar Jual.',
                                    style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                                  ),
                                ),
                              ),
                            MirCentered(maxWidth: 720, child: _EstimateNote()),
                          ],
                        ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: cart.isEmpty ? null : _TotalBar(total: cart.previewTotal),
        );
      },
    );
  }
}

class _EstimateNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(MirSpace.s12),
      decoration: BoxDecoration(color: MirPalette.green50, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: cs.primary, size: 22),
          const SizedBox(width: MirSpace.s12),
          Expanded(
            child: Text(
              'Total ini perkiraan. Harga dan stok dicek ulang oleh sistem saat nota disimpan.',
              style: MirType.caption.copyWith(color: MirPalette.ink900, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalBar extends StatelessWidget {
  const _TotalBar({required this.total});
  final int total;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.fromLTRB(
        MirSpace.screen,
        MirSpace.s12,
        MirSpace.screen,
        MirSpace.s12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: MirPalette.card,
        border: Border(top: BorderSide(color: MirPalette.line)),
      ),
      child: MirCentered(
        maxWidth: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Perkiraan total', style: MirType.body.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(width: MirSpace.s8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: MirSwap(
                      id: total,
                      child: Text(rupiah(total), style: MirType.numberM.copyWith(color: cs.primary)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: MirSpace.s12),
            MirPrimaryButton(
              label: 'Lanjut ke pembayaran',
              icon: Icons.payments_rounded,
              onPressed: () => context.push('/checkout'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({super.key, required this.line, required this.index});
  final CartLine line;
  final int index;

  Future<void> _editNote(BuildContext context) async {
    final res = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(initial: line.note),
    );
    if (res != null) CartController.instance.setNote(line, res);
  }

  void _remove(BuildContext context) {
    final cart = CartController.instance;
    HapticFeedback.mediumImpact();
    cart.remove(line);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${line.product.name} dihapus'),
          action: SnackBarAction(label: 'Batalkan', onPressed: () => cart.insertAt(index, line)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;
    final p = line.product;
    final image = p.imageAsset != null
        ? AssetImage(p.imageAsset!) as ImageProvider
        : p.imageUrl != null
        ? ResizeImage(NetworkImage(p.imageUrl!), width: 160, policy: ResizeImagePolicy.fit)
        : null;

    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(MirSpace.s12, MirSpace.s12, MirSpace.s4, MirSpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 56, height: 56, child: MirProductImage(image: image, radius: 14, showLabel: false)),
              const SizedBox(width: MirSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MirType.bodyStrong.copyWith(color: cs.onSurface, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rupiah(line.unit.price)} / ${line.unit.name}',
                      style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus ${p.name}',
                onPressed: () => _remove(context),
                icon: const Icon(Icons.delete_outline_rounded, color: MirPalette.dangerText),
              ),
            ],
          ),
          if (p.units.length > 1) ...[
            const SizedBox(height: MirSpace.s8),
            Wrap(
              spacing: MirSpace.s8,
              runSpacing: MirSpace.s8,
              children: [
                for (final u in p.units)
                  ChoiceChip(
                    label: Text(u.name),
                    selected: line.unit == u,
                    onSelected: (_) => showCartProblem(context, cart.setUnit(line, u)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: MirSpace.s12),
          Padding(
            padding: const EdgeInsets.only(right: MirSpace.s8),
            child: Row(
              children: [
                MirQtyField(
                  value: line.qty,
                  unit: line.unit.name,
                  step: line.unit.step,
                  min: line.unit.step < 1 ? line.unit.step : 1,
                  allowDecimal: line.unit.decimal,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    showCartProblem(context, cart.setQty(line, v));
                  },
                ),
                const SizedBox(width: MirSpace.s8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MirSwap(
                        id: line.subtotal,
                        child: Text(rupiah(line.subtotal), style: MirType.price.copyWith(color: cs.onSurface)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (cart.overStock(line)) ...[
            const SizedBox(height: MirSpace.s8),
            Padding(
              padding: const EdgeInsets.only(right: MirSpace.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: MirPalette.dangerText, size: 20),
                  const SizedBox(width: MirSpace.s8),
                  Expanded(
                    child: Text(
                      p.stockKg <= 0
                          ? 'Stok habis. Hapus barang ini atau kurangi jumlahnya.'
                          : 'Stok tinggal ${p.stockLabel}. Kurangi jumlahnya.',
                      style: MirType.caption.copyWith(color: MirPalette.dangerText, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: MirSpace.s4),
          TextButton.icon(
            onPressed: () => _editNote(context),
            style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
            icon: Icon(line.note.isEmpty ? Icons.edit_note_rounded : Icons.sticky_note_2_outlined),
            label: Text(line.note.isEmpty ? 'Tambah catatan' : line.note, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial});
  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catatan barang'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Contoh: karung dipisah, antar ke mobil'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, _ctrl.text.trim()), child: const Text('Simpan')),
      ],
    );
  }
}
