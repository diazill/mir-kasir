import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/mock/cart_controller.dart';
import 'package:mirkasir/data/mock/mock_data.dart';
import 'package:mirkasir/data/sales/pos_service.dart';

/// Server palsu: mencatat request dan menjawab sesuai [handler].
class _Server implements HttpClientAdapter {
  _Server(this.handler);
  final ResponseBody Function(RequestOptions o, String body) handler;
  final requests = <(RequestOptions, Map<String, dynamic>)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? _) async {
    final bytes = <int>[];
    if (body != null) {
      await for (final c in body) {
        bytes.addAll(c);
      }
    }
    final text = utf8.decode(bytes);
    requests.add((o, text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>));
    return handler(o, text);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

MirApi _api(_Server s) => MirApi(dio: Dio(BaseOptions(baseUrl: 'https://x.test/api/v1'))..httpClientAdapter = s)
  ..token = '1|abc'
  ..deviceCode = 'K01';

/// Jawaban server untuk nota tunai Rp 52.000, bayar Rp 60.000.
Map<String, dynamic> _sale() => {
  'data': {
    'id': 91,
    'invoice_no': 'INV-20261207-0001',
    'status': 'paid',
    'total_amount': 52000,
    'payment_method': 'tunai',
    'paid_amount': 60000,
    'change_amount': 8000,
    'occurred_at': '2026-12-07T03:15:00+00:00',
    'items': [
      {'title': 'Bekatul Super', 'unit_name': 'Kg', 'qty': '2.000', 'price': 6000, 'subtotal': 12000},
      {'title': 'Jagung Giling', 'unit_name': 'Karung', 'qty': '1.000', 'price': 40000, 'subtotal': 40000},
    ],
  },
};

const _kg = ProductUnit('Kg', 6000, id: 11);
const _sack = ProductUnit('Karung', 39000, kgPerUnit: 50, id: 12);
const _bekatul = Product(
  id: 'p1',
  name: 'Bekatul Super',
  brand: '',
  category: '',
  barcode: null,
  units: [_kg],
  stockKg: 80,
);
const _jagung = Product(
  id: 'p2',
  name: 'Jagung Giling',
  brand: '',
  category: '',
  barcode: null,
  units: [_sack],
  stockKg: 500,
);

void main() {
  final cart = CartController.instance;

  setUp(() {
    CartController.localReceipts = false;
    cart
      ..clear()
      ..lastReceipt = null;
  });
  tearDown(() {
    CartController.localReceipts = true;
    cart
      ..pos = null
      ..clear();
  });

  test('nota tunai: kirim satuan + jumlah + uang diterima, struk dari angka server', () async {
    final s = _Server((o, _) => _json(_sale(), 201));
    cart
      ..pos = ApiPosService(_api(s))
      ..add(_bekatul, _kg, 2)
      ..add(_jagung, _sack, 1);
    cart.lines.first.note = 'bungkus dobel';

    final r = await cart.submit(paid: 60000);

    final (o, body) = s.requests.single;
    expect(o.method, 'POST');
    expect(o.path, '/pos/transactions');
    expect(o.headers['Idempotency-Key'], matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(o.headers['X-Device-Code'], 'K01');
    expect(body, {
      'items': [
        {'product_unit_id': 11, 'qty': 2.0},
        {'product_unit_id': 12, 'qty': 1.0},
      ],
      'payment_method': 'tunai',
      'paid_amount': 60000,
      'notes': 'Bekatul Super: bungkus dobel',
    });
    // Harga tidak pernah dikirim.
    expect(jsonEncode(body), isNot(contains('price')));

    // Total resmi server (52.000), bukan pratinjau HP (51.000).
    expect(r.number, 'INV-20261207-0001');
    expect(r.total, 52000);
    expect(r.paid, 60000);
    expect(r.change, 8000);
    expect(
      [for (final l in r.lines) (l.name, l.qty, l.subtotal, l.price)],
      [('Bekatul Super', '2 Kg', 12000, 6000), ('Jagung Giling', '1 Karung', 40000, 40000)],
    );
    expect(cart.isEmpty, isTrue);
    expect(cart.lastReceipt, same(r));
  });

  test('sinyal putus: nota tetap, simpan lagi memakai kunci yang sama (tidak dobel)', () async {
    var fail = true;
    final s = _Server((o, _) {
      if (fail) throw DioException.connectionError(requestOptions: o, reason: 'offline');
      return _json(_sale(), 200);
    });
    cart
      ..pos = ApiPosService(_api(s))
      ..add(_bekatul, _kg, 2);

    await expectLater(
      cart.submit(paid: 60000),
      throwsA(isA<ApiException>().having((e) => e.isNetwork, 'jaringan', isTrue)),
    );
    expect(cart.isEmpty, isFalse);

    fail = false;
    await cart.submit(paid: 60000);
    expect(s.requests, hasLength(2));
    expect(s.requests[0].$1.headers['Idempotency-Key'], s.requests[1].$1.headers['Idempotency-Key']);

    // Nota berikutnya memakai kunci baru.
    cart.add(_bekatul, _kg, 1);
    await cart.submit(paid: 60000);
    expect(s.requests[2].$1.headers['Idempotency-Key'], isNot(s.requests[1].$1.headers['Idempotency-Key']));
  });

  test('stok tidak cukup: pesan server tampil apa adanya, nota tetap', () async {
    final s = _Server(
      (o, _) => _json({'code': 'STOK_TIDAK_CUKUP', 'message': 'Stok Jagung Giling tidak cukup. Sisa 0,5 karung.'}, 422),
    );
    cart
      ..pos = ApiPosService(_api(s))
      ..add(_jagung, _sack, 1);
    await expectLater(
      cart.submit(paid: 60000),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'STOK_TIDAK_CUKUP')),
    );
    expect(cart.lines, hasLength(1));
  });

  test('barang dari katalog publik (tanpa nomor satuan) → tidak dikirim, diberi arahan', () async {
    final s = _Server((o, _) => _json(_sale(), 201));
    cart
      ..pos = ApiPosService(_api(s))
      ..add(
        const Product(
          id: '5',
          name: 'Pelet Lele',
          brand: '',
          category: '',
          barcode: null,
          units: [ProductUnit('pcs', 5000)],
          stockKg: 0,
          stockKnown: false,
        ),
        const ProductUnit('pcs', 5000),
        1,
      );
    await expectLater(
      cart.submit(paid: 10000),
      throwsA(isA<ApiException>().having((e) => e.message, 'm', contains('Pelet Lele'))),
    );
    expect(s.requests, isEmpty);
  });

  test('daftar Jual dari /sync/catalog: hanya barang aktif & satuan jual, harga pratinjau, stok asli', () {
    final list = productsFromSyncJson({
      'products': [
        {
          'id': 1,
          'title': 'Bekatul  Super',
          'price': 6000,
          'current_stock': '80.000',
          'min_stock': '20.000',
          'is_active': true,
        },
        {'id': 2, 'title': 'Barang Lama', 'price': 1000, 'current_stock': 5, 'is_active': false},
        {'id': 3, 'title': 'Dihapus', 'price': 1000, 'current_stock': 5, 'is_deleted': true},
      ],
      'product_units': [
        {
          'id': 12,
          'product_id': 1,
          'unit_name': 'Karung',
          'conversion_qty': '50.000',
          'is_base': false,
          'barcode': '899',
        },
        {
          'id': 11,
          'product_id': 1,
          'unit_name': 'Kg',
          'conversion_qty': '1.000',
          'is_base': true,
          'allow_decimal_qty': true,
        },
        {'id': 13, 'product_id': 1, 'unit_name': 'Ton', 'conversion_qty': '1000', 'is_sellable': false},
        {'id': 21, 'product_id': 2, 'unit_name': 'Pcs', 'conversion_qty': 1, 'is_base': true},
      ],
      'prices': [
        {'product_unit_id': 12, 'price_type': 'eceran', 'min_qty': '1.000', 'price': 285000},
        {'product_unit_id': 12, 'price_type': 'eceran', 'min_qty': '5.000', 'price': 280000},
        {'product_unit_id': 11, 'price_type': 'grosir', 'min_qty': '1.000', 'price': 5500},
      ],
    });
    expect(list, hasLength(1));
    final p = list.single;
    expect(p.name, 'Bekatul Super');
    expect(p.stockKg, 80);
    expect(p.stockKnown, isTrue);
    expect(p.barcode, '899');
    expect([for (final u in p.units) (u.name, u.id, u.price)], [('Kg', 11, 6000), ('Karung', 12, 285000)]);
    expect(p.units.first.allowDecimal, isTrue);
    expect(p.units.last.kgPerUnit, 50);
  });
}
