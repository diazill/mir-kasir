import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/bento.dart';
import '../../../data/mock/mock_data.dart';

/// Cek stok (POS-10) + pintu masuk Mode Gudang (GDG-01 s/d GDG-05).
class StockScreen extends StatefulWidget {
  const StockScreen({super.key, this.initialFilter});
  final String? initialFilter;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

enum _Filter { semua, menipis, habis }

class _StockScreenState extends State<StockScreen> {
  late _Filter _filter = _Filter.values.where((f) => f.name == widget.initialFilter).firstOrNull ?? _Filter.semua;
  String _q = '';

  @override
  void didUpdateWidget(covariant StockScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialFilter != old.initialFilter && widget.initialFilter != null) {
      _filter = _Filter.values.where((f) => f.name == widget.initialFilter).firstOrNull ?? _filter;
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final list = products.where((p) {
      final f = switch (_filter) {
        _Filter.semua => true,
        _Filter.menipis => p.level == StockLevel.low,
        _Filter.habis => p.level == StockLevel.empty,
      };
      return f && (q.isEmpty || p.name.toLowerCase().contains(q) || p.brand.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Stok')),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  _GudangAction(
                    Bento.teal,
                    Icons.move_to_inbox_rounded,
                    'Terima\nbarang',
                    () => context.push('/stock/receive'),
                  ),
                  _GudangAction(
                    Bento.amber,
                    Icons.fact_check_rounded,
                    'Stok\nopname',
                    () => context.push('/stock/opname'),
                  ),
                  _GudangAction(
                    Bento.lavender,
                    Icons.qr_code_2_rounded,
                    'Daftar\nbarcode',
                    () => context.push('/stock/barcode'),
                  ),
                  _GudangAction(
                    Bento.blue,
                    Icons.qr_code_scanner_rounded,
                    'Scan\ncek stok',
                    () => context.push('/scanner'),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            sliver: SliverToBoxAdapter(
              child: SearchBar(
                hintText: 'Cari produk',
                leading: const Icon(Icons.search_rounded),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Space.md),
                children: [
                  for (final f in _Filter.values) ...[
                    Center(
                      child: FilterChip(
                        label: Text(switch (f) {
                          _Filter.semua => 'Semua',
                          _Filter.menipis => 'Menipis',
                          _Filter.habis => 'Habis',
                        }),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                  ],
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'Tidak ada produk',
                message: 'Tidak ada produk yang cocok dengan pencarian atau filter ini.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
                itemBuilder: (_, i) => _StockTile(key: ValueKey(list[i].id), product: list[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _GudangAction extends StatelessWidget {
  const _GudangAction(this.color, this.icon, this.label, this.onTap);
  final Bento color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: BentoTile(
          color: color,
          onTap: onTap,
          semanticLabel: label.replaceAll('\n', ' '),
          padding: const EdgeInsets.symmetric(vertical: Space.md - 2, horizontal: 4),
          child: Column(
            children: [
              BentoIcon(icon, color: color, size: 48),
              const SizedBox(height: Space.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: t.labelMedium?.copyWith(color: color.fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockTile extends StatelessWidget {
  const _StockTile({super.key, required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final p = product;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _detail(context),
        child: Padding(
          padding: const EdgeInsets.all(Space.md - 2),
          child: Row(
            children: [
              SizedBox(width: 64, height: 64, child: ProductImage(p, radius: Radii.md)),
              const SizedBox(width: Space.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: t.titleMedium),
                    Text(p.brand, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: Space.sm),
                    StockBadge(p),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant, size: 28),
            ],
          ),
        ),
      ),
    );
  }

  void _detail(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final p = product;

    Widget info(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(a, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
          ),
          Text(b, style: t.titleSmall),
        ],
      ),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(p.name, style: t.titleLarge),
            Text(p.brand, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: Space.md),
            Align(alignment: Alignment.centerLeft, child: StockBadge(p)),
            const SizedBox(height: Space.md),
            info('Kategori', p.category),
            info('Barcode', p.barcode ?? 'Belum ada'),
            for (final u in p.units) info('Harga per ${u.name}', rupiah(u.price)),
            info('Batas stok menipis', '${qty(p.minStockKg)} kg'),
            const SizedBox(height: Space.lg),
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.pop(ctx);
                _adjust(context);
              },
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Koreksi stok'),
            ),
          ],
        ),
      ),
    );
  }

  /// Koreksi stok dengan alasan wajib (GDG-03).
  Future<void> _adjust(BuildContext context) async {
    final amount = TextEditingController(text: qty(product.stockKg));
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Koreksi stok'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(product.name, style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: Space.md),
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Stok sebenarnya', suffixText: 'kg'),
                validator: (v) => double.tryParse((v ?? '').replaceAll(',', '.')) == null ? 'Isi angka.' : null,
              ),
              const SizedBox(height: Space.md),
              TextFormField(
                controller: reason,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alasan (wajib)',
                  hintText: 'Contoh: karung sobek, dihitung ulang',
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Tulis alasan koreksi.' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    // TODO(GDG-03): POST /stock/adjust.
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Koreksi ${product.name} terkirim')));
    }
  }
}

/// Label status stok untuk dipakai di luar file ini.
Tone toneForLevel(StockLevel l) => switch (l) {
  StockLevel.ok => Tone.success,
  StockLevel.low => Tone.warning,
  StockLevel.empty => Tone.danger,
};
