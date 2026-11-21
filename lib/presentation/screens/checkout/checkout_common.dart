import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento.dart';
import '../../../core/utils/format.dart';
import '../../../data/mock/cart_controller.dart';

/// Simpan transaksi dengan dialog "menyimpan" yang tidak bisa ditutup,
/// supaya tombol tidak ditekan dua kali.
Future<void> saveTransaction(BuildContext context, {required int paid}) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox(width: 32, height: 32, child: CircularProgressIndicator(strokeWidth: 3.5)),
            SizedBox(width: Space.lg),
            Expanded(child: Text('Menyimpan transaksi…')),
          ],
        ),
      ),
    ),
  );
  await CartController.instance.submit(paid: paid);
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();
  context.go('/receipt');
}

/// Kartu total tagihan di bagian atas layar bayar.
class TotalHeader extends StatelessWidget {
  const TotalHeader({super.key, required this.total, this.caption = 'Total tagihan'});
  final int total;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.lg - 4),
      decoration: BoxDecoration(
        gradient: Bento.green.gradient,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: kSoftShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption, style: t.titleSmall?.copyWith(color: Colors.white)),
                const SizedBox(height: Space.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rupiah(total),
                    style: t.displaySmall?.copyWith(color: Colors.white, fontFeatures: kTabularFigures),
                  ),
                ),
              ],
            ),
          ),
          const BentoIcon(Icons.receipt_rounded, color: Bento.green, size: 52),
        ],
      ),
    );
  }
}
