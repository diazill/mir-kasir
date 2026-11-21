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
