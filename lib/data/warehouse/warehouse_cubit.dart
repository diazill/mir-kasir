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
  noStock('Stok kosong');

  const WhFilter(this.label);
  final String label;

  bool test(WhProduct p) => switch (this) {
    WhFilter.incomplete => !p.complete,
    WhFilter.all => true,
    WhFilter.noBarcode => !p.hasBarcode,
    WhFilter.noPhoto => !p.hasPhoto,
    WhFilter.noStock => p.stockEmpty,
  };
}

class WarehouseState extends Equatable {
  const WarehouseState({this.status = WhStatus.initial, this.products = const [], this.error, this.version = 0});

  final WhStatus status;
  final List<WhProduct> products;
  final ApiException? error;

  /// Naik setiap ada perubahan lokal (supaya layar ikut membangun ulang).
  final int version;

  bool get hasData => products.isNotEmpty;
  int get completeCount => products.where((p) => p.complete).length;
  int count(WhFilter f) => products.where(f.test).length;
  WhProduct? byId(int id) => products.where((p) => p.id == id).firstOrNull;

  WarehouseState copyWith({
    WhStatus? status,
    List<WhProduct>? products,
    ApiException? error,
    bool clearError = false,
  }) => WarehouseState(
    status: status ?? this.status,
    products: products ?? this.products,
    error: clearError ? null : (error ?? this.error),
    version: version + 1,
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
      emit(state.copyWith(status: WhStatus.ready, products: list, clearError: true));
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
