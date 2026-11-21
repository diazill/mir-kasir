// DATA CONTOH untuk tampilan. Hapus setelah API Laravel tersambung.
// Harga di sini hanya untuk pratinjau; total final selalu dari server (PRD §2).

class ProductUnit {
  const ProductUnit(this.name, this.price, {this.kgPerUnit = 1, this.step = 1});
  final String name; // 'karung' atau 'kg'
  final int price; // harga jual per satuan (bukan harga beli)
  final double kgPerUnit;
  final double step; // langkah tambah/kurang jumlah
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

const walkIn = Customer('umum', 'Pelanggan umum');

const customers = <Customer>[
  Customer('c1', 'Pak Darmo (Peternak Ayam)', phone: '0812-3344-5566', isMember: true, debt: 1250000),
  Customer('c2', 'Bu Sri Wahyuni', phone: '0813-2211-7788', isMember: true),
  Customer('c3', 'UD Makmur Sentosa', phone: '0857-1100-2299', isMember: true, debt: 4300000),
  Customer('c4', 'Mas Agus', phone: '0896-5544-1122'),
];

enum OrderStatus { baru, diproses, siap, selesai }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.baru => 'Baru',
    OrderStatus.diproses => 'Diproses',
    OrderStatus.siap => 'Siap',
    OrderStatus.selesai => 'Selesai',
  };
}

class OnlineOrder {
  OnlineOrder(this.id, this.customer, this.items, this.total, this.status, this.time, {this.delivery = false});
  final String id;
  final String customer;
  final List<String> items;
  final int total;
  OrderStatus status;
  final DateTime time;
  final bool delivery;
}

DateTime _today(int h, int m) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, h, m);
}

final orders = <OnlineOrder>[
  OnlineOrder(
    'ON-1048',
    'Bu Sri Wahyuni',
    ['2 karung Pakan Ayam Petelur Layer', '1 Vitamin Ternak Serbuk'],
    805500,
    OrderStatus.baru,
    _today(9, 42),
  ),
  OnlineOrder(
    'ON-1047',
    'Pak Hendra',
    ['4 karung Konsentrat Sapi Penggemukan'],
    980000,
    OrderStatus.baru,
    _today(9, 15),
    delivery: true,
  ),
  OnlineOrder(
    'ON-1045',
    'Ibu Ratna',
    ['1 karung Pakan Lele Apung 3 mm', '10 kg Dedak Padi Super'],
    388000,
    OrderStatus.diproses,
    _today(8, 30),
  ),
  OnlineOrder(
    'ON-1043',
    'UD Makmur Sentosa',
    ['10 karung Jagung Giling Halus'],
    3100000,
    OrderStatus.siap,
    _today(7, 55),
    delivery: true,
  ),
  OnlineOrder('ON-1040', 'Mas Agus', ['2 karung Dedak Padi Super'], 330000, OrderStatus.selesai, _today(7, 10)),
];

class SaleRecord {
  const SaleRecord(this.number, this.time, this.customer, this.method, this.total, this.lines, {this.unpaid = 0});
  final String number;
  final DateTime time;
  final String customer;
  final String method;
  final int total;
  final int unpaid;
  final List<(String name, String qty, int subtotal)> lines;
}

final sales = <SaleRecord>[
  SaleRecord('TRX-0024', _today(10, 12), 'Pelanggan umum', 'Tunai', 824000, [
    ('Pakan Ayam Pedaging Starter', '2 karung', 824000),
  ]),
  SaleRecord('TRX-0023', _today(9, 58), 'Pak Darmo (Peternak Ayam)', 'Bon', 1167000, [
    ('Pakan Ayam Petelur Layer', '3 karung', 1167000),
  ], unpaid: 1167000),
  SaleRecord('TRX-0022', _today(9, 31), 'Bu Sri Wahyuni', 'QRIS', 403000, [
    ('Konsentrat Sapi Penggemukan', '1 karung', 245000),
    ('Dedak Padi Super', '20 kg', 72000),
    ('Vitamin Ternak Serbuk 250 g', '3 pcs', 82500),
  ]),
  SaleRecord('TRX-0021', _today(8, 47), 'Pelanggan umum', 'Transfer', 352000, [
    ('Pakan Lele Apung 3 mm', '1 karung', 352000),
  ]),
  SaleRecord('TRX-0020', _today(8, 5), 'Mas Agus', 'Tunai', 130000, [('Jagung Giling Halus', '20 kg', 130000)]),
];
