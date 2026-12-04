import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/ean13.dart';
import '../../../core/utils/format.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import 'barcode_flow.dart';
import 'photo_flow.dart';
import 'stock_sheets.dart';
import 'store_barcode.dart';
import 'warehouse_widgets.dart';

/// Detail satu barang: foto, barcode per kemasan, stok (rancangan layar 3).
class BarangDetailScreen extends StatefulWidget {
  const BarangDetailScreen({super.key, required this.productId});
  final int productId;

  @override
  State<BarangDetailScreen> createState() => _BarangDetailScreenState();
}

class _BarangDetailScreenState extends State<BarangDetailScreen> {
  @override
  void initState() {
    super.initState();
    context.read<WarehouseCubit>().ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<WarehouseCubit>().state;
    final p = s.byId(widget.productId);

    Widget content;
    if (p == null) {
      content = s.status == WhStatus.loading || s.status == WhStatus.initial
          ? const MirSkeletonList(count: 3, label: 'Memuat barang')
          : MirEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Barang tidak ditemukan',
              message: s.error?.message ?? 'Barang ini mungkin sudah dihapus di admin.',
              actionLabel: 'Muat ulang',
              onAction: () => context.read<WarehouseCubit>().load(),
            );
    } else {
      final pad = MirLayout.hPadding(MediaQuery.sizeOf(context).width, max: 960);
      content = ListView(
        padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, MirSpace.s24 + MediaQuery.paddingOf(context).bottom),
        children: [
          _DataCard(product: p),
          const SizedBox(height: MirSpace.gap),
          BarangSections(product: p),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: MirLayout.hPadding(
                MediaQuery.sizeOf(context).width,
                max: 960,
              ).copyWith(top: MirSpace.s8, bottom: MirSpace.s12),
              child: Row(
                children: [
                  MirCircleButton(icon: Icons.arrow_back_rounded, tooltip: 'Kembali', onPressed: () => context.pop()),
                  const SizedBox(width: MirSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (p != null && (p.category != null || p.brand != null))
                          Text(
                            [p.category, p.brand].whereType<String>().where((x) => x.isNotEmpty).join(' · '),
                            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                          ),
                        Text(
                          p?.title ?? 'Detail barang',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MirType.title.copyWith(color: cs.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }
}

/// Pasang barcode ke satu kemasan lewat pemindai (ganti barcode minta konfirmasi dulu).
Future<void> scanBarcodeFor(BuildContext context, WhProduct p, WhUnit u) async {
  if (u.hasBarcode && !await confirmReplaceBarcode(context, u)) return;
  if (!context.mounted) return;
  final code = await context.push<String>(
    '/gudang/scan',
    extra: ScanTarget(product: p, unit: u),
  );
  if (code != null && context.mounted) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Barcode terpasang ke ${u.name}')));
  }
}

/// Isi detail barang: foto, barcode per kemasan, stok. Dipakai layar detail dan
/// mode Lengkapi beruntun ([missingFirst]: bagian yang belum lengkap di atas).
class BarangSections extends StatelessWidget {
  const BarangSections({super.key, required this.product, this.missingFirst = false});
  final WhProduct product;
  final bool missingFirst;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final photo = (p.hasPhoto, _PhotoCard(product: p));
    final barcode = (p.hasBarcode, _BarcodeCard(product: p, onScan: (u) => scanBarcodeFor(context, p, u)));
    final stock = (!p.stockEmpty, _StockCard(product: p));
    var cards = [photo, barcode, stock];
    if (missingFirst) {
      // Urutan stabil: yang kurang dulu, lalu yang sudah lengkap.
      cards = [...cards.where((c) => !c.$1), ...cards.where((c) => c.$1)];
    }
    final w = [for (final c in cards) c.$2];
    // Tablet: kartu pertama di kiri, sisanya di kanan.
    return MirTwoPane(start: [w.first], end: w.sublist(1));
  }
}

/// Ringkasan data barang (status, harga dasar, stok minimum) + pintu ke layar Ubah barang.
class _DataCard extends StatelessWidget {
  const _DataCard({required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    final base = p.baseUnitName.toLowerCase();
    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s12, MirSpace.s16, MirSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: MirSpace.s8,
            runSpacing: MirSpace.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WhPill(label: p.isActive ? 'Aktif' : 'Nonaktif', status: p.isActive ? MirStatus.ok : MirStatus.warning),
              Text('${rupiah(p.price)} / $base', style: MirType.price.copyWith(color: cs.onSurface)),
              if (p.minStock > 0)
                Text(
                  'Stok min. ${qtyUnit(p.minStock, p.baseUnitName)}',
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
            ],
          ),
          if (!p.isActive) ...[
            const SizedBox(height: 4),
            Text(
              'Belum tampil di kasir dan toko online. Periksa nama dan harganya.',
              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: MirSpace.s12),
          OutlinedButton.icon(
            onPressed: () => context.push('/barang/${p.id}/ubah'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Ubah data & harga'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    if (p.hasPhoto && p.imageUrl != null) {
      return ClipRRect(
        borderRadius: MirRadius.cardAll,
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MirProductImage(image: whImage(p, width: 900), radius: 0, showLabel: false),
              Positioned(
                right: 10,
                bottom: 10,
                child: FilledButton.tonalIcon(
                  onPressed: () => choosePhotoSource(context, p),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(p.imageCount > 1 ? 'Tambah foto (${p.imageCount})' : 'Tambah foto'),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: MirSpace.s24, horizontal: MirSpace.s16),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F6F1),
        borderRadius: MirRadius.cardAll,
        border: Border.all(color: MirPalette.green100, width: 2),
      ),
      child: Column(
        children: [
          Icon(Icons.photo_camera_outlined, size: 36, color: cs.onSurfaceVariant),
          const SizedBox(height: MirSpace.s8),
          Text('Belum ada foto', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
          Text(
            'Foto tampil di kasir dan di toko online.',
            textAlign: TextAlign.center,
            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: MirSpace.s12),
          Wrap(
            spacing: MirSpace.s8,
            runSpacing: MirSpace.s8,
            alignment: WrapAlignment.center,
            children: [
              if (kHasCamera)
                SizedBox(
                  width: 170,
                  child: MirPrimaryButton(
                    label: 'Ambil foto',
                    icon: Icons.photo_camera_outlined,
                    onPressed: () => startPhotoFlow(context, p, ImageSource.camera),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => startPhotoFlow(context, p, ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeri'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(120, 52)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarcodeCard extends StatelessWidget {
  const _BarcodeCard({required this.product, required this.onScan});
  final WhProduct product;
  final ValueChanged<WhUnit> onScan;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    return MirSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_2_rounded, color: cs.onSurface),
              const SizedBox(width: MirSpace.s8),
              Text('Barcode', style: MirType.section.copyWith(color: cs.onSurface)),
            ],
          ),
          if (p.units.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: MirSpace.s8),
              child: Text(
                'Barang ini belum punya satuan. Atur satuannya di panel admin.',
                style: MirType.body.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          for (final (i, u) in p.units.indexed) ...[
            if (i > 0) const Divider(height: 1, color: MirPalette.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              // Info di kiri; tombol di kanan, turun ke baris baru bila tidak muat (HP kecil, teks besar).
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: MirSpace.s8,
                runSpacing: MirSpace.s8,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 140),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u.name, style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
                        Text(
                          u.hasBarcode
                              ? u.barcode!
                              : (u.isBase ? 'satuan dasar' : 'isi ${qtyUnit(u.conversionQty, p.baseUnitName)}'),
                          style: u.hasBarcode
                              ? MirType.caption.copyWith(color: cs.onSurfaceVariant)
                              : MirType.caption.copyWith(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        WhPill(
                          label: !u.hasBarcode
                              ? 'Belum ada'
                              : isStoreBarcode(u.barcode)
                              ? 'Kode toko'
                              : 'Ada',
                          status: u.hasBarcode ? MirStatus.ok : MirStatus.danger,
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: MirSpace.s4,
                    runSpacing: MirSpace.s4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: u.hasBarcode
                        ? [
                            OutlinedButton(
                              onPressed: () => onScan(u),
                              style: OutlinedButton.styleFrom(minimumSize: const Size(96, 48)),
                              child: Text('Ganti', semanticsLabel: 'Ganti barcode ${u.name}'),
                            ),
                            TextButton.icon(
                              onPressed: () => showLabelPreview(context, p, u),
                              icon: const Icon(Icons.label_outline_rounded),
                              style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                              label: Text('Label', semanticsLabel: 'Lihat label barcode ${u.name}'),
                            ),
                          ]
                        : [
                            FilledButton.icon(
                              onPressed: () => onScan(u),
                              icon: const Icon(Icons.qr_code_scanner_rounded),
                              // Hijau, bukan emas: emas hanya untuk aksi utama layar.
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(96, 48),
                                backgroundColor: cs.primary,
                                foregroundColor: cs.onPrimary,
                              ),
                              label: Text('Scan', semanticsLabel: 'Scan barcode ${u.name}'),
                            ),
                            // Kemasan tanpa barcode pabrik (pakan curah, karung lokal).
                            TextButton(
                              onPressed: () => createStoreBarcode(context, p, u),
                              style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                              child: Text('Buat kode toko', semanticsLabel: 'Buat barcode toko untuk ${u.name}'),
                            ),
                          ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    final pack = packBreakdown(p);
    return MirSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: cs.onSurface),
              const SizedBox(width: MirSpace.s8),
              Text('Stok', style: MirType.section.copyWith(color: cs.onSurface)),
            ],
          ),
          const SizedBox(height: MirSpace.s8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: qty(p.currentStock), style: MirType.display),
                TextSpan(
                  text: ' ${p.baseUnitName.toLowerCase()}',
                  style: MirType.bodyStrong.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
            style: TextStyle(color: p.currentStock < 0 ? MirPalette.dangerText : cs.onSurface),
          ),
          Text(
            p.stockEmpty
                ? (p.currentStock < 0 ? 'Stok minus. Hitung ulang di rak.' : 'Belum diisi')
                : (pack ?? 'Stok tersedia'),
            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: MirSpace.s16),
          // Aksi utama (emas) penuh lebar; koreksi di bawahnya sebagai aksi kedua.
          MirPrimaryButton(
            label: 'Isi hasil hitung',
            icon: Icons.calculate_outlined,
            onPressed: p.baseUnit == null ? null : () => showStockCountSheet(context, p),
          ),
          const SizedBox(height: MirSpace.s8),
          OutlinedButton.icon(
            onPressed: p.baseUnit == null ? null : () => showStockAdjustSheet(context, p),
            icon: const Icon(Icons.exposure_rounded),
            label: const Text('Koreksi: rusak, hilang, susut'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }
}
