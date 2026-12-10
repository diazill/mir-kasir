import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock/cart_controller.dart';
import '../../data/mock/mock_data.dart';
import '../design/widgets/mir_data.dart' show MirQtyField;
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Label status: warna + ikon + teks (tidak bergantung warna saja).
class ToneChip extends StatelessWidget {
  const ToneChip(this.label, {super.key, this.tone = Tone.neutral, this.icon});
  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // Text.rich supaya label panjang membungkus ke baris baru, tidak meluber.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(14)),
      child: Text.rich(
        TextSpan(
          children: [
            if (icon != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(icon, size: 16, color: tone.fg),
                ),
              ),
            TextSpan(text: label),
          ],
        ),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.fg),
      ),
    );
  }
}

class StockBadge extends StatelessWidget {
  const StockBadge(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    return switch (product.level) {
      StockLevel.ok => ToneChip(product.stockLabel, tone: Tone.success, icon: Icons.check_circle_rounded),
      StockLevel.low => ToneChip('Menipis · ${product.stockLabel}', tone: Tone.warning, icon: Icons.warning_rounded),
      StockLevel.empty => const ToneChip('Habis', tone: Tone.danger, icon: Icons.block_rounded),
    };
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xs, Space.sm, 0, Space.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: cs.surfaceContainerHigh, shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: Space.lg),
            Text(title, style: t.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: Space.sm),
            Text(
              message,
              style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: Space.lg),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tombol − jumlah + berukuran besar.
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.value,
    required this.unit,
    required this.onChanged,
    this.step = 1,
    this.min = 0,
    this.large = false,
  });
  final double value;
  final String unit;
  final double step;
  final double min;
  final bool large;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final size = large ? 56.0 : 48.0;

    Widget btn(IconData icon, String tip, VoidCallback? onTap) => SizedBox(
      width: size,
      height: size,
      child: IconButton.filledTonal(
        tooltip: tip,
        onPressed: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        icon: Icon(icon, size: large ? 28 : 24),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, 'Kurangi', value - step < min ? null : () => onChanged(value - step)),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: large ? 104 : 76),
            child: Column(
              children: [
                Text(
                  qty(value),
                  textAlign: TextAlign.center,
                  style: (large ? t.headlineSmall : t.titleMedium)?.copyWith(fontFeatures: kTabularFigures),
                ),
                Text(unit, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          btn(Icons.add_rounded, 'Tambah', () => onChanged(value + step)),
        ],
      ),
    );
  }
}

/// Bilah aksi di bawah layar (zona jempol).
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLowest,
      elevation: 8,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(Space.md, Space.md - 4, Space.md, Space.md),
        child: child,
      ),
    );
  }
}

/// Ringkasan keranjang yang melayang di atas navigasi. Muncul bila ada isi.
class CartSummaryBar extends StatelessWidget {
  const CartSummaryBar({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: kEmphasized,
          transitionBuilder: (child, a) => SizeTransition(sizeFactor: a, child: child),
          child: cart.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  key: const ValueKey('bar'),
                  padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.sm + 4),
                  child: Material(
                    shape: const StadiumBorder(),
                    elevation: 6,
                    shadowColor: Colors.black45,
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(gradient: Bento.green.gradient),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => context.push('/cart'),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: cs.onPrimary,
                                child: Text('${cart.itemCount}', style: t.titleMedium?.copyWith(color: cs.primary)),
                              ),
                              const SizedBox(width: Space.md - 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Keranjang', style: t.bodySmall?.copyWith(color: cs.onPrimary)),
                                    Text(
                                      rupiah(cart.previewTotal),
                                      style: t.titleMedium?.copyWith(
                                        color: cs.onPrimary,
                                        fontFeatures: kTabularFigures,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text('Lihat', style: t.labelLarge?.copyWith(color: cs.onPrimary)),
                              const SizedBox(width: 4),
                              Icon(Icons.arrow_forward_rounded, color: cs.onPrimary),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// Bottom sheet: pilih satuan + jumlah, lalu masukkan ke keranjang (POS-03).
Future<void> showAddToCartSheet(BuildContext context, Product p) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddToCartSheet(product: p),
  );
}

class _AddToCartSheet extends StatefulWidget {
  const _AddToCartSheet({required this.product});
  final Product product;

  @override
  State<_AddToCartSheet> createState() => _AddToCartSheetState();
}

class _AddToCartSheetState extends State<_AddToCartSheet> {
  late ProductUnit unit = widget.product.mainUnit;
  double amount = 1;

  /// Pesan stok tidak cukup; lembar tetap terbuka supaya jumlah bisa dibetulkan.
  String? _problem;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p.name, style: t.titleLarge),
          const SizedBox(height: 4),
          Text(p.brand, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: Space.sm),
          Align(alignment: Alignment.centerLeft, child: StockBadge(p)),
          if (p.units.length > 1) ...[
            const SizedBox(height: Space.lg),
            Text('Satuan', style: t.titleSmall),
            const SizedBox(height: Space.sm),
            SegmentedButton<ProductUnit>(
              segments: [
                for (final u in p.units)
                  ButtonSegment(
                    value: u,
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(u.name == 'karung' ? 'Karung (${qty(u.kgPerUnit)} kg)' : 'Per ${u.name}'),
                          Text(rupiah(u.price), style: t.bodySmall),
                        ],
                      ),
                    ),
                  ),
              ],
              selected: {unit},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() {
                unit = s.first;
                amount = 1;
                _problem = null;
              }),
            ),
          ],
          const SizedBox(height: Space.lg),
          Center(
            // Ketuk angkanya untuk mengetik jumlah (mis. 37,5 kg).
            child: MirQtyField(
              value: amount,
              unit: unit.name,
              step: unit.step,
              min: unit.step < 1 ? unit.step : 1,
              allowDecimal: unit.decimal,
              onChanged: (v) => setState(() {
                amount = v;
                _problem = null;
              }),
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: Space.sm),
            Text(
              _problem!,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: cs.error, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: Space.lg),
          FilledButton.icon(
            onPressed: p.level == StockLevel.empty
                ? null
                : () {
                    final problem = CartController.instance.add(p, unit, amount);
                    if (problem != null) {
                      HapticFeedback.heavyImpact();
                      setState(() => _problem = problem);
                      return;
                    }
                    HapticFeedback.mediumImpact();
                    Navigator.pop(context);
                  },
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: Text(
              p.level == StockLevel.empty ? 'Stok habis' : 'Tambah · ${rupiah((unit.price * amount).round())}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak ikon berwarna untuk daftar.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone, this.size = 52});
  final IconData icon;
  final Tone? tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone?.bg ?? cs.primaryContainer, borderRadius: BorderRadius.circular(Radii.md)),
      child: Icon(icon, color: tone?.fg ?? cs.onPrimaryContainer, size: size * 0.5),
    );
  }
}
