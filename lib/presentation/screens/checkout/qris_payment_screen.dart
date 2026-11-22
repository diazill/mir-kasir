import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/cart_controller.dart';
import 'checkout_common.dart';

/// Bayar QRIS / transfer manual: kasir mengonfirmasi dana masuk (POS-06).
class QrisPaymentScreen extends StatefulWidget {
  const QrisPaymentScreen({super.key});

  @override
  State<QrisPaymentScreen> createState() => _QrisPaymentScreenState();
}

class _QrisPaymentScreenState extends State<QrisPaymentScreen> {
  bool _confirmed = false;

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final isQris = cart.method == PayMethod.qris;

    final steps = isQris
        ? [
            'Tunjukkan QRIS toko di meja kasir.',
            'Pembeli memasukkan nominal persis seperti di atas.',
            'Cek notifikasi dana masuk di HP toko.',
          ]
        : [
            'Beri tahu nomor rekening toko ke pembeli.',
            'Minta pembeli transfer nominal persis seperti di atas.',
            'Cek mutasi rekening atau bukti transfer.',
          ];

    return Scaffold(
      appBar: AppBar(title: Text(isQris ? 'Bayar QRIS' : 'Bayar transfer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
        children: [
          TotalHeader(total: cart.previewTotal),
          const SizedBox(height: Space.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: cs.tertiaryContainer,
                      borderRadius: BorderRadius.circular(Radii.md + 4),
                    ),
                    child: Icon(
                      isQris ? Icons.qr_code_2_rounded : Icons.account_balance_rounded,
                      size: 40,
                      color: cs.onTertiaryContainer,
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isQris ? 'QRIS toko' : 'Rekening toko', style: t.titleMedium),
                        // Nomor rekening belum ada di server (GET /store belum tersedia): tanpa angka contoh.
                        Text(
                          isQris ? 'Stiker QRIS di meja kasir' : 'Tunjukkan rekening toko yang terpasang di meja kasir',
                          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          Text('Langkah', style: t.titleMedium),
          const SizedBox(height: Space.sm),
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.md - 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: cs.primaryContainer,
                    child: Text('${i + 1}', style: t.labelLarge?.copyWith(color: cs.onPrimaryContainer)),
                  ),
                  const SizedBox(width: Space.md - 4),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(s, style: t.bodyLarge),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: Space.sm),
          Material(
            color: _confirmed ? cs.primaryContainer : cs.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.lg),
              side: BorderSide(color: _confirmed ? cs.primary : cs.outline, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: CheckboxListTile(
              value: _confirmed,
              onChanged: (v) => setState(() => _confirmed = v ?? false),
              contentPadding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.xs),
              title: const Text('Dana sudah masuk'),
              subtitle: const Text('Saya sudah mengecek nominalnya sesuai'),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          onPressed: _confirmed ? () => saveTransaction(context, paid: cart.previewTotal) : null,
          child: const Text('Simpan transaksi'),
        ),
      ),
    );
  }
}
