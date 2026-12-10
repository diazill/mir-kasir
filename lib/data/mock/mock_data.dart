// DATA CONTOH untuk tampilan. Hapus setelah API Laravel tersambung.
// Harga di sini hanya untuk pratinjau; total final selalu dari server (PRD §2).

class ProductUnit {
  const ProductUnit(this.name, this.price, {this.kgPerUnit = 1, this.step = 1, this.id, this.allowDecimal = false});
  final String name; // 'karung' atau 'kg'
  final int price; // harga jual per satuan (bukan harga beli), hanya pratinjau
  final double kgPerUnit;
  final double step; // langkah tambah/kurang jumlah

  /// `product_unit_id` di server. Null = belum dari data login (katalog publik/contoh):
  /// barang ini belum bisa disimpan ke nota server.
  final int? id;
  final bool allowDecimal;

  /// Jumlah boleh pecahan (37,5 kg).
  bool get decimal => allowDecimal || step < 1;

  Map<String, Object?> toJson() => {
    'name': name,
    'price': price,
    'kg': kgPerUnit,
    'step': step,
    'id': id,
    'dec': allowDecimal,
  };

  static ProductUnit fromJson(Map<String, dynamic> j) => ProductUnit(
    j['name'] as String? ?? 'Satuan',
    (j['price'] as num?)?.round() ?? 0,
    kgPerUnit: (j['kg'] as num?)?.toDouble() ?? 1,
    step: (j['step'] as num?)?.toDouble() ?? 1,
    id: (j['id'] as num?)?.toInt(),
    allowDecimal: j['dec'] == true,
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.barcode,
    required this.units,
    required this.stockKg,
    this.minStockKg = 250,
    this.imageUrl,
    this.imageAsset,
    this.stockKnown = true,
  });

  /// Salah jika stok belum diketahui (mis. produk dari katalog publik
  /// `/products`, yang hanya memberi tersedia/habis). Stok asli datang
  /// dari `/sync/catalog` setelah login. Produk ini tidak diblokir.
  final bool stockKnown;

  /// Foto contoh dari aset (sementara, sampai foto datang dari API).
  final String? imageAsset;

  /// Foto produk dari API (boleh kosong; tampil ikon kategori).
  final String? imageUrl;

  /// "29 karung" atau "46 pcs" (singkat, untuk ubin).
  String get stockShort {
    if (!stockKnown) return 'stok belum sinkron';
    final sack = units.where((u) => u.name == 'karung').firstOrNull;
    if (sack != null) return '${(stockKg / sack.kgPerUnit).floor()} karung';
    final u = units.first.name == 'kg' ? 'kg' : units.first.name;
    return '${stockKg % 1 == 0 ? stockKg.toInt() : stockKg} $u';
  }

  final String id;
  final String name;
  final String brand;
  final String category;
  final String? barcode;
  final List<ProductUnit> units;
  final double stockKg;
  final double minStockKg;

  ProductUnit get mainUnit => units.first;

  /// Nama satuan dasar stok (satuan dengan isi 1, mis. kg atau pcs).
  String get baseUnitName =>
      units.where((u) => u.kgPerUnit == 1).firstOrNull?.name ??
      (units.first.name == 'karung' ? 'kg' : units.first.name);

  Product copyWith({double? stockKg, bool? stockKnown}) => Product(
    id: id,
    name: name,
    brand: brand,
    category: category,
    barcode: barcode,
    units: units,
    stockKg: stockKg ?? this.stockKg,
    minStockKg: minStockKg,
    imageUrl: imageUrl,
    imageAsset: imageAsset,
    stockKnown: stockKnown ?? this.stockKnown,
  );

  /// Salinan untuk nota yang disimpan di HP (nota berjalan dan nota ditahan).
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'brand': brand,
    'category': category,
    'barcode': barcode,
    'units': [for (final u in units) u.toJson()],
    'stock': stockKg,
    'min': minStockKg,
    'img': imageUrl,
    'known': stockKnown,
  };

  static Product fromJson(Map<String, dynamic> j) => Product(
    id: j['id'] as String,
    name: j['name'] as String? ?? 'Barang',
    brand: j['brand'] as String? ?? '',
    category: j['category'] as String? ?? 'Lainnya',
    barcode: j['barcode'] as String?,
    units: [
      for (final u in (j['units'] as List? ?? const []))
        if (u is Map<String, dynamic>) ProductUnit.fromJson(u),
    ],
    stockKg: (j['stock'] as num?)?.toDouble() ?? 0,
    minStockKg: (j['min'] as num?)?.toDouble() ?? 0,
    imageUrl: j['img'] as String?,
    stockKnown: j['known'] != false,
  );

  StockLevel get level {
    if (!stockKnown) return StockLevel.ok;
    if (stockKg <= 0) return StockLevel.empty;
    if (stockKg < minStockKg) return StockLevel.low;
    return StockLevel.ok;
  }

  /// "12 karung · 600 kg" atau "80 kg".
  String get stockLabel {
    if (!stockKnown) return 'Stok belum sinkron';
    final sack = units.where((u) => u.name == 'karung').firstOrNull;
    final kg = stockKg % 1 == 0 ? stockKg.toInt().toString() : stockKg.toString();
    if (sack == null) {
      return '$kg ${units.first.name == 'kg' ? 'kg' : units.first.name}';
    }
    final n = (stockKg / sack.kgPerUnit).floor();
    return '$n karung · $kg kg';
  }
}

