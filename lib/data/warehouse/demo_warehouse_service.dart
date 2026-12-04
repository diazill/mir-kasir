import 'dart:typed_data';

import '../api/mir_api.dart';
import '../mock/mock_data.dart' as mock;
import 'warehouse_models.dart';
import 'warehouse_service.dart';

/// Gudang di memori: mode demo (`MIR_DEMO=true`) dan tes layar.
/// Meniru aturan server: barcode unik, stok tidak boleh minus saat dikurangi,
/// kunci idempotensi yang sama tidak dicatat dua kali.
class DemoWarehouseService implements WarehouseService {
  DemoWarehouseService({this.delay = const Duration(milliseconds: 250), List<WhProduct>? seed})
    : _products = seed ?? _fromMock();

  final Duration delay;
  List<WhProduct> _products;
  final Map<String, StockResult> _done = {};
  int _imageId = 100;

  static List<WhProduct> _fromMock() {
    var unitId = 1;
    return [
      for (final (i, p) in mock.products.indexed)
        () {
          final pid = i + 1;
          // Satuan dasar = isi 1 (kg/bungkus); karung = isi 50.
          final units = [
            for (final u in p.units)
              WhUnit(
                id: unitId++,
                productId: pid,
                name: u.name[0].toUpperCase() + u.name.substring(1),
                conversionQty: u.kgPerUnit,
                isBase: u.kgPerUnit == 1,
                allowDecimal: u.step < 1,
                isSellable: true,
                // Hanya satuan pertama yang (kadang) sudah punya barcode.
                barcode: u == p.units.first && i.isEven ? p.barcode : null,
              ),
          ];
          return WhProduct(
            id: pid,
            title: p.name,
            brand: p.brand,
            category: p.category,
            // Harga per satuan dasar (kg/bungkus), seperti products.price di server.
            price:
                (p.units.where((u) => u.kgPerUnit == 1).firstOrNull?.price ?? (p.mainUnit.price / p.mainUnit.kgPerUnit))
                    .round(),
            currentStock: i % 3 == 0 ? p.stockKg : 0,
            units: units,
          );
        }(),
    ];
  }

  Future<void> _wait() => Future<void>.delayed(delay);

  WhProduct _product(int id) => _products.firstWhere(
    (p) => p.id == id,
    orElse: () => throw const ApiException('TIDAK_DITEMUKAN', 'Barang tidak ditemukan.', status: 404),
  );

  void _put(WhProduct p) => _products = [for (final x in _products) x.id == p.id ? p : x];

  @override
  Future<List<WhProduct>> fetchProducts() async {
    await _wait();
    return List.of(_products);
  }

  BarcodeInfo _info(WhProduct p, WhUnit u) => BarcodeInfo(
    productUnitId: u.id,
    productId: p.id,
    title: p.title,
    unitName: u.name,
    barcode: u.barcode,
    baseUnitName: p.baseUnitName,
    conversionQty: u.conversionQty,
    stockBaseQty: p.currentStock,
    price: (p.price * u.conversionQty).round(),
    allowDecimal: u.allowDecimal,
    isSellable: u.isSellable,
  );

  @override
  Future<BarcodeInfo?> lookupBarcode(String barcode) async {
    await _wait();
    for (final p in _products) {
      for (final u in p.units) {
        if (u.barcode == barcode) return _info(p, u);
      }
    }
    return null;
  }

  @override
  Future<BarcodeInfo> setBarcode(int productUnitId, String? barcode) async {
    await _wait();
    final code = barcode?.trim();
    for (final p in _products) {
      for (final u in p.units) {
        if (code != null && u.barcode == code && u.id != productUnitId) {
          final e = ApiException(
            'BARCODE_SUDAH_DIPAKAI',
            'Barcode $code sudah dipakai ${p.title} (${u.name}).',
            status: 409,
            details: {'product_id': p.id, 'product_unit_id': u.id, 'title': p.title, 'unit_name': u.name},
          );
          throw BarcodeTakenException(e, BarcodeOwner.fromDetails(e.details));
        }
      }
    }
    final p = _products.firstWhere((p) => p.units.any((u) => u.id == productUnitId));
    final updated = p.copyWith(units: [for (final u in p.units) u.id == productUnitId ? u.withBarcode(code) : u]);
    _put(updated);
    return _info(updated, updated.units.firstWhere((u) => u.id == productUnitId));
  }

