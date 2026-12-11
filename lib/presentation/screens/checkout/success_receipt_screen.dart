import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/cart_controller.dart';
import 'receipt_view.dart';

/// Transaksi tersimpan + struk (POS-07).
class SuccessReceiptScreen extends StatelessWidget {
  const SuccessReceiptScreen({super.key});

  void _print(BuildContext context, Receipt r) => printReceipt(context, r);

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
              Text(
                r.training ? 'Transaksi latihan selesai' : 'Transaksi tersimpan',
                style: t.headlineSmall,
                textAlign: TextAlign.center,
              ),
              if (r.training)
                Text(
                  'Tidak dikirim ke server. Stok dan riwayat tidak berubah.',
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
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
              ReceiptCard(r: r),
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
                      onPressed: () => _print(context, r),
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
