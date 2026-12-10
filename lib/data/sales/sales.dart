import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';
import '../mock/cart_controller.dart';
import 'pos_service.dart';

/// Satu nota dari `GET /pos/transactions` (kasir hanya melihat notanya sendiri).
class SaleRow {
  const SaleRow({
    required this.id,
    required this.invoiceNo,
    required this.status,
    required this.total,
    required this.method,
    required this.itemsCount,
    required this.occurredAt,
    this.customerName,
    this.cashierName,
    this.needsReview = false,
  });

  final int id;
  final String invoiceNo;
  final String status; // paid | cancelled
  final int total;
  final String method; // tunai | transfer | qris
  final int itemsCount;
  final DateTime occurredAt;
  final String? customerName;
  final String? cashierName;
  final bool needsReview;

  bool get cancelled => status == 'cancelled';

  String get methodLabel => switch (method) {
    'tunai' => 'Tunai',
    'transfer' => 'Transfer',
    'qris' => 'QRIS',
    _ => method,
  };

  static SaleRow fromJson(Map<String, dynamic> j) {
    final customer = j['customer'];
    return SaleRow(
      id: (j['id'] as num).toInt(),
      invoiceNo: (j['invoice_no'] as String?) ?? '#${j['id']}',
      status: (j['status'] as String?) ?? '',
      total: (j['total_amount'] as num?)?.round() ?? 0,
      method: (j['payment_method'] as String?) ?? '',
      itemsCount: (j['items_count'] as num?)?.toInt() ?? 0,
      occurredAt: DateTime.tryParse((j['occurred_at'] ?? j['created_at'] ?? '') as String)?.toLocal() ?? DateTime.now(),
      customerName: customer is Map ? customer['name'] as String? : null,
      cashierName: j['cashier_name'] as String?,
      needsReview: j['needs_review'] == true,
    );
  }
}

abstract interface class SalesService {
  /// Nota pada [day] (bawaan hari ini), terbaru di atas.
  Future<List<SaleRow>> fetchDay(DateTime day);

  /// Satu nota lengkap dengan barangnya, untuk lihat ulang dan cetak ulang struk.
  Future<Receipt> fetchReceipt(int id);
}

class ApiSalesService implements SalesService {
  ApiSalesService(this._api);
  final MirApi _api;

  @override
  Future<Receipt> fetchReceipt(int id) async {
    final json = await _api.getJson('/pos/transactions/$id');
    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('RESPON_TIDAK_VALID', 'Nota tidak bisa dibaca. Coba lagi.');
    }
    return receiptFromJson(data);
  }

  @override
  Future<List<SaleRow>> fetchDay(DateTime day) async {
    final date =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final json = await _api.getJson('/pos/transactions', query: {'date': date, 'per_page': 100});
    final data = json['data'];
    if (data is! List) return const [];
    return [for (final r in data) SaleRow.fromJson(r as Map<String, dynamic>)];
  }
}

/// Tanpa server (mode demo dan tes): belum ada nota.
class EmptySalesService implements SalesService {
  const EmptySalesService();
  @override
  Future<List<SaleRow>> fetchDay(DateTime day) async => const [];

  @override
  Future<Receipt> fetchReceipt(int id) async => throw const ApiException('TIDAK_DITEMUKAN', 'Nota tidak ditemukan.');
}

enum SalesStatus { initial, loading, ready, failure }

class SalesState extends Equatable {
  const SalesState({this.status = SalesStatus.initial, this.rows = const [], this.error, this.version = 0});
  final SalesStatus status;
  final List<SaleRow> rows;
  final ApiException? error;
  final int version;

  List<SaleRow> get valid => rows.where((r) => !r.cancelled).toList();
  int get total => valid.fold(0, (s, r) => s + r.total);
  int totalOf(String method) => valid.where((r) => r.method == method).fold(0, (s, r) => s + r.total);

  @override
  List<Object?> get props => [status, version, error?.code];
}

/// Nota hari ini untuk Beranda dan Riwayat. Dimuat saat layar dibuka; tarik untuk muat ulang.
class SalesCubit extends Cubit<SalesState> {
  SalesCubit(this.service) : super(const SalesState());
  final SalesService service;

  Future<void> load() async {
    if (state.status == SalesStatus.loading) return;
    emit(SalesState(status: SalesStatus.loading, rows: state.rows, version: state.version));
    try {
      final rows = await service.fetchDay(DateTime.now());
      emit(SalesState(status: SalesStatus.ready, rows: rows, version: state.version + 1));
    } on ApiException catch (e) {
      emit(SalesState(status: SalesStatus.failure, rows: state.rows, error: e, version: state.version + 1));
    } catch (_) {
      emit(
        SalesState(
          status: SalesStatus.failure,
          rows: state.rows,
          error: const ApiException('GAGAL_MEMUAT', 'Penjualan gagal dimuat. Coba lagi.'),
          version: state.version + 1,
        ),
      );
    }
  }

  void ensureLoaded() {
    if (state.status == SalesStatus.initial) load();
  }

  /// Saat keluar akun: data penjualan staf sebelumnya tidak boleh terlihat.
  void reset() => emit(const SalesState());
}
