import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/mock_data.dart';

/// Riwayat transaksi hari ini + cetak ulang (POS-08).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _q = '';

  IconData _methodIcon(String m) => switch (m) {
    'Tunai' => Icons.payments_outlined,
    'QRIS' => Icons.qr_code_2_rounded,
    'Transfer' => Icons.account_balance_outlined,
    _ => Icons.request_quote_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final q = _q.toLowerCase();
    // TODO(POS-08): GET /pos/transactions.
    final list = sales
        .where((s) => q.isEmpty || s.number.toLowerCase().contains(q) || s.customer.toLowerCase().contains(q))
        .toList();
    final total = list.fold(0, (s, e) => s + e.total);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md - 4),
            child: SearchBar(
              hintText: 'Cari nomor nota atau pelanggan',
              leading: const Icon(Icons.search_rounded),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.md + 4),
            child: Row(
              children: [
                Expanded(child: Text('Hari ini · ${list.length} nota', style: t.titleSmall)),
                const SizedBox(width: Space.sm),
                Text(rupiah(total), style: t.titleSmall?.copyWith(fontFeatures: kTabularFigures)),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Nota tidak ketemu',
                    message: 'Periksa lagi nomor nota, misalnya TRX-0021.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(Space.md, Space.xs, Space.md, Space.lg),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
                    itemBuilder: (_, i) {
                      final s = list[i];
                      return Card(
                        key: ValueKey(s.number),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openDetail(context, s),
                          child: Padding(
                            padding: const EdgeInsets.all(Space.md - 2),
                            child: Row(
                              children: [
                                IconTile(_methodIcon(s.method), tone: s.unpaid > 0 ? Tone.warning : null, size: 48),
                                const SizedBox(width: Space.md - 4),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.customer,
                                        style: t.titleMedium,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${s.number} · ${jam(s.time)} · ${s.method}',
                                        style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(rupiah(s.total), style: t.titleSmall?.copyWith(fontFeatures: kTabularFigures)),
                                    if (s.unpaid > 0) ...[
                                      const SizedBox(height: 4),
                                      const ToneChip('Bon', tone: Tone.warning),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context, SaleRecord s) {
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
            Text(s.number, style: t.titleLarge),
            Text(
              '${s.customer} · ${jam(s.time)} · ${s.method}',
              style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: Space.md),
            const Divider(),
            for (final (name, q, sub) in s.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: t.titleSmall),
                          Text(q, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Text(rupiah(sub), style: t.bodyLarge?.copyWith(fontFeatures: kTabularFigures)),
                  ],
                ),
              ),
            const Divider(),
            const SizedBox(height: Space.md - 4),
            Row(
              children: [
                Text('Total', style: t.titleMedium),
                const Spacer(),
                Text(rupiah(s.total), style: t.titleLarge?.copyWith(fontFeatures: kTabularFigures)),
              ],
            ),
            if (s.unpaid > 0)
              Padding(
                padding: const EdgeInsets.only(top: Space.sm),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ToneChip('Belum dibayar ${rupiah(s.unpaid)}', tone: Tone.warning, icon: Icons.warning_rounded),
                ),
              ),
            const SizedBox(height: Space.lg),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                // TODO(POS-08): cetak ulang tanpa membuat transaksi baru.
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Mencetak ulang ${s.number}… (printer belum terhubung)')));
              },
              icon: const Icon(Icons.print_rounded),
              label: const Text('Cetak ulang struk'),
            ),
          ],
        ),
      ),
    );
  }
}
