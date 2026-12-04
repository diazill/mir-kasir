import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import '../warehouse/warehouse_widgets.dart';

/// Cek stok untuk Mode Kasir (POS-10): hanya melihat, data asli dari server.
/// Mengubah stok, barcode, dan foto ada di Mode Gudang → Kelola barang.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key, this.initialFilter});
  final String? initialFilter;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

enum _Filter {
  semua('Semua'),
  menipis('Menipis'),
  habis('Habis');

  const _Filter(this.label);
  final String label;
}

/// " · per 14.05" : jam stok terakhir diambil dari server.
String _at(DateTime? t) =>
    t == null ? '' : ' · per ${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

bool _low(WhProduct p) => !p.stockEmpty && p.minStock > 0 && p.currentStock <= p.minStock;

class _StockScreenState extends State<StockScreen> {
  late _Filter _filter = _Filter.values.where((f) => f.name == widget.initialFilter).firstOrNull ?? _Filter.semua;
  String _q = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WarehouseCubit>().ensureLoaded();
    });
  }

  @override
  void didUpdateWidget(covariant StockScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialFilter != old.initialFilter && widget.initialFilter != null) {
      _filter = _Filter.values.where((f) => f.name == widget.initialFilter).firstOrNull ?? _filter;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wh = context.watch<WarehouseCubit>().state;
    final q = _q.trim().toLowerCase();
    final list = wh.products.where((p) {
      final f = switch (_filter) {
        _Filter.semua => true,
        _Filter.menipis => _low(p),
        _Filter.habis => p.stockEmpty,
      };
      return f &&
          (q.isEmpty ||
              p.title.toLowerCase().contains(q) ||
              (p.brand ?? '').toLowerCase().contains(q) ||
              p.units.any((u) => u.barcode == _q.trim()));
    }).toList();
    final pad = MirLayout.hPadding(MediaQuery.sizeOf(context).width);
    final firstLoad = wh.products.isEmpty && wh.status != WhStatus.ready && wh.status != WhStatus.failure;

    final Widget body;
    if (firstLoad) {
      body = MirSkeletonList(
        padding: pad.copyWith(top: MirSpace.s4),
        label: 'Memuat stok',
      );
    } else if (wh.status == WhStatus.failure && wh.products.isEmpty) {
      body = MirErrorState(
        title: 'Stok gagal dimuat',
        message: wh.error?.message ?? 'Coba lagi.',
        code: wh.error?.code,
        onRetry: () => context.read<WarehouseCubit>().load(),
      );
    } else if (list.isEmpty) {
      body = ListView(
        children: const [
          SizedBox(
            height: 380,
            child: MirEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Tidak ada barang',
              message: 'Tidak ada barang yang cocok dengan pencarian atau filter ini.',
            ),
          ),
        ],
      );
    } else {
      body = ListView.separated(
        padding: pad.copyWith(top: MirSpace.s4, bottom: MirSpace.s24 + 96),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s8),
        itemBuilder: (_, i) => _StockTile(key: ValueKey(list[i].id), product: list[i]),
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
                caption: wh.products.isEmpty ? 'Cek stok barang' : '${wh.products.length} barang${_at(wh.loadedAt)}',
                title: 'Stok',
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s12, pad.right, 0),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nama, merek, atau barcode',
                  prefixIcon: Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
                ),
              ),
            ),
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: pad.left),
                children: [
                  for (final f in _Filter.values) ...[
                    Center(
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                    const SizedBox(width: MirSpace.s8),
                  ],
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(onRefresh: () => context.read<WarehouseCubit>().load(), child: body),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockTile extends StatelessWidget {
  const _StockTile({super.key, required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    final pack = packBreakdown(p);
    final (label, status) = p.stockEmpty
        ? ('Habis', MirStatus.danger)
        : _low(p)
        ? ('Menipis', MirStatus.warning)
        : ('Tersedia', MirStatus.ok);
    return MirSoftCard(
      padding: const EdgeInsets.all(MirSpace.s12),
      child: Row(
        children: [
          SizedBox(width: 56, height: 56, child: MirProductImage(image: whImage(p), radius: 14, showLabel: false)),
          const SizedBox(width: MirSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MirType.bodyStrong.copyWith(color: cs.onSurface, height: 1.25),
                ),
                Text(
                  '${rupiah(p.price)} / ${p.baseUnitName.toLowerCase()}',
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                MirStatusBadge(label, status: status),
              ],
            ),
          ),
          const SizedBox(width: MirSpace.s8),
          // Angka stok maks ±⅓ lebar; mengecil bila teks sistem diperbesar.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    qtyUnit(p.currentStock, p.baseUnitName),
                    style: MirType.price.copyWith(color: p.currentStock < 0 ? MirPalette.dangerText : cs.onSurface),
                  ),
                  if (pack != null) Text(pack, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
