import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';
import '../mock/mock_data.dart';
import 'catalog_source.dart';

enum CatalogStatus { initial, loading, ready, failure }

class CatalogState extends Equatable {
  const CatalogState({this.status = CatalogStatus.initial, this.products = const [], this.error, this.fetchedAt});

  final CatalogStatus status;
  final List<Product> products;
  final ApiException? error;
  final DateTime? fetchedAt;

  /// Produk lama tetap tampil saat muat ulang atau saat muat ulang gagal.
  bool get hasData => products.isNotEmpty;

  /// "Semua" lalu kategori dari data, yang paling banyak produknya dulu.
  List<String> get categories {
    final count = <String, int>{};
    for (final p in products) {
      count[p.category] = (count[p.category] ?? 0) + 1;
    }
    final names = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
    return ['Semua', ...names];
  }

  CatalogState copyWith({
    CatalogStatus? status,
    List<Product>? products,
    ApiException? error,
    bool clearError = false,
    DateTime? fetchedAt,
  }) => CatalogState(
    status: status ?? this.status,
    products: products ?? this.products,
    error: clearError ? null : (error ?? this.error),
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );

  @override
  List<Object?> get props => [status, products, error?.code, fetchedAt];
}

/// Daftar produk untuk layar Jual.
// TODO(sinkron): baca dari Drift; isi dari /sync/catalog saat Buka toko.
class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit(this._source) : super(const CatalogState());
  final CatalogSource _source;

  Future<void> load() async {
    if (state.status == CatalogStatus.loading) return;
    emit(state.copyWith(status: CatalogStatus.loading, clearError: true));
    try {
      final list = await _source.fetchProducts();
      emit(CatalogState(status: CatalogStatus.ready, products: list, fetchedAt: DateTime.now()));
    } on ApiException catch (e) {
      emit(state.copyWith(status: CatalogStatus.failure, error: e));
    } catch (_) {
      emit(
        state.copyWith(
          status: CatalogStatus.failure,
          error: const ApiException('GAGAL_MEMUAT', 'Produk gagal dimuat. Coba lagi.'),
        ),
      );
    }
  }
}
