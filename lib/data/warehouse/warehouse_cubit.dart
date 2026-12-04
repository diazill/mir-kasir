import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';
import 'warehouse_models.dart';
import 'warehouse_service.dart';

enum WhStatus { initial, loading, ready, failure }

/// Saringan daftar Kelola barang.
enum WhFilter {
  incomplete('Belum lengkap'),
  all('Semua'),
  noBarcode('Tanpa barcode'),
  noPhoto('Tanpa foto'),
  noStock('Stok kosong'),

  /// Barang baru yang masuk nonaktif: harga perkiraan, perlu dicek gudang lalu diaktifkan owner.
  inactive('Nonaktif');

  const WhFilter(this.label);
  final String label;

  bool test(WhProduct p) => switch (this) {
    WhFilter.incomplete => !p.complete,
    WhFilter.all => true,
    WhFilter.noBarcode => !p.hasBarcode,
    WhFilter.noPhoto => !p.hasPhoto,
    WhFilter.noStock => p.stockEmpty,
    WhFilter.inactive => !p.isActive,
  };
}

class WarehouseState extends Equatable {
  const WarehouseState({
    this.status = WhStatus.initial,
    this.products = const [],
    this.error,
    this.version = 0,
    this.loadedAt,
  });

  final WhStatus status;
  final List<WhProduct> products;
  final ApiException? error;

  /// Naik setiap ada perubahan lokal (supaya layar ikut membangun ulang).
  final int version;

  /// Waktu daftar terakhir berhasil diambil dari server (null = belum pernah).
  final DateTime? loadedAt;

  bool get hasData => products.isNotEmpty;
  int get completeCount => products.where((p) => p.complete).length;
  int count(WhFilter f) => products.where(f.test).length;
  WhProduct? byId(int id) => products.where((p) => p.id == id).firstOrNull;

  WarehouseState copyWith({
    WhStatus? status,
    List<WhProduct>? products,
    ApiException? error,
    bool clearError = false,
    DateTime? loadedAt,
  }) => WarehouseState(
    status: status ?? this.status,
    products: products ?? this.products,
    error: clearError ? null : (error ?? this.error),
    version: version + 1,
    loadedAt: loadedAt ?? this.loadedAt,
  );

  @override
  List<Object?> get props => [status, version, error?.code];
}

/// Daftar barang untuk Mode Gudang. Diisi dari server, diperbarui lokal
/// setelah pasang barcode / isi stok / unggah foto (tanpa memuat ulang semua).
class WarehouseCubit extends Cubit<WarehouseState> {
  WarehouseCubit(this.service) : super(const WarehouseState());
  final WarehouseService service;

  Future<void> load() async {
    if (state.status == WhStatus.loading) return;
    emit(state.copyWith(status: WhStatus.loading, clearError: true));
    try {
      final list = await service.fetchProducts();
      emit(state.copyWith(status: WhStatus.ready, products: list, clearError: true, loadedAt: DateTime.now()));
    } on ApiException catch (e) {
      emit(state.copyWith(status: WhStatus.failure, error: e));
    } catch (_) {
      emit(
        state.copyWith(
          status: WhStatus.failure,
          error: const ApiException('GAGAL_MEMUAT', 'Daftar barang gagal dimuat. Coba lagi.'),
        ),
      );
    }
  }

  /// Muat sekali bila belum ada data (dipanggil saat layar dibuka).
  void ensureLoaded() {
    if (state.status == WhStatus.initial) load();
  }

  /// Stok berubah terus (penjualan di HP lain, pesanan toko online, koreksi di admin).
  /// Muat ulang bila data sudah lebih tua dari [maxAge]; data lama tetap tampil selama memuat.
  void refreshIfStale({Duration maxAge = const Duration(minutes: 1)}) {
    final at = state.loadedAt;
    if (state.status == WhStatus.loading) return;
    if (at == null || DateTime.now().difference(at) >= maxAge) load();
  }

  void _replace(WhProduct p) {
    final list = [for (final x in state.products) x.id == p.id ? p : x];
    emit(state.copyWith(products: list));
  }

  /// Setelah barcode berubah di satuan [unitId]. Barcode yang sama dilepas dari satuan lain
  /// di data lokal (server menjamin unik).
  void applyBarcode(int productId, int unitId, String? barcode) {
    final list = [
      for (final p in state.products)
        p.copyWith(
          units: [
            for (final u in p.units)
              if (u.id == unitId)
                u.withBarcode(barcode)
              else if (barcode != null && u.barcode == barcode)
                u.withBarcode(null)
              else
                u,
          ],
        ),
    ];
    emit(state.copyWith(products: list));
  }

  void applyStock(StockResult r) {
    final p = state.byId(r.productId);
    if (p != null) _replace(p.copyWith(currentStock: r.currentStock));
  }

  void applyPhoto(int productId, UploadedImage img) {
    final p = state.byId(productId);
    if (p == null) return;
    _replace(
      p.copyWith(
        imageUrl: img.productImageUrl ?? (img.isPrimary ? img.url : p.imageUrl),
        imageCount: img.imageCount ?? p.imageCount + 1,
      ),
    );
  }

  /// Setelah edit barang tersimpan: data lokal ikut jawaban server (nama, harga dasar,
  /// stok minimum, status aktif, kategori, merek, stok, barcode per satuan).
  void applyEdit(ProductEdit e) {
    final p = state.byId(e.id);
    if (p == null) return;
    final barcodes = {for (final u in e.units) u.productUnitId: u.barcode};
    _replace(
      p.copyWith(
        title: e.title,
        price: e.price,
        minStock: e.minStock ?? 0,
        isActive: e.isActive,
        currentStock: e.currentStock,
        category: e.category?.name,
        clearCategory: e.category == null,
        brand: e.brand?.name,
        clearBrand: e.brand == null,
        units: [for (final u in p.units) barcodes.containsKey(u.id) ? u.withBarcode(barcodes[u.id]) : u],
      ),
    );
  }

  /// Satuan yang memakai [barcode] di data lokal (untuk scan tanpa internet lambat).
  (WhProduct, WhUnit)? findByBarcode(String barcode) {
    for (final p in state.products) {
      for (final u in p.units) {
        if (u.barcode == barcode) return (p, u);
      }
    }
    return null;
  }
}
