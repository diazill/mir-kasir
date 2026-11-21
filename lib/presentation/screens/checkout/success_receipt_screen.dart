import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/cart_controller.dart';

/// Transaksi tersimpan + struk (POS-07).
class SuccessReceiptScreen extends StatelessWidget {
  const SuccessReceiptScreen({super.key});

  void _print(BuildContext context) {
    // TODO(POS-07): cetak ESC/POS ke printer Bluetooth.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Printer belum terhubung. Transaksi tetap tersimpan.'),
        action: SnackBarAction(label: 'Atur printer', onPressed: () => context.push('/settings')),
      ),
    );
  }

  void _whatsapp(BuildContext context) {
    // TODO(POS-07): bagikan struk lewat WhatsApp.
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kirim lewat WhatsApp belum tersedia.')));
  }

  @override
  Widget build(BuildContext context) {
    final r = CartController.instance.lastReceipt;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    if (r == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Belum ada struk',
          message: 'Selesaikan penjualan dulu.',
          actionLabel: 'Ke halaman jual',
          onAction: () => context.go('/sell'),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/sell');
      },
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Space.md, Space.lg, Space.md, Space.lg),
            children: [
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, size: 52, color: cs.onPrimary),
                ),
              ),
              const SizedBox(height: Space.md),
              Text('Transaksi tersimpan', style: t.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: Space.xs),
              Text(
                '${r.number} · ${jam(r.time)}',
                style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.lg),
              if (r.change > 0) ...[
                Container(
                  padding: const EdgeInsets.all(Space.md),
                  decoration: BoxDecoration(color: Tone.success.bg, borderRadius: BorderRadius.circular(Radii.lg)),
                  child: Column(
                    children: [
                      Text('Kembalian', style: t.titleSmall?.copyWith(color: Tone.success.fg)),
                      Text(
                        rupiah(r.change),
                        style: t.displaySmall?.copyWith(color: Tone.success.fg, fontFeatures: kTabularFigures),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.md),
              ],
              _ReceiptCard(r: r),
            ],
          ),
        ),
        bottomNavigationBar: BottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _print(context),
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('Cetak'),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _whatsapp(context),
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.sm),
              FilledButton.tonalIcon(
                onPressed: () => context.go('/sell'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Transaksi baru'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.r});
  final Receipt r;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final num = t.bodyLarge?.copyWith(fontFeatures: kTabularFigures);

    Widget row(String a, String b, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(a, style: style ?? t.bodyLarge)),
          Text(b, style: style ?? num),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg - 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mir Pakan Ternak', style: t.titleMedium, textAlign: TextAlign.center),
            Text(
              r.customer.name,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Space.md - 4),
            const Divider(),
            const SizedBox(height: Space.sm),
            for (final (name, q, sub) in r.lines) ...[
              Text(name, style: t.titleSmall),
              row(q, rupiah(sub)),
              const SizedBox(height: Space.xs),
            ],
            const SizedBox(height: Space.xs),
            const Divider(),
            const SizedBox(height: Space.sm),
            row('Total', rupiah(r.total), style: t.titleLarge?.copyWith(fontFeatures: kTabularFigures)),
            row('Bayar (${r.method.label})', rupiah(r.paid)),
            if (r.change > 0) row('Kembalian', rupiah(r.change)),
            if (r.unpaid > 0)
              row(
                'Sisa (bon)',
                rupiah(r.unpaid),
                style: t.bodyLarge?.copyWith(color: Tone.warning.fg, fontWeight: FontWeight.w700),
              ),
          ],
        ),
      ),
    );
  }
}