enum StockLevel { ok, low, empty }

const categories = ['Semua', 'Kucing', 'Burung', 'Unggas', 'Ternak'];

const products = <Product>[
  Product(
    id: 'p1',
    name: 'Bekatul',
    brand: 'Lokal',
    category: 'Ternak',
    barcode: '8991001000011',
    units: [ProductUnit('kg', 6000, step: 0.5), ProductUnit('karung', 285000, kgPerUnit: 50)],
    stockKg: 220,
    minStockKg: 100,
    imageAsset: 'assets/demo/bekatul.webp',
  ),
  Product(
    id: 'p2',
    name: 'Whiskas Junior 450 g',
    brand: 'Whiskas',
    category: 'Kucing',
    barcode: '8991001000028',
    units: [ProductUnit('bungkus', 28000)],
    stockKg: 14,
    minStockKg: 5,
    imageAsset: 'assets/demo/whiskas.webp',
  ),
  Product(
    id: 'p3',
    name: 'Milet Merah',
    brand: 'Lokal',
    category: 'Burung',
    barcode: '8991002000017',
    units: [ProductUnit('kg', 16000, step: 0.5)],
    stockKg: 60,
    minStockKg: 20,
    imageAsset: 'assets/demo/milet-merah.webp',
  ),
  Product(
    id: 'p4',
    name: 'Milet Putih',
    brand: 'Lokal',
    category: 'Burung',
    barcode: '8991002000024',
    units: [ProductUnit('kg', 14000, step: 0.5)],
    stockKg: 85,
    minStockKg: 20,
    imageAsset: 'assets/demo/milet-putih.webp',
  ),
  Product(
    id: 'p5',
    name: 'Felibite 500 g',
    brand: 'Felibite',
    category: 'Kucing',
    barcode: '8991003000016',
    units: [ProductUnit('bungkus', 24000)],
    stockKg: 3,
    minStockKg: 5,
    imageAsset: 'assets/demo/felibite.webp',
  ),
  Product(
    id: 'p6',
    name: 'Jagung Giling',
    brand: 'Lokal',
    category: 'Unggas',
    barcode: null,
    units: [ProductUnit('kg', 6500, step: 0.5), ProductUnit('karung', 310000, kgPerUnit: 50)],
    stockKg: 0,
  ),
  Product(
    id: 'p7',
    name: 'Pakan Ayam Petelur',
    brand: 'Sinar Ternak',
    category: 'Unggas',
    barcode: '8991004000015',
    units: [ProductUnit('karung', 389000, kgPerUnit: 50), ProductUnit('kg', 8100, step: 0.5)],
    stockKg: 900,
  ),
  Product(
    id: 'p8',
    name: 'Konsentrat Sapi',
    brand: 'Tani Makmur',
    category: 'Ternak',
    barcode: '8991005000014',
    units: [ProductUnit('karung', 245000, kgPerUnit: 50), ProductUnit('kg', 5200, step: 0.5)],
    stockKg: 2100,
  ),
];

class Customer {
  const Customer(this.id, this.name, {this.phone, this.isMember = false, this.debt = 0});
  final String id;
  final String name;
  final String? phone;
  final bool isMember; // pelanggan langganan
  final int debt; // sisa piutang
}

/// Pembeli tanpa data pelanggan. Pelanggan, harga langganan, dan bon ditunda pemilik,
/// jadi semua nota memakai ini sampai `GET /customers` tersedia.
const walkIn = Customer('umum', 'Pelanggan umum');