  StockResult _result(WhProduct p, String type, StockReason reason, double change, {String? unit, double? qty}) =>
      StockResult(
        productId: p.id,
        currentStock: p.currentStock,
        baseUnitName: p.baseUnitName,
        movementType: type,
        reason: reason,
        qtyChange: change,
        unitName: unit ?? p.baseUnitName,
        qty: qty ?? change.abs(),
        createdAt: DateTime.now(),
        replayed: false,
      );

  StockResult? _replay(String key) {
    final r = _done[key];
    if (r == null) return null;
    return StockResult(
      productId: r.productId,
      currentStock: r.currentStock,
      baseUnitName: r.baseUnitName,
      movementType: r.movementType,
      reason: r.reason,
      qtyChange: r.qtyChange,
      unitName: r.unitName,
      qty: r.qty,
      createdAt: r.createdAt,
      replayed: true,
    );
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
    await _wait();
    final again = _replay(idempotencyKey);
    if (again != null) return again;
    final p = _product(productId);
    final delta = countedBaseQty - expectedBaseQty;
    final updated = p.copyWith(currentStock: p.currentStock + delta);
    _put(updated);
    return _done[idempotencyKey] = _result(updated, 'OPNAME', reason, delta);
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
    await _wait();
    final again = _replay(idempotencyKey);
    if (again != null) return again;
    final p = _product(productId);
    final unit = productUnitId == null ? p.baseUnit! : p.units.firstWhere((u) => u.id == productUnitId);
    final delta = qty * unit.conversionQty;
    if (p.currentStock + delta < 0) {
      throw ApiException('STOK_TIDAK_CUKUP', 'Stok ${p.title} tidak cukup.', status: 422);
    }
    final updated = p.copyWith(currentStock: p.currentStock + delta);
    _put(updated);
    return _done[idempotencyKey] = _result(updated, 'ADJUSTMENT', reason, delta, unit: unit.name, qty: qty);
  }

  @override
  Future<UploadedImage> uploadImage({
    required int productId,
    required Uint8List bytes,
    required String filename,
    bool? isPrimary,
    void Function(double progress)? onProgress,
  }) async {
    for (var i = 1; i <= 4; i++) {
      await Future<void>.delayed(delay ~/ 4);
      onProgress?.call(i / 4);
    }
    final p = _product(productId);
    final updated = p.copyWith(imageCount: p.imageCount + 1, imageUrl: p.imageUrl ?? 'demo://foto/$productId');
    _put(updated);
    return UploadedImage(
      id: _imageId++,
      url: 'demo://foto/$productId',
      isPrimary: p.imageCount == 0,
      productImageUrl: updated.imageUrl,
      imageCount: updated.imageCount,
    );
  }

  // ---- Edit barang (meniru WarehouseProductController) ----

  /// Kolom yang tidak ada di WhProduct: deskripsi, berat, unggulan, id kategori/merek.
  final Map<int, Map<String, Object?>> _extra = {};
  final Map<int, List<PriceTier>> _tiers = {};

  /// Jumlah panggilan PATCH (tes: konflik tidak boleh dikirim ulang otomatis).
  int updateCalls = 0;

  late final List<NamedRef> _categories = [
    for (final (i, c) in {for (final p in _products) p.category}.whereType<String>().indexed) NamedRef(i + 1, c),
  ];
  late final List<NamedRef> _brands = [
    for (final (i, b) in {for (final p in _products) p.brand}.whereType<String>().indexed) NamedRef(i + 1, b),
  ];

