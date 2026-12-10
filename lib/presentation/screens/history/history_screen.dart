import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/sales/sales.dart';

/// Riwayat nota hari ini dari server (POS-08). Kasir hanya melihat notanya sendiri.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SalesCubit>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sales = context.watch<SalesCubit>().state;
    final q = _q.trim().toLowerCase();
    final list = sales.rows
        .where((s) => q.isEmpty || s.invoiceNo.toLowerCase().contains(q) || s.methodLabel.toLowerCase().contains(q))
        .toList();
    final pad = MirLayout.hPadding(MediaQuery.sizeOf(context).width);
    final firstLoad = sales.rows.isEmpty && sales.status != SalesStatus.ready && sales.status != SalesStatus.failure;

    final Widget body;
    if (firstLoad) {
      body = MirSkeletonList(
        padding: pad.copyWith(top: MirSpace.s4),
        label: 'Memuat riwayat',
      );
    } else if (sales.status == SalesStatus.failure && sales.rows.isEmpty) {
      body = MirErrorState(
        title: 'Riwayat gagal dimuat',
        message: sales.error?.message ?? 'Coba lagi.',
        code: sales.error?.code,
        onRetry: () => context.read<SalesCubit>().load(),
      );
    } else if (list.isEmpty) {
      body = ListView(
        children: [
          SizedBox(
            height: 420,
            child: MirEmptyState(
              icon: Icons.receipt_long_outlined,
              title: q.isEmpty ? 'Belum ada nota hari ini' : 'Nota tidak ditemukan',
              message: q.isEmpty
                  ? 'Nota yang tersimpan hari ini akan muncul di sini.'
                  : 'Tidak ada nota yang cocok dengan pencarian ini.',
            ),
          ),
        ],
      );
    } else {
      body = ListView.separated(
        padding: pad.copyWith(top: MirSpace.s4, bottom: MirSpace.s24 + 96),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s8),
        itemBuilder: (_, i) => _SaleTile(row: list[i]),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s8, pad.right, 0),
              child: MirGreetingHeader(
                caption: sales.rows.isEmpty
                    ? 'Hari ini'
                    : 'Hari ini · ${sales.valid.length} nota · ${rupiah(sales.total)}',
                title: 'Riwayat',
                trailing: [
                  MirCircleButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Muat ulang',
                    onPressed: sales.status == SalesStatus.loading ? null : () => context.read<SalesCubit>().load(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s12, pad.right, MirSpace.s8),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nomor nota',
                  prefixIcon: Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(onRefresh: () => context.read<SalesCubit>().load(), child: body),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleTile extends StatelessWidget {
  const _SaleTile({required this.row});
  final SaleRow row;

  IconData get _icon => switch (row.method) {
    'tunai' => Icons.payments_outlined,
    'qris' => Icons.qr_code_2_rounded,
    'transfer' => Icons.account_balance_outlined,
    _ => Icons.receipt_long_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = row;
    final muted = r.cancelled;
    return MirSoftCard(
      onTap: () => context.push('/nota/${r.id}'),
      padding: const EdgeInsets.all(MirSpace.s12),
      child: Row(
        children: [
          MirIconBox(_icon, size: 48),
          const SizedBox(width: MirSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.invoiceNo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MirType.bodyStrong.copyWith(color: cs.onSurface),
                ),
                Text(
                  '${jam(r.occurredAt)} · ${r.methodLabel} · ${r.itemsCount} barang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
                if (r.cancelled || r.needsReview) ...[
                  const SizedBox(height: 4),
                  MirStatusBadge(
                    r.cancelled ? 'Batal' : 'Perlu ditinjau',
                    status: r.cancelled ? MirStatus.danger : MirStatus.warning,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: MirSpace.s8),
          Text(
            rupiah(r.total),
            style: MirType.price.copyWith(
              color: muted ? cs.onSurfaceVariant : cs.onSurface,
              decoration: muted ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
