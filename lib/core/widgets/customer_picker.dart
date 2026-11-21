import 'package:flutter/material.dart';

import '../../data/mock/cart_controller.dart';
import '../../data/mock/mock_data.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'app_widgets.dart';

/// Pilih pelanggan (POS-05). "Pelanggan umum" selalu ada di atas.
Future<void> showCustomerPicker(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _CustomerSheet(),
  );
}

class _CustomerSheet extends StatefulWidget {
  const _CustomerSheet();

  @override
  State<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<_CustomerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final t = Theme.of(context).textTheme;
    final list = [
      walkIn,
      ...customers.where((c) => c.name.toLowerCase().contains(_q.toLowerCase()) || (c.phone ?? '').contains(_q)),
    ];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Pilih pelanggan', style: t.titleLarge),
                const SizedBox(height: Space.md),
                SearchBar(
                  hintText: 'Cari nama atau nomor HP',
                  leading: const Icon(Icons.search_rounded),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
              children: [
                for (final c in list)
                  _CustomerTile(
                    customer: c,
                    selected: cart.customer.id == c.id,
                    onTap: () {
                      cart.setCustomer(c);
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
          ),
          BottomActionBar(
            child: OutlinedButton.icon(
              onPressed: () => _addNew(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Tambah pelanggan baru'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addNew(BuildContext context) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pelanggan baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama'),
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Nomor HP (boleh kosong)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    // TODO(POS-05): POST /customers.
    if (ok == true && name.text.trim().isNotEmpty && context.mounted) {
      CartController.instance.setCustomer(Customer('new', name.text.trim(), phone: phone.text.trim()));
      Navigator.pop(context);
    }
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.customer, required this.selected, required this.onTap});
  final Customer customer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final c = customer;
    final isWalkIn = c.id == walkIn.id;

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Material(
        color: selected ? cs.primaryContainer : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.md + 4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.md - 2),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: selected ? cs.primary : cs.surfaceContainerHighest,
                  child: Icon(
                    isWalkIn ? Icons.person_outline_rounded : Icons.person_rounded,
                    color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: Space.md - 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: t.titleMedium),
                      if (c.phone != null && c.phone!.isNotEmpty)
                        Text(c.phone!, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                      if (c.isMember || c.debt > 0) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (c.isMember) const ToneChip('Langganan', tone: Tone.success),
                            if (c.debt > 0) ToneChip('Bon ${rupiah(c.debt)}', tone: Tone.warning),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle_rounded, color: cs.primary, size: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
