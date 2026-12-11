import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/printing/printer_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart' show walkIn;
import '../../../data/sales/receipt_print.dart';
import '../../../data/sales/store_info.dart';

/// Warna penanda mode latihan (pita atas layar, struk di layar).
const kTrainingColor = Color(0xFFC2410C);

/// Cetak struk ke printer Bluetooth pilihan (belum memilih → lembar pilih printer).
/// [copy] = cetak ulang dari riwayat: struk ditandai SALINAN, tidak membuat transaksi baru.
Future<bool> printReceipt(BuildContext context, Receipt r, {bool copy = false}) {
  final store = context.read<StoreInfoCubit>().state;
  return printOrPick(
    context,
    receiptBytes(r, store: store, copy: copy),
    done: copy ? 'Salinan struk dikirim ke printer' : 'Struk dikirim ke printer',
  );
}

/// Struk di layar: kepala toko, barang, total, pembayaran.
class ReceiptCard extends StatelessWidget {
  const ReceiptCard({super.key, required this.r});
  final Receipt r;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final num = t.bodyLarge?.copyWith(fontFeatures: kTabularFigures);
    final store = context.watch<StoreInfoCubit>().state;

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
            if (r.training) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 6),
                decoration: BoxDecoration(color: kTrainingColor, borderRadius: BorderRadius.circular(8)),
                child: const Text(
                  'LATIHAN · bukan bukti pembayaran',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: Space.sm),
            ],
            Text(store.name, style: t.titleMedium, textAlign: TextAlign.center),
            if (store.address != null)
              Text(
                store.address!,
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            if (r.customer.id != walkIn.id || r.cashier != null)
              Text(
                [
                  if (r.customer.id != walkIn.id) r.customer.name,
                  if (r.cashier != null) 'Kasir ${r.cashier}',
                ].join(' · '),
                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: Space.md - 4),
            const Divider(),
            const SizedBox(height: Space.sm),
            for (final l in r.lines) ...[
              Text(l.name, style: t.titleSmall),
              row(l.price == null ? l.qty : '${l.qty} × ${qty(l.price!)}', rupiah(l.subtotal)),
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
