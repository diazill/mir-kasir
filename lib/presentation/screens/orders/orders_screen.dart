import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/mock_data.dart';

/// Pesanan dari toko online (POS-09).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

Tone toneOf(OrderStatus s) => switch (s) {
  OrderStatus.baru => Tone.info,
  OrderStatus.diproses => Tone.warning,
  OrderStatus.siap => Tone.success,
  OrderStatus.selesai => Tone.neutral,
};

IconData iconOf(OrderStatus s) => switch (s) {
  OrderStatus.baru => Icons.fiber_new_rounded,
  OrderStatus.diproses => Icons.inventory_rounded,
  OrderStatus.siap => Icons.check_circle_rounded,
  OrderStatus.selesai => Icons.done_all_rounded,
};

class _OrdersScreenState extends State<OrdersScreen> {
  OrderStatus _tab = OrderStatus.baru;

  @override
  Widget build(BuildContext context) {
    final list = orders.where((o) => o.status == _tab).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan online')),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              children: [
                for (final s in OrderStatus.values) ...[
                  Center(
                    child: FilterChip(
                      label: Text('${s.label} (${orders.where((o) => o.status == s).length})'),
                      selected: _tab == s,
                      onSelected: (_) => setState(() => _tab = s),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              // TODO(POS-09): GET /pos/orders.
              onRefresh: () => Future.delayed(const Duration(milliseconds: 600)),
              child: list.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(
                          height: 360,
                          child: EmptyState(
                            icon: Icons.inbox_outlined,
                            title: 'Tidak ada pesanan ${_tab.label.toLowerCase()}',
                            message: 'Tarik layar ke bawah untuk memuat ulang.',
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.lg),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: Space.sm + 2),
                      itemBuilder: (_, i) =>
                          _OrderCard(key: ValueKey(list[i].id), order: list[i], onChanged: () => setState(() {})),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({super.key, required this.order, required this.onChanged});
  final OnlineOrder order;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final o = order;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: Space.sm,
                      runSpacing: Space.sm,
                      children: [
                        ToneChip(o.status.label, tone: toneOf(o.status), icon: iconOf(o.status)),
                        ToneChip(
                          o.delivery ? 'Diantar' : 'Ambil di toko',
                          icon: o.delivery ? Icons.local_shipping_outlined : Icons.storefront_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Text(jam(o.time), style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: Space.md - 4),
              Text(o.customer, style: t.titleMedium),
              Text('${o.id} · ${o.items.length} barang', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: Space.sm),
              Text(o.items.join('\n'), style: t.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: Space.md - 4),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(rupiah(o.total), style: t.titleLarge?.copyWith(fontFeatures: kTabularFigures)),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  if (_nextLabel(o.status) != null)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                      onPressed: () => _advance(context),
                      child: Text(_nextLabel(o.status)!),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _nextLabel(OrderStatus s) => switch (s) {
    OrderStatus.baru => 'Proses',
    OrderStatus.diproses => 'Tandai siap',
    OrderStatus.siap => 'Serahkan',
    OrderStatus.selesai => null,
  };

  void _advance(BuildContext context) {
    // TODO(POS-09): PATCH /pos/orders/{id}/status.
    final before = order.status;
    order.status = OrderStatus.values[before.index + 1];
    HapticFeedback.mediumImpact();
    onChanged();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${order.id} dipindah ke ${order.status.label}'),
          action: SnackBarAction(
            label: 'Batalkan',
            onPressed: () {
              order.status = before;
              onChanged();
            },
          ),
        ),
      );
  }

  void _openDetail(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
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
            Row(
              children: [
                Expanded(child: Text(order.id, style: t.titleLarge)),
                ToneChip(order.status.label, tone: toneOf(order.status), icon: iconOf(order.status)),
              ],
            ),
            const SizedBox(height: Space.xs),
            Text('${order.customer} · ${jam(order.time)}', style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: Space.md),
            const Divider(),
            const SizedBox(height: Space.sm),
            for (final it in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, color: cs.onSurfaceVariant),
                    const SizedBox(width: Space.md - 4),
                    Expanded(child: Text(it, style: t.bodyLarge)),
                  ],
                ),
              ),
            const SizedBox(height: Space.sm),
            const Divider(),
            const SizedBox(height: Space.md - 4),
            Row(
              children: [
                Text('Total', style: t.titleMedium),
                const Spacer(),
                Text(rupiah(order.total), style: t.titleLarge?.copyWith(fontFeatures: kTabularFigures)),
              ],
            ),
            const SizedBox(height: Space.lg),
            if (_nextLabel(order.status) != null)
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _advance(context);
                },
                child: Text(_nextLabel(order.status)!),
              ),
          ],
        ),
      ),
    );
  }
}
