import '../api/mir_api.dart';
import '../mock/mock_data.dart';

/// Asal daftar produk untuk layar. Diganti saat tes atau saat mode demo.
abstract interface class CatalogSource {
  Future<List<Product>> fetchProducts();
}

/// Katalog publik `GET /products` (tanpa login).
///
/// Yang ada: nama, harga, kategori, merek, foto.
/// Yang TIDAK ada: jumlah stok, satuan (karung/kg), barcode, harga grosir.
/// Itu datang dari `GET /sync/catalog` setelah login (docs/04-arsitektur-data-sinkron.md).
class PublicCatalogSource implements CatalogSource {
  PublicCatalogSource(this._api);
  final MirApi _api;

  static const _perPage = 100;
  static const _maxPages = 50; // pengaman bila server salah memberi last_page

  @override
  Future<List<Product>> fetchProducts() async {
    final out = <Product>[];
    for (var page = 1; page <= _maxPages; page++) {
      final json = await _api.getJson('/products', query: {'per_page': _perPage, 'page': page, 'sort': 'title'});
      final data = json['data'];
      if (data is! List) {
        throw const ApiException('RESPON_TIDAK_VALID', 'Daftar produk dari server tidak bisa dibaca.');
      }
      for (final item in data) {
        if (item is Map<String, dynamic>) {
          final p = productFromPublicJson(item);
          if (p != null) out.add(p);
        }
      }
      final last = json['last_page'];
      if (last is! int || page >= last) break;
    }
    return out;
  }
}

/// Satu produk dari `/products`. Null bila data inti (id, nama, harga) rusak.
Product? productFromPublicJson(Map<String, dynamic> j) {
  final id = j['id'];
  final title = j['title'];
  final price = j['price'];
  if (id == null || title is! String || title.trim().isEmpty || price is! num) {
    return null;
  }

  String? nameOf(Object? o) => o is Map && o['name'] is String ? (o['name'] as String).trim() : null;
  final image = j['image'];

  return Product(
    id: '$id',
    name: title.trim().replaceAll(RegExp(r'\s+'), ' '),
    brand: nameOf(j['brand']) ?? '',
    category: nameOf(j['category']) ?? 'Lainnya',
    barcode: null,
    // Katalog publik tidak memberi satuan; satuan jual sementara "pcs".
    units: [ProductUnit('pcs', price.round())],
    stockKg: 0,
    stockKnown: false,
    imageUrl: image is String && image.isNotEmpty ? image : null,
  );
}

/// Data contoh di `mock_data.dart` (tes, galeri, demo tanpa internet).
class MockCatalogSource implements CatalogSource {
  const MockCatalogSource();

  @override
  Future<List<Product>> fetchProducts() async => products;
}

double _num(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

/// Katalog lengkap setelah login (`GET /sync/catalog`, wajib kode perangkat):
/// satuan jual dengan `product_unit_id`, barcode, stok asli. Hanya barang aktif yang dijual.
///
/// Harga di sini hanya pratinjau (eceran untuk 1 satuan). Total resmi dihitung server saat nota disimpan.
class SyncCatalogSource implements CatalogSource {
  SyncCatalogSource(this._api);
  final MirApi _api;

  @override
  Future<List<Product>> fetchProducts() async => productsFromSyncJson(await _api.getJson('/sync/catalog'));
}

/// Memakai [SyncCatalogSource] bila sudah login dengan kode perangkat; selain itu katalog publik
/// (barang tampil, tetapi belum bisa disimpan ke nota sampai masuk dengan kode perangkat).
class KasirCatalogSource implements CatalogSource {
  KasirCatalogSource(this._api) : _sync = SyncCatalogSource(_api), _public = PublicCatalogSource(_api);
  final MirApi _api;
  final SyncCatalogSource _sync;
  final PublicCatalogSource _public;

  @override
  Future<List<Product>> fetchProducts() {
    final ready = _api.token != null && (_api.deviceCode ?? '').isNotEmpty;
    return ready ? _sync.fetchProducts() : _public.fetchProducts();
  }
}

List<Product> productsFromSyncJson(Map<String, dynamic> json) {
  // Harga khusus eceran untuk beli 1 (min_qty ≤ 1) per satuan.
  final retail = <int, int>{};
  for (final p in (json['prices'] as List? ?? const [])) {
    if (p is! Map || p['price_type'] != 'eceran' || _num(p['min_qty']) > 1) continue;
    final id = (p['product_unit_id'] as num?)?.toInt();
    if (id != null) retail[id] = _num(p['price']).round();
  }
  final units = <int, List<Map<String, dynamic>>>{};
  for (final u in (json['product_units'] as List? ?? const [])) {
    if (u is Map<String, dynamic> && u['is_sellable'] != false && u['product_id'] is num) {
      (units[(u['product_id'] as num).toInt()] ??= []).add(u);
    }
  }
  final out = <Product>[];
  for (final p in (json['products'] as List? ?? const [])) {
    if (p is! Map<String, dynamic> || p['is_deleted'] == true || p['is_active'] == false) continue;
    final id = (p['id'] as num?)?.toInt();
    final title = (p['title'] as String?)?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
    final list = units[id];
    if (id == null || title.isEmpty || list == null || list.isEmpty) continue;
    final base = _num(p['price']);
    list.sort((a, b) {
      final ab = a['is_base'] == true, bb = b['is_base'] == true;
      return ab == bb ? _num(a['conversion_qty']).compareTo(_num(b['conversion_qty'])) : (ab ? -1 : 1);
    });
    final image = p['image_url'];
    out.add(
      Product(
        id: 'p$id',
        name: title,
        brand: (p['brand'] as String?) ?? '',
        category: (p['category'] as String?) ?? 'Lainnya',
        barcode: list.map((u) => u['barcode']).whereType<String>().where((b) => b.isNotEmpty).firstOrNull,
        units: [
          for (final u in list)
            ProductUnit(
              (u['unit_name'] as String?) ?? 'Satuan',
              retail[(u['id'] as num).toInt()] ?? (base * _num(u['conversion_qty'])).round(),
              kgPerUnit: _num(u['conversion_qty']) <= 0 ? 1 : _num(u['conversion_qty']),
              step: 1,
              id: (u['id'] as num).toInt(),
              allowDecimal: u['allow_decimal_qty'] == true,
            ),
        ],
        stockKg: _num(p['current_stock']),
        minStockKg: _num(p['min_stock']),
        imageUrl: image is String && image.isNotEmpty ? image : null,
      ),
    );
  }
  out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return out;
}
