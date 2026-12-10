import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/printing/printer.dart';
import '../../../core/utils/format.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/sales/sales.dart';
import '../checkout/receipt_view.dart';

/// Detail satu nota dari Riwayat (`GET /pos/transactions/{id}`) dan cetak ulang struknya.
/// Cetak ulang hanya mengirim struk ke printer; tidak ada transaksi baru (PRD POS-08).
class SaleDetailScreen extends StatefulWidget {
  const SaleDetailScreen({super.key, required this.saleId});
  final int saleId;

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  Receipt? _r;
  ApiException? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await context.read<SalesCubit>().service.fetchReceipt(widget.saleId);
      if (mounted) setState(() => _r = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (_) {
      if (mounted) setState(() => _error = const ApiException('GAGAL_MEMUAT', 'Nota gagal dimuat. Coba lagi.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = _r;
    final busy = context.watch<PrinterCubit>().state.busy;

    final Widget body;
    if (r == null && _loading) {
      body = const MirSkeletonList(label: 'Memuat nota');
    } else if (r == null) {
      body = MirErrorState(
        title: 'Nota belum bisa dimuat',
        message: _error?.message ?? 'Coba lagi.',
        code: _error?.code,
        onRetry: _load,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s8, MirSpace.screen, MirSpace.s24),
        children: [
          MirCentered(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${r.number} · ${jam(r.time)}',
                  style: MirType.body.copyWith(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                if (r.cancelled) ...[
                  const SizedBox(height: MirSpace.s8),
                  const Center(child: MirStatusBadge('Nota dibatalkan', status: MirStatus.danger)),
                ],
                const SizedBox(height: MirSpace.s12),
                ReceiptCard(r: r),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detail nota')),
      body: SafeArea(child: body),
      bottomNavigationBar: r == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s8, MirSpace.screen, MirSpace.s12),
              child: MirCentered(
                maxWidth: 640,
                child: MirPrimaryButton(
                  label: busy ? 'Mencetak…' : 'Cetak ulang struk',
                  icon: Icons.print_rounded,
                  onPressed: busy ? null : () => printReceipt(context, r, copy: true),
                ),
              ),
            ),
    );
  }
}
