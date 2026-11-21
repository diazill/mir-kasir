import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/bento.dart';
import '../../../core/widgets/customer_picker.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';

/// Keranjang (POS-03, POS-04). Total di sini pratinjau; angka final dari server.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined, size: 32),
        title: const Text('Kosongkan keranjang?'),
        content: const Text('Semua barang di keranjang akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (ok == true) CartController.instance.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;

    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final t = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(
            title: Text(cart.isEmpty ? 'Keranjang' : 'Keranjang (${cart.itemCount})'),
            actions: [
              if (!cart.isEmpty) TextButton(onPressed: () => _confirmClear(context), child: const Text('Kosongkan')),
              const SizedBox(width: Space.sm),
            ],
          ),
          body: cart.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Keranjang kosong',
                  message: 'Scan barcode atau cari produk untuk mulai menjual.',
                  actionLabel: 'Cari produk',
                  onAction: () => context.go('/sell'),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
                  children: [
                    _CustomerRow(customer: cart.customer),
                    const SizedBox(height: Space.md),
                    for (final (i, line) in cart.lines.indexed) ...[
                      _LineCard(key: ObjectKey(line), line: line, index: i),
                      const SizedBox(height: Space.sm + 2),
                    ],
                    TextButton.icon(
                      onPressed: () => context.go('/sell'),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah barang lain'),
                    ),
                    const SizedBox(height: Space.md),
                    Container(
                      padding: const EdgeInsets.all(Space.md),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, color: cs.onSurfaceVariant),
                          const SizedBox(width: Space.md - 4),
                          Expanded(
                            child: Text(
                              'Total ini perkiraan. Harga dan stok dicek ulang oleh sistem saat transaksi disimpan.',
                              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: cart.isEmpty
              ? null
              : BottomActionBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text('Perkiraan total', style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                          ),
                          const SizedBox(width: Space.sm),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                rupiah(cart.previewTotal),
                                style: t.headlineSmall?.copyWith(fontFeatures: kTabularFigures),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.md - 4),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => context.push('/checkout'),
                          icon: const Icon(Icons.payments_rounded),
                          label: const Text('Lanjut ke pembayaran'),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.customer});
  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Material(
      color: cs.secondaryContainer,
      borderRadius: BorderRadius.circular(Radii.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showCustomerPicker(context),
        child: Padding(
          padding: const EdgeInsets.all(Space.md - 2),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: cs.onSecondaryContainer,
                child: Icon(Icons.person_rounded, color: cs.secondaryContainer),
              ),
              const SizedBox(width: Space.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pelanggan', style: t.bodySmall?.copyWith(color: cs.onSecondaryContainer)),
                    Text(
                      customer.name,
                      style: t.titleMedium?.copyWith(color: cs.onSecondaryContainer),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text('Ganti', style: t.labelLarge?.copyWith(color: cs.onSecondaryContainer)),
            ],
          ),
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
    final ctrl = TextEditingController(text: line.note);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catatan barang'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Contoh: karung dipisah, antar ke mobil'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (res != null) CartController.instance.setNote(line, res);
  }

  void _remove(BuildContext context) {
    final cart = CartController.instance;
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
    final t = Theme.of(context).textTheme;
    final cart = CartController.instance;
    final p = line.product;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.md, Space.md - 4, Space.xs, Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: Space.xs, right: Space.md - 4),
                  child: SizedBox(width: 60, height: 60, child: ProductImage(p, radius: Radii.md)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: Space.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: t.titleMedium),
                        Text(
                          '${rupiah(line.unit.price)} / ${line.unit.name}',
                          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus ${p.name}',
                  onPressed: () => _remove(context),
                  icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                ),
              ],
            ),
            if (p.units.length > 1) ...[
              const SizedBox(height: Space.sm),
              Wrap(
                spacing: Space.sm,
                children: [
                  for (final u in p.units)
                    ChoiceChip(label: Text(u.name), selected: line.unit == u, onSelected: (_) => cart.setUnit(line, u)),
                ],
              ),
            ],
            const SizedBox(height: Space.md - 4),
            Padding(
              padding: const EdgeInsets.only(right: Space.md - 4),
              child: Row(
                children: [
                  QtyStepper(
                    value: line.qty,
                    unit: line.unit.name,
                    step: line.unit.step,
                    onChanged: (v) => cart.setQty(line, v),
                  ),
                  const Spacer(),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(rupiah(line.subtotal), style: t.titleLarge?.copyWith(fontFeatures: kTabularFigures)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xs),
            TextButton.icon(
              onPressed: () => _editNote(context),
              icon: Icon(line.note.isEmpty ? Icons.edit_note_rounded : Icons.sticky_note_2_outlined),
              label: Text(
                line.note.isEmpty ? 'Tambah catatan' : line.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
