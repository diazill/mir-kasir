/// Model untuk Edit barang (Mode Gudang, online):
/// `GET /products/{id}/edit`, `PATCH /products/{id}`, `PUT /product-units/{id}/prices`.
/// HPP tidak pernah dikirim server dan tidak bisa diubah dari HP.
library;

import '../api/mir_api.dart';

double? _numOrNull(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s),
  _ => null,
};

double _num(Object? v) => _numOrNull(v) ?? 0;

/// Pilihan kategori / merek (`GET /categories`, `GET /brands`).
class NamedRef {
  const NamedRef(this.id, this.name);
  final int id;
  final String name;

  static NamedRef? fromJson(Object? j) =>
      j is Map && j['id'] is num ? NamedRef((j['id'] as num).toInt(), '${j['name'] ?? ''}') : null;
}

/// Jenis harga per satuan yang boleh diatur dari HP.
enum PriceType {
  eceran('Eceran'),
  grosir('Grosir');

  const PriceType(this.label);
  final String label;

  static PriceType from(String? v) => v == 'grosir' ? PriceType.grosir : PriceType.eceran;
}

/// Satu baris harga khusus satuan: berlaku mulai [minQty] (dalam satuan itu).
class PriceTier {
  const PriceTier({required this.type, required this.minQty, required this.price});
  final PriceType type;
  final double minQty;
  final int price;

  static PriceTier fromJson(Map<String, dynamic> j) => PriceTier(
    type: PriceType.from(j['price_type'] as String?),
    minQty: _num(j['min_qty']),
    price: _num(j['price']).round(),
  );

  Map<String, Object> toJson() => {'price_type': type.name, 'min_qty': minQty, 'price': price};
}

/// Satuan di form edit. Sama dengan respons scan barcode.
class EditUnit {
  const EditUnit({
    required this.productUnitId,
    required this.unitName,
    required this.conversionQty,
    required this.price,
    required this.tiers,
    this.baseUnitName,
    this.barcode,
    this.allowDecimal = false,
    this.isSellable = true,
  });

  final int productUnitId;
  final String unitName;
  final double conversionQty;
  final String? baseUnitName;
  final String? barcode;
  final bool allowDecimal;
  final bool isSellable;

  /// Harga jual 1 satuan ini yang sedang berlaku (sudah dihitung server).
  final int price;

  /// Harga khusus satuan ini. Kosong = harga dasar × isi.
  final List<PriceTier> tiers;

  bool get hasCustomPrice => tiers.isNotEmpty;

  static EditUnit fromJson(Map<String, dynamic> j) => EditUnit(
    productUnitId: (j['product_unit_id'] as num).toInt(),
    unitName: (j['unit_name'] as String?) ?? 'Satuan',
    conversionQty: _num(j['conversion_qty']),
    baseUnitName: j['base_unit_name'] as String?,
    barcode: (j['barcode'] as String?)?.trim().isEmpty == true ? null : j['barcode'] as String?,
    allowDecimal: j['allow_decimal_qty'] == true,
    isSellable: j['is_sellable'] != false,
    price: _num(j['price']).round(),
    tiers: [
      for (final t in (j['price_tiers'] as List? ?? const []))
        if (t is Map<String, dynamic>) PriceTier.fromJson(t),
    ],
  );
}

/// Data form edit satu barang.
class ProductEdit {
  const ProductEdit({
    required this.id,
    required this.title,
    required this.price,
    required this.currentStock,
    required this.isActive,
    required this.isBest,
    required this.units,
    this.blurb,
    this.weightGram,
    this.minStock,
    this.category,
    this.brand,
    this.imageUrl,
    this.imageCount = 0,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String? blurb;

  /// Harga eceran per 1 satuan dasar.
  final int price;
  final int? weightGram;
  final double? minStock;
  final double currentStock;
  final bool isActive;
  final bool isBest;
  final NamedRef? category;
  final NamedRef? brand;
  final List<EditUnit> units;
  final String? imageUrl;
  final int imageCount;
  final DateTime? updatedAt;

  String get baseUnitName =>
      units.where((u) => u.conversionQty == 1).firstOrNull?.unitName ?? units.firstOrNull?.baseUnitName ?? 'pcs';

  /// Nilai kolom seperti dikirim ke `PATCH` (kunci = nama field server).
  Map<String, Object?> get fields => {
    'title': title,
    'blurb': blurb,
    'price': price,
    'weight_gram': weightGram,
    'min_stock': minStock,
    'category_id': category?.id,
    'brand_id': brand?.id,
    'is_best_product': isBest,
    'is_active': isActive,
  };

  ProductEdit withUnit(EditUnit u) => ProductEdit(
    id: id,
    title: title,
    blurb: blurb,
    price: price,
    weightGram: weightGram,
    minStock: minStock,
    currentStock: currentStock,
    isActive: isActive,
    isBest: isBest,
    category: category,
    brand: brand,
    units: [for (final x in units) x.productUnitId == u.productUnitId ? u : x],
    imageUrl: imageUrl,
    imageCount: imageCount,
    updatedAt: updatedAt,
  );

  static ProductEdit fromJson(Map<String, dynamic> j) {
    final images = [
      for (final i in (j['images'] as List? ?? const []))
        if (i is Map && i['url'] is String) i,
    ];
    final primary = images.where((i) => i['is_primary'] == true).firstOrNull ?? images.firstOrNull;
    return ProductEdit(
      id: (j['id'] as num).toInt(),
      title: ((j['title'] as String?) ?? '').trim(),
      blurb: (j['blurb'] as String?)?.trim().isEmpty == true ? null : j['blurb'] as String?,
      price: _num(j['price']).round(),
      weightGram: _numOrNull(j['weight_gram'])?.round(),
      minStock: _numOrNull(j['min_stock']),
      currentStock: _num(j['current_stock']),
      isActive: j['is_active'] != false,
      isBest: j['is_best_product'] == true,
      category: NamedRef.fromJson(j['category']),
      brand: NamedRef.fromJson(j['brand']),
      units: [
        for (final u in (j['units'] as List? ?? const []))
          if (u is Map<String, dynamic>) EditUnit.fromJson(u),
      ],
      imageUrl: primary?['url'] as String?,
      imageCount: images.length,
      updatedAt: j['updated_at'] is String ? DateTime.tryParse(j['updated_at'] as String) : null,
    );
  }
}

/// 409 `DATA_SUDAH_BERUBAH`: orang lain sudah mengubah kolom yang sama.
/// [current] = nilai sekarang di server untuk kolom yang bentrok.
class ProductConflictException extends ApiException {
  ProductConflictException(ApiException e)
    : current = e.details ?? const {},
      super(e.code, e.message, status: e.status, details: e.details, errors: e.errors);
  final Map<String, dynamic> current;
}
