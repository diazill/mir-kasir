/// Model untuk fitur Kelola barang (Mode Gudang). Data dari `GET /sync/catalog`
/// dan endpoint gudang. Jumlah stok selalu dalam satuan dasar produk.
library;

double _num(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

/// Alasan koreksi/opname (sama dengan `App\Enums\AdjustmentReason` di Laravel).
enum StockReason {
  initial('stok_awal', 'Stok awal'),
  miscount('salah_hitung', 'Salah hitung'),
  shrinkage('susut', 'Susut / tercecer'),
  damaged('rusak', 'Rusak'),
  expired('kedaluwarsa', 'Kedaluwarsa'),
  lost('hilang', 'Hilang'),
  other('lainnya', 'Lainnya');

  const StockReason(this.code, this.label);
  final String code;
  final String label;

  /// "Lainnya" wajib disertai catatan (aturan server).
  bool get needsNote => this == StockReason.other;

  static StockReason? fromCode(String? c) => values.where((r) => r.code == c).firstOrNull;
}

class WhUnit {
  const WhUnit({
    required this.id,
    required this.productId,
    required this.name,
    required this.conversionQty,
    required this.isBase,
    required this.allowDecimal,
    required this.isSellable,
    this.barcode,
  });

  final int id;
  final int productId;
  final String name;

  /// Isi satuan ini dalam satuan dasar (karung = 50 kg).
  final double conversionQty;
  final bool isBase;
  final bool allowDecimal;
  final bool isSellable;
  final String? barcode;

  bool get hasBarcode => barcode != null && barcode!.isNotEmpty;

  WhUnit withBarcode(String? code) => WhUnit(
    id: id,
    productId: productId,
    name: name,
    conversionQty: conversionQty,
    isBase: isBase,
    allowDecimal: allowDecimal,
    isSellable: isSellable,
    barcode: code,
  );

  static WhUnit fromJson(Map<String, dynamic> j) => WhUnit(
    id: (j['id'] as num).toInt(),
    productId: (j['product_id'] as num).toInt(),
    name: (j['unit_name'] as String?) ?? 'Satuan',
    conversionQty: _num(j['conversion_qty']),
    isBase: j['is_base'] == true,
    allowDecimal: j['allow_decimal_qty'] == true,
    isSellable: j['is_sellable'] != false,
    barcode: (j['barcode'] as String?)?.trim().isEmpty == true ? null : j['barcode'] as String?,
  );
}

class WhProduct {
  const WhProduct({
    required this.id,
    required this.title,
    required this.price,
    required this.currentStock,
    required this.units,
    this.sku,
    this.category,
    this.brand,
    this.minStock = 0,
    this.isActive = true,
    this.imageUrl,
    this.imageCount = 0,
  });

  final int id;
  final String title;
  final String? sku;
  final String? category;
  final String? brand;
  final int price;
  final double currentStock;
  final double minStock;
  final bool isActive;
  final String? imageUrl;
  final int imageCount;
  final List<WhUnit> units;

  WhUnit? get baseUnit => units.where((u) => u.isBase).firstOrNull ?? units.firstOrNull;
  String get baseUnitName => baseUnit?.name ?? 'pcs';

  bool get hasBarcode => units.any((u) => u.hasBarcode);
  bool get hasPhoto => imageCount > 0 || imageUrl != null;

  /// Stok belum pernah diisi (semua produk awalnya 0).
  bool get stockEmpty => currentStock <= 0;

  /// Jumlah hal yang belum lengkap: barcode, foto, stok.
  int get missingCount => (hasBarcode ? 0 : 1) + (hasPhoto ? 0 : 1) + (stockEmpty ? 1 : 0);
  bool get complete => missingCount == 0;

  WhProduct copyWith({
    double? currentStock,
    List<WhUnit>? units,
    String? imageUrl,
    int? imageCount,
    String? title,
    int? price,
    double? minStock,
    bool? isActive,
    String? category,
    String? brand,
    bool clearCategory = false,
    bool clearBrand = false,
  }) => WhProduct(
    id: id,
    title: title ?? this.title,
    sku: sku,
    category: clearCategory ? null : (category ?? this.category),
    brand: clearBrand ? null : (brand ?? this.brand),
    price: price ?? this.price,
    currentStock: currentStock ?? this.currentStock,
    minStock: minStock ?? this.minStock,
    isActive: isActive ?? this.isActive,
    imageUrl: imageUrl ?? this.imageUrl,
    imageCount: imageCount ?? this.imageCount,
    units: units ?? this.units,
  );

  static WhProduct fromJson(Map<String, dynamic> j, List<WhUnit> units) => WhProduct(
    id: (j['id'] as num).toInt(),
    title: ((j['title'] as String?) ?? '').trim().replaceAll(RegExp(r'\s+'), ' '),
    sku: j['sku'] as String?,
    category: j['category'] as String?,
    brand: j['brand'] as String?,
    price: _num(j['price']).round(),
    currentStock: _num(j['current_stock']),
    minStock: _num(j['min_stock']),
    isActive: j['is_active'] != false,
    imageUrl: (j['image_url'] as String?)?.isEmpty == true ? null : j['image_url'] as String?,
    imageCount: (j['image_count'] as num?)?.toInt() ?? (j['image_url'] != null ? 1 : 0),
    units: units
      ..sort((a, b) => a.isBase == b.isBase ? a.conversionQty.compareTo(b.conversionQty) : (a.isBase ? -1 : 1)),
  );
}

/// Hasil `GET /barcode/{barcode}` dan `PUT /product-units/{id}/barcode`.
class BarcodeInfo {
  const BarcodeInfo({
    required this.productUnitId,
    required this.productId,
    required this.title,
    required this.unitName,
    required this.stockBaseQty,
    this.barcode,
    this.baseUnitName,
    this.conversionQty = 1,
    this.price = 0,
    this.allowDecimal = false,
    this.isActive = true,
    this.isSellable = true,
  });

  /// Harga jual per satuan ini untuk 1 (dari server, eceran).
  final int price;
  final bool allowDecimal;
  final bool isActive;
  final bool isSellable;

  final int productUnitId;
  final int productId;
  final String title;
  final String unitName;
  final String? barcode;
  final String? baseUnitName;
  final double conversionQty;
  final double stockBaseQty;

  static BarcodeInfo fromJson(Map<String, dynamic> j) => BarcodeInfo(
    productUnitId: (j['product_unit_id'] as num).toInt(),
    productId: (j['product_id'] as num).toInt(),
    title: (j['title'] as String?) ?? '',
    unitName: (j['unit_name'] as String?) ?? '',
    barcode: j['barcode'] as String?,
    baseUnitName: j['base_unit_name'] as String?,
    conversionQty: _num(j['conversion_qty']),
    stockBaseQty: _num(j['stock_base_qty']),
    price: _num(j['price']).round(),
    allowDecimal: j['allow_decimal_qty'] == true,
    isActive: j['is_active'] != false,
    isSellable: j['is_sellable'] != false,
  );
}

/// Pemilik barcode saat server menjawab `BARCODE_SUDAH_DIPAKAI`.
class BarcodeOwner {
  const BarcodeOwner({
    required this.productId,
    required this.productUnitId,
    required this.title,
    required this.unitName,
  });
  final int productId;
  final int productUnitId;
  final String title;
  final String unitName;

  static BarcodeOwner? fromDetails(Map<String, dynamic>? d) {
    if (d == null || d['product_unit_id'] == null) return null;
    return BarcodeOwner(
      productId: (d['product_id'] as num).toInt(),
      productUnitId: (d['product_unit_id'] as num).toInt(),
      title: (d['title'] as String?) ?? '',
      unitName: (d['unit_name'] as String?) ?? '',
    );
  }
}

/// Hasil `POST /stock/opname` dan `POST /stock/adjust`.
class StockResult {
  const StockResult({
    required this.productId,
    required this.currentStock,
    required this.baseUnitName,
    required this.movementType,
    required this.qtyChange,
    required this.replayed,
    this.reason,
    this.unitName,
    this.qty,
    this.createdAt,
  });

  final int productId;
  final double currentStock;
  final String baseUnitName;
  final String movementType; // OPNAME | ADJUSTMENT
  final StockReason? reason;

  /// Perubahan dalam satuan dasar ("-50.000").
  final double qtyChange;

  /// Satuan dan jumlah yang dimasukkan staf ("1 Karung").
  final String? unitName;
  final double? qty;
  final DateTime? createdAt;

  /// Server sudah pernah menerima permintaan ini (dikirim ulang karena sinyal putus).
  final bool replayed;

  static StockResult fromJson(Map<String, dynamic> json) {
    final d = json['data'] as Map<String, dynamic>;
    final m = (d['movement'] as Map<String, dynamic>?) ?? const {};
    return StockResult(
      productId: (d['product_id'] as num).toInt(),
      currentStock: _num(d['current_stock']),
      baseUnitName: (d['base_unit_name'] as String?) ?? '',
      movementType: (m['type'] as String?) ?? '',
      reason: StockReason.fromCode(m['reason'] as String?),
      qtyChange: _num(m['qty_change']),
      unitName: m['unit_name'] as String?,
      qty: m['qty'] == null ? null : _num(m['qty']),
      createdAt: m['created_at'] is String ? DateTime.tryParse(m['created_at'] as String) : null,
      replayed: json['replayed'] == true,
    );
  }
}

/// Hasil `POST /products/{id}/images`.
class UploadedImage {
  const UploadedImage({
    required this.id,
    required this.url,
    required this.isPrimary,
    this.productImageUrl,
    this.imageCount,
  });
  final int id;
  final String url;
  final bool isPrimary;
  final String? productImageUrl;
  final int? imageCount;

  static UploadedImage fromJson(Map<String, dynamic> j) {
    final d = j['data'] as Map<String, dynamic>;
    final p = j['product'] as Map<String, dynamic>?;
    return UploadedImage(
      id: (d['id'] as num).toInt(),
      url: d['url'] as String,
      isPrimary: d['is_primary'] == true,
      productImageUrl: p?['image_url'] as String?,
      imageCount: (p?['image_count'] as num?)?.toInt(),
    );
  }
}
