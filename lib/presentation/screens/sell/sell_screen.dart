import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart' show showAddToCartSheet;
import '../../../data/catalog/catalog_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';
import '../../widgets/held_notes.dart';

/// Layar jual gaya Soft UI (docs/design/soft-ui.html):
/// daftar produk bergambar, jumlah langsung di baris, kartu total + Bayar.
/// Tombol + menambah satu satuan utama; ketuk baris untuk memilih satuan dan jumlah.
class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _category = 'Semua';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Product> _results(List<Product> all, String category) {
    final q = _query.trim().toLowerCase();
    return all.where((p) {
      final inCat = category == 'Semua' || p.category == category;
      final hit =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          (p.barcode?.contains(q) ?? false);
      return inCat && hit;
    }).toList();
  }

  CartLine? _mainLine(CartController cart, Product p) =>
      cart.lines.where((l) => l.product.id == p.id && l.unit.name == p.mainUnit.name).firstOrNull;

  void _add(Product p) {
    final u = p.mainUnit;
    showCartProblem(context, CartController.instance.add(p, u, u.step < 1 ? 1 : u.step));
  }

  void _minus(CartController cart, Product p) {
    final l = _mainLine(cart, p);
    if (l == null) return;
    final step = l.unit.step < 1 ? 1.0 : l.unit.step;
    cart.setQty(l, l.qty - step);
  }

  /// Ketuk angka jumlah di baris produk → ketik jumlah (37,5 kg tanpa 73 ketukan).
  Future<void> _typeQty(CartController cart, Product p) async {
    final l = _mainLine(cart, p);
    if (l == null) return;
    final v = await showMirQtyInput(
      context,
      title: '${p.name} (${l.unit.name})',
      unit: l.unit.name,
      value: l.qty,
      allowDecimal: l.unit.decimal,
    );
    if (v != null && mounted) showCartProblem(context, cart.setQty(l, v));
  }

  /// Jumlah di nota untuk satuan utama, mis. "2" atau "1,5".
  String? _qtyLabel(CartController cart, Product p) {
    final l = _mainLine(cart, p);
    if (l != null) return qty(l.qty);
    // Ada di nota dengan satuan lain (mis. karung): tampilkan jumlah barisnya.
    final other = cart.lines.where((l) => l.product.id == p.id).firstOrNull;
    return other == null ? null : '${qty(other.qty)} ${other.unit.name}';
  }

  Future<void> _switchMode(MirAppMode current) async {
    final picked = await showMirModeSheet(
      context,
      current: current,
      note: CartController.instance.isEmpty ? null : 'Nota berjalan tetap tersimpan.',
    );
    if (picked != null) appMode.value = picked;
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final cs = Theme.of(context).colorScheme;

    final catalog = context.watch<CatalogCubit>().state;
    final cats = catalog.categories;
    final category = cats.contains(_category) ? _category : 'Semua';
    // Muat pertama (belum ada data sama sekali): tampilkan kerangka.
    final firstLoad =
        !catalog.hasData && catalog.status != CatalogStatus.ready && catalog.status != CatalogStatus.failure;

    // Pesan (nota ditahan/dilanjutkan, stok kurang) muncul di atas bilah total, tidak menutupi Tahan/Bayar.
    return CartToastLift(
      lift: 92,
      child: BlocListener<CatalogCubit, CatalogState>(
        // Muat ulang gagal tapi data lama masih ada: cukup beri tahu, daftar tetap tampil.
        listenWhen: (a, b) => b.status == CatalogStatus.failure && b.hasData && a.status != b.status,
        listener: (context, state) => ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.error?.message ?? 'Produk gagal dimuat ulang.'))),
        child: ListenableBuilder(
          listenable: cart,
          builder: (context, _) {
            final items = _results(catalog.products, category);
            // Layar lebar: isi di tengah (maks MirLayout.maxContent), produk 2–3 kolom.
            final screenW = MediaQuery.sizeOf(context).width;
            final pad = MirLayout.hPadding(screenW);
            final cols = MirLayout.columns(screenW - pad.horizontal);
            final rows = MirLayout.chunk(items, cols);
            return Scaffold(
              body: SafeArea(
                bottom: false,
                child: Stack(
                  children: [
                    Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s8, pad.right, 0),
                          child: MirGreetingHeader(
                            // Pilih pelanggan ditunda pemilik (harga langganan dan bon belum dipakai).
                            caption: 'Cari atau scan barang',
                            title: 'Jual',
                            trailing: [
                              MirModeSwitch(
                                mode: appMode.value,
                                onTap: allowedModes.value.length > 1 ? () => _switchMode(appMode.value) : null,
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s12, pad.right, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _search,
                                  onChanged: (v) => setState(() => _query = v),
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama atau merek',
                                    prefixIcon: const Icon(Icons.search_rounded),
                                    fillColor: MirPalette.card,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                                    suffixIcon: _query.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Hapus pencarian',
                                            icon: const Icon(Icons.close_rounded),
                                            onPressed: () => setState(() {
                                              _search.clear();
                                              _query = '';
                                            }),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: MirSpace.s8),
                              Tooltip(
                                message: 'Scan barcode',
                                child: MirPressable(
                                  onTap: () => context.push('/scanner'),
                                  color: cs.primary,
                                  shape: RoundedRectangleBorder(borderRadius: MirRadius.mediaAll),
                                  semanticLabel: 'Scan barcode',
                                  child: SizedBox(
                                    width: 52,
                                    height: 52,
                                    child: Icon(Icons.qr_code_scanner_rounded, color: cs.onPrimary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Nota yang ditahan (pelanggan masih memilih barang).
                        HeldNotesStrip(padding: pad),
                        SizedBox(
                          height: 60,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: pad,
                            itemCount: cats.length + (firstLoad ? 1 : 0),
                            separatorBuilder: (_, _) => const SizedBox(width: MirSpace.s8),
                            itemBuilder: (_, i) => i >= cats.length
                                ? const Center(child: MirSkeletonChips())
                                : Center(
                                    child: FilterChip(
                                      label: Text(cats[i]),
                                      selected: category == cats[i],
                                      onSelected: (_) => setState(() => _category = cats[i]),
                                    ),
                                  ),
                          ),
                        ),
                        Expanded(
                          child: !catalog.hasData && catalog.status == CatalogStatus.failure
                              ? MirErrorState(
                                  title: 'Produk belum bisa dimuat',
                                  message: catalog.error?.message ?? 'Coba lagi.',
                                  code: catalog.error?.code,
                                  onRetry: () => context.read<CatalogCubit>().load(),
                                )
                              : firstLoad
                              ? MirSkeletonList(
                                  label: 'Memuat produk',
                                  padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, MirSpace.s24),
                                )
                              : items.isEmpty && catalog.products.isEmpty
                              ? MirEmptyState(
                                  icon: Icons.inventory_2_outlined,
                                  title: 'Belum ada produk',
                                  message: 'Produk aktif di admin akan muncul di sini.',
                                  actionLabel: 'Muat ulang',
                                  onAction: () => context.read<CatalogCubit>().load(),
                                )
                              : items.isEmpty
                              ? MirEmptyState(
                                  icon: Icons.search_off_rounded,
                                  title: 'Produk tidak ketemu',
                                  message: 'Coba kata lain, atau scan barcode di kemasan.',
                                  actionLabel: 'Scan barcode',
                                  onAction: () => context.push('/scanner'),
                                )
                              : RefreshIndicator(
                                  onRefresh: () => context.read<CatalogCubit>().load(),
                                  child: ListView.separated(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.fromLTRB(
                                      pad.left,
                                      0,
                                      pad.right,
                                      cart.isEmpty ? MirSpace.s24 : 120,
                                    ),
                                    itemCount: rows.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s12),
                                    itemBuilder: (_, i) => MirTileRow(
                                      columns: cols,
                                      children: [for (final p in rows[i]) _row(context, cart, p)],
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                    // Kartu total naik dari bawah saat barang pertama masuk.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: MirRiseIn(
                        visible: !cart.isEmpty,
                        // Latar pudar ke warna kanvas agar baris produk tidak
                        // terlihat di sela kartu total dan dock.
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [MirPalette.canvas.withValues(alpha: 0), MirPalette.canvas],
                              stops: const [0, 0.35],
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s16, pad.right, MirSpace.s8),
                            // Di layar lebar bilah total tidak memanjang: maks 640, di tengah.
                            child: MirCentered(
                              maxWidth: 640,
                              child: _TotalBar(
                                count: cart.itemCount,
                                total: cart.previewTotal,
                                label: cart.activeLabel,
                                onOpen: () => context.push('/cart'),
                                onHold: cart.isEmpty ? null : () => holdCurrentNote(context),
                                onPay: cart.isEmpty ? null : () => context.push('/checkout'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _row(BuildContext context, CartController cart, Product p) {
    final empty = p.level == StockLevel.empty;
    final unit = p.mainUnit.name;
    final (caption, status) = !p.stockKnown
        ? ('per $unit · stok belum sinkron', null)
        : switch (p.level) {
            StockLevel.ok => ('per $unit · stok ${p.stockShort}', null),
            StockLevel.low => ('per $unit · sisa ${p.stockShort}', MirStatus.warning),
            StockLevel.empty => ('per $unit · habis', MirStatus.danger),
          };
    return MirProductRow(
      key: ValueKey(p.id),
      name: p.name,
      price: p.mainUnit.price,
      caption: caption,
      captionStatus: status,
      image: p.imageAsset != null
          ? AssetImage(p.imageAsset!)
          : p.imageUrl != null
          // Foto asli ±200 KB; didekode kecil agar daftar panjang hemat memori.
          ? ResizeImage(NetworkImage(p.imageUrl!), width: 200, policy: ResizeImagePolicy.fit)
          : null,
      qtyLabel: _qtyLabel(cart, p),
      soldOut: empty,
      onTap: empty ? null : () => showAddToCartSheet(context, p),
      onAdd: empty ? null : () => _add(p),
      onMinus: () => _minus(cart, p),
      onQtyTap: _mainLine(cart, p) == null ? null : () => _typeQty(cart, p),
    );
  }
}

/// Kartu total nota berjalan + tombol Bayar emas.
class _TotalBar extends StatelessWidget {
  const _TotalBar({
    required this.count,
    required this.total,
    required this.onOpen,
    required this.onHold,
    required this.onPay,
    this.label,
  });
  final int count;
  final int total;
  final String? label;
  final VoidCallback onOpen;
  final VoidCallback? onHold;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mir = context.mir;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: MirRadius.cardAll,
        boxShadow: const [
          BoxShadow(color: Color(0x33132519), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 10)),
        ],
      ),
      child: MirSoftCard(
        padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s12, MirSpace.s12, MirSpace.s12),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Lihat nota, $count barang, ${rupiah(total)}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: onOpen,
                  borderRadius: MirRadius.mediaAll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label == null ? '$count barang · lihat nota' : '$label · $count barang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MirSwap(
                          id: total,
                          child: Text(rupiah(total), style: MirType.numberM.copyWith(color: cs.onSurface)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: MirSpace.s8),
            // Tahan nota: pelanggan masih memilih, layani pelanggan berikutnya dulu.
            Tooltip(
              message: 'Tahan nota',
              child: MirPressable(
                onTap: onHold,
                color: MirPalette.canvas,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: MirPalette.line),
                ),
                semanticLabel: 'Tahan nota',
                child: SizedBox(width: 52, height: 52, child: Icon(Icons.pause_rounded, color: cs.onSurface)),
              ),
            ),
            const SizedBox(width: MirSpace.s8),
            MirPressable(
              onTap: onPay,
              color: onPay == null ? MirPalette.line : mir.action,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              semanticLabel: 'Bayar',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52, minWidth: 96),
                child: Center(
                  child: Text('Bayar', style: MirType.button.copyWith(color: mir.onAction)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
