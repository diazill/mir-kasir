import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/mock_data.dart';

/// Stok opname: hitung fisik, bandingkan, ajukan ke admin (GDG-04).
class StockOpnameScreen extends StatefulWidget {
  const StockOpnameScreen({super.key});

  @override
  State<StockOpnameScreen> createState() => _StockOpnameScreenState();
}

class _StockOpnameScreenState extends State<StockOpnameScreen> {
  final Map<String, double> _counted = {};
  final Map<String, TextEditingController> _ctrls = {};

  TextEditingController _ctrl(Product p) => _ctrls.putIfAbsent(p.id, TextEditingController.new);

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _diffCount =>
      _counted.entries.where((e) => e.value != products.firstWhere((p) => p.id == e.key).stockKg).length;

  Future<void> _submit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.send_rounded, size: 32),
        title: const Text('Ajukan penyesuaian?'),
        content: Text(
          '${_counted.length} produk sudah dihitung, $_diffCount berbeda dengan sistem. Admin perlu menyetujui sebelum stok berubah.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Periksa lagi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ajukan')),
        ],
      ),
    );
    // TODO(GDG-04): POST /stock/opname.
    if (ok == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Opname terkirim. Menunggu persetujuan admin.')));
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final done = _counted.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Stok opname')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
        children: [
          Container(
            padding: const EdgeInsets.all(Space.md),
            decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(Radii.lg)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Sudah dihitung', style: t.titleSmall)),
                    const SizedBox(width: Space.sm),
                    Text('$done dari ${products.length}', style: t.titleSmall),
                  ],
                ),
                const SizedBox(height: Space.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: done / products.length,
                    minHeight: 10,
                    backgroundColor: cs.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: Space.sm),
                Text(
                  'Isi jumlah fisik dalam kg. Kosongkan bila belum dihitung.',
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          for (final p in products) ...[
            _OpnameRow(
              key: ValueKey(p.id),
              product: p,
              controller: _ctrl(p),
              counted: _counted[p.id],
              onChanged: (v) => setState(() {
                if (v == null) {
                  _counted.remove(p.id);
                } else {
                  _counted[p.id] = v;
                }
              }),
            ),
            const SizedBox(height: Space.sm),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: done == 0 ? null : _submit,
          icon: const Icon(Icons.send_rounded),
          label: Text(done == 0 ? 'Belum ada yang dihitung' : 'Ajukan $done produk'),
        ),
      ),
    );
  }
}

class _OpnameRow extends StatelessWidget {
  const _OpnameRow({
    super.key,
    required this.product,
    required this.controller,
    required this.counted,
    required this.onChanged,
  });
  final Product product;
  final TextEditingController controller;
  final double? counted;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final diff = counted == null ? null : counted! - product.stockKg;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.md - 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(product.name, style: t.titleMedium),
            Text('Sistem: ${qty(product.stockKg)} kg', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: Space.md - 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 150,
                  child: TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: t.bodyLarge?.copyWith(fontFeatures: kTabularFigures),
                    decoration: const InputDecoration(labelText: 'Fisik', suffixText: 'kg', isDense: true),
                    onChanged: (v) => onChanged(v.trim().isEmpty ? null : double.tryParse(v.replaceAll(',', '.'))),
                  ),
                ),
                const SizedBox(width: Space.md - 4),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: diff == null
                        ? const ToneChip('Belum dihitung')
                        : diff == 0
                        ? const ToneChip('Sesuai', tone: Tone.success, icon: Icons.check_circle_rounded)
                        : ToneChip(
                            '${diff > 0 ? '+' : ''}${qty(diff)} kg',
                            tone: Tone.warning,
                            icon: Icons.compare_arrows_rounded,
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