  EditUnit _editUnit(WhProduct p, WhUnit u) {
    final tiers = _tiers[u.id] ?? const <PriceTier>[];
    final retail = tiers.where((t) => t.type == PriceType.eceran && t.minQty <= 1).firstOrNull;
    return EditUnit(
      productUnitId: u.id,
      unitName: u.name,
      conversionQty: u.conversionQty,
      baseUnitName: p.baseUnitName,
      barcode: u.barcode,
      allowDecimal: u.allowDecimal,
      isSellable: u.isSellable,
      price: retail?.price ?? (p.price * u.conversionQty).round(),
      tiers: tiers,
    );
  }

  ProductEdit _edit(WhProduct p) {
    final x = _extra[p.id] ?? const {};
    return ProductEdit(
      id: p.id,
      title: p.title,
      blurb: x['blurb'] as String?,
      price: p.price,
      weightGram: (x['weight_gram'] as int?) ?? 1000,
      minStock: p.minStock == 0 ? null : p.minStock,
      currentStock: p.currentStock,
      isActive: p.isActive,
      isBest: x['is_best_product'] == true,
      category: _categories.where((c) => c.name == p.category).firstOrNull,
      brand: _brands.where((b) => b.name == p.brand).firstOrNull,
      units: [for (final u in p.units) _editUnit(p, u)],
      imageUrl: p.imageUrl,
      imageCount: p.imageCount,
    );
  }

  @override
  Future<ProductEdit> fetchEdit(int productId) async {
    await _wait();
    return _edit(_product(productId));
  }

  @override
  Future<ProductEdit> updateProduct(int productId, Map<String, Object?> changes, Map<String, Object?> expected) async {
    await _wait();
    updateCalls++;
    final p = _product(productId);
    final now = _edit(p).fields;
    final conflicts = <String, Object?>{
      for (final e in expected.entries)
        if (changes.containsKey(e.key) && !_same(now[e.key], e.value)) e.key: now[e.key],
    };
    if (conflicts.isNotEmpty) {
      throw ProductConflictException(
        ApiException(
          'DATA_SUDAH_BERUBAH',
          'Data barang sudah diubah orang lain. Muat ulang lalu ulangi perubahan.',
          status: 409,
          details: conflicts,
        ),
      );
    }
    final c = changes;
    final updated = p.copyWith(
      title: c['title'] as String?,
      price: c['price'] as int?,
      minStock: c.containsKey('min_stock') ? ((c['min_stock'] as num?)?.toDouble() ?? 0) : null,
      isActive: c['is_active'] as bool?,
      category: _categories.where((x) => x.id == c['category_id']).firstOrNull?.name,
      clearCategory: c.containsKey('category_id') && c['category_id'] == null,
      brand: _brands.where((x) => x.id == c['brand_id']).firstOrNull?.name,
      clearBrand: c.containsKey('brand_id') && c['brand_id'] == null,
    );
    _put(updated);
    final x = _extra[productId] ??= {};
    for (final k in ['blurb', 'weight_gram', 'is_best_product']) {
      if (c.containsKey(k)) x[k] = c[k];
    }
    return _edit(updated);
  }

  static bool _same(Object? a, Object? b) => a is num && b is num ? a.toDouble() == b.toDouble() : a == b;

  /// Tes: tiru perubahan dari dashboard oleh orang lain.
  void changeOnServer(int productId, {int? price}) => _put(_product(productId).copyWith(price: price));

  @override
  Future<EditUnit> setUnitPrices(int productUnitId, List<PriceTier> tiers) async {
    await _wait();
    final p = _products.firstWhere((p) => p.units.any((u) => u.id == productUnitId));
    _tiers[productUnitId] = List.of(tiers);
    return _editUnit(p, p.units.firstWhere((u) => u.id == productUnitId));
  }

  @override
  Future<List<NamedRef>> fetchCategories() async => _categories;

  @override
  Future<List<NamedRef>> fetchBrands() async => _brands;
}
