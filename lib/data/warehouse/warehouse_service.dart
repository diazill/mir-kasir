import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../api/mir_api.dart';
import 'product_edit.dart';
import 'warehouse_models.dart';

export 'product_edit.dart';

/// Barcode sudah terpasang di satuan produk lain.
class BarcodeTakenException extends ApiException {
  BarcodeTakenException(ApiException e, this.owner) : super(e.code, e.message, status: e.status, details: e.details);
  final BarcodeOwner? owner;
}

/// Panggilan API Kelola barang (online). Peran: owner, admin, gudang.
abstract interface class WarehouseService {
  /// Semua produk dengan satuan, barcode, stok, dan info foto (`GET /sync/catalog`).
  Future<List<WhProduct>> fetchProducts();

  /// Null bila barcode belum terdaftar.
  Future<BarcodeInfo?> lookupBarcode(String barcode);

  /// Pasang ([barcode] terisi) atau lepas ([barcode] null). Bentrok → [BarcodeTakenException].
  Future<BarcodeInfo> setBarcode(int productUnitId, String? barcode);

  /// Isi stok hasil hitung (satuan dasar). [idempotencyKey] dipakai ulang saat coba lagi.
  Future<StockResult> opname({
    required int productId,
    required double countedBaseQty,
    required double expectedBaseQty,
    required StockReason reason,
    required String idempotencyKey,
    String? notes,
  });

  /// Koreksi +/− dalam satuan [productUnitId] (null = satuan dasar).
  Future<StockResult> adjust({
    required int productId,
    required double qty,
    required StockReason reason,
    required String idempotencyKey,
    int? productUnitId,
    String? notes,
  });

  Future<UploadedImage> uploadImage({
    required int productId,
    required Uint8List bytes,
    required String filename,
    bool? isPrimary,
    void Function(double progress)? onProgress,
  });

  /// Isi form edit (`GET /products/{id}/edit`), termasuk barang nonaktif.
  Future<ProductEdit> fetchEdit(int productId);

  /// Ubah data barang. [changes] hanya kolom yang berubah; [expected] = nilai lamanya.
  /// Bentrok dengan perubahan orang lain → [ProductConflictException].
  Future<ProductEdit> updateProduct(int productId, Map<String, Object?> changes, Map<String, Object?> expected);

  /// Ganti seluruh daftar harga satu satuan. Kosong = harga dasar × isi.
  Future<EditUnit> setUnitPrices(int productUnitId, List<PriceTier> tiers);

  Future<List<NamedRef>> fetchCategories();
  Future<List<NamedRef>> fetchBrands();
}

class ApiWarehouseService implements WarehouseService {
  ApiWarehouseService(this._api);
  final MirApi _api;

  /// Angka untuk server: titik desimal, tanpa nol berlebih ("1.5", "37").
  static String _qty(double v) {
    final s = v.toStringAsFixed(3);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }

  @override
  Future<List<WhProduct>> fetchProducts() async {
    final json = await _api.getJson('/sync/catalog');
    final unitsByProduct = <int, List<WhUnit>>{};
    for (final u in (json['product_units'] as List? ?? const [])) {
      if (u is! Map<String, dynamic>) continue;
      final unit = WhUnit.fromJson(u);
      (unitsByProduct[unit.productId] ??= []).add(unit);
    }
    final out = <WhProduct>[];
    for (final p in (json['products'] as List? ?? const [])) {
      if (p is! Map<String, dynamic> || p['is_deleted'] == true) continue;
      final id = (p['id'] as num).toInt();
      out.add(WhProduct.fromJson(p, unitsByProduct[id] ?? []));
    }
    out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return out;
  }

  @override
  Future<BarcodeInfo?> lookupBarcode(String barcode) async {
    try {
      final json = await _api.getJson('/barcode/${Uri.encodeComponent(barcode.trim())}');
      return BarcodeInfo.fromJson(json['data'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.code == 'BARCODE_TIDAK_DITEMUKAN') return null;
      rethrow;
    }
  }

  @override
  Future<BarcodeInfo> setBarcode(int productUnitId, String? barcode) async {
    try {
      final json = await _api.putJson('/product-units/$productUnitId/barcode', {'barcode': barcode?.trim()});
      return BarcodeInfo.fromJson(json['data'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.code == 'BARCODE_SUDAH_DIPAKAI') throw BarcodeTakenException(e, BarcodeOwner.fromDetails(e.details));
      rethrow;
    }
  }

  @override
  Future<StockResult> opname({
    required int productId,
    required double countedBaseQty,
    required double expectedBaseQty,
    required StockReason reason,
    required String idempotencyKey,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/stock/opname',
      {
        'product_id': productId,
        'counted_base_qty': _qty(countedBaseQty),
        'expected_base_qty': _qty(expectedBaseQty),
        'reason': reason.code,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return StockResult.fromJson(json);
  }

  @override
  Future<StockResult> adjust({
    required int productId,
    required double qty,
    required StockReason reason,
    required String idempotencyKey,
    int? productUnitId,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/stock/adjust',
      {
        'product_id': productId,
        'product_unit_id': ?productUnitId,
        'qty': _qty(qty),
        'reason': reason.code,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return StockResult.fromJson(json);
  }

  @override
  Future<UploadedImage> uploadImage({
    required int productId,
    required Uint8List bytes,
    required String filename,
    bool? isPrimary,
    void Function(double progress)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'image': MultipartFile.fromBytes(bytes, filename: filename),
      if (isPrimary != null) 'is_primary': isPrimary ? '1' : '0',
    });
    final json = await _api.postForm('/products/$productId/images', form, onProgress: onProgress);
    return UploadedImage.fromJson(json);
  }

  @override
  Future<ProductEdit> fetchEdit(int productId) async {
    final json = await _api.getJson('/products/$productId/edit');
    return ProductEdit.fromJson(json['data'] as Map<String, dynamic>);
  }

  @override
  Future<ProductEdit> updateProduct(int productId, Map<String, Object?> changes, Map<String, Object?> expected) async {
    try {
      final json = await _api.patchJson('/products/$productId', {...changes, 'expected': expected});
      return ProductEdit.fromJson(json['data'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.code == 'DATA_SUDAH_BERUBAH') throw ProductConflictException(e);
      rethrow;
    }
  }

  @override
  Future<EditUnit> setUnitPrices(int productUnitId, List<PriceTier> tiers) async {
    final json = await _api.putJson('/product-units/$productUnitId/prices', {
      'prices': [for (final t in tiers) t.toJson()],
    });
    return EditUnit.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<List<NamedRef>> _refs(String path) async {
    final json = await _api.getJson(path);
    return [for (final r in (json['data'] as List? ?? const [])) ?NamedRef.fromJson(r)];
  }

  @override
  Future<List<NamedRef>> fetchCategories() => _refs('/categories');

  @override
  Future<List<NamedRef>> fetchBrands() => _refs('/brands');
}
