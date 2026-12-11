import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento.dart';
import '../../../core/utils/format.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/catalog/catalog_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/sales/sales.dart';
import '../../../data/warehouse/warehouse_cubit.dart';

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
  try {
    await CartController.instance.submit(paid: paid);
  } on ApiException catch (e) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    // Stok kurang menurut server: tandai barangnya di nota dan ambil stok terbaru.
    final stock = CartController.instance.applyServerStock(e);
    if (e.code == 'STOK_TIDAK_CUKUP') context.read<CatalogCubit>().load();
    // Gagal = nota tetap di layar, tidak ada struk palsu.
    final fix = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          e.isNetwork
              ? Icons.cloud_off_rounded
              : stock
              ? Icons.inventory_2_outlined
              : Icons.error_outline_rounded,
          size: 32,
        ),
        title: Text(stock ? 'Stok tidak cukup' : 'Nota belum tersimpan'),
        content: Text(
          e.isNetwork
              ? '${e.message}\n\nTekan Simpan lagi tanpa mengubah nota. Nota tidak akan tercatat dua kali.'
              : stock
              ? '${e.message}\n\nBarang yang stoknya kurang ditandai merah di nota.'
              : e.message,
        ),
        actions: [
          if (stock) TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          FilledButton(onPressed: () => Navigator.pop(ctx, stock), child: Text(stock ? 'Ubah jumlah' : 'Mengerti')),
        ],
      ),
    );
    if (fix == true && context.mounted) context.go('/cart');
    return;
  }
  if (!context.mounted) return;
  // Nota masuk server: penjualan hari ini dan stok berubah (mode latihan: tidak ada yang berubah).
  if (!(CartController.instance.lastReceipt?.training ?? false)) {
    context.read<SalesCubit>().load();
    context.read<CatalogCubit>().load();
    final wh = context.read<WarehouseCubit>();
    if (wh.state.loadedAt != null) wh.refreshIfStale(maxAge: Duration.zero);
  }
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
