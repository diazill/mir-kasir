import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/mock/cart_controller.dart';
import 'package:mirkasir/data/mock/mock_data.dart';
import 'package:mirkasir/data/sales/pos_service.dart';
import 'package:mirkasir/data/sales/receipt_print.dart';
import 'package:mirkasir/data/sales/sales.dart';
import 'package:mirkasir/data/sales/store_info.dart';

class _Server implements HttpClientAdapter {
  _Server(this.handler);
  final ResponseBody Function(RequestOptions o) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? _) async {
    if (body != null) await body.drain<void>();
    requests.add(o);
    return handler(o);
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

const _kg = ProductUnit('Kg', 6000, id: 11, allowDecimal: true);
const _sack = ProductUnit('Karung', 285000, kgPerUnit: 50, id: 12);

/// Stok 120 kg = 2 karung + 20 kg.
const _bekatul = Product(
  id: 'p1',
  name: 'Bekatul',
  brand: '',
  category: 'Ternak',
  barcode: null,
  units: [_kg, _sack],
  stockKg: 120,
);
const _jagung = Product(
  id: 'p2',
  name: 'Jagung',
  brand: '',
  category: 'Ternak',
  barcode: null,
  units: [_kg],
  stockKg: 500,
);

Map<String, dynamic> _detail() => {
  'data': {
    'id': 91,
    'invoice_no': 'K01-20261210-0007',
    'status': 'paid',
    'total_amount': 222000,
    'payment_method': 'tunai',
    'paid_amount': 250000,
    'cashier_name': 'Sari',
    'occurred_at': '2026-12-10T07:05:00+00:00',
    'items': [
      {'title': 'Bekatul', 'unit_name': 'Kg', 'qty': '37.500', 'price': 6000, 'subtotal': 225000},
    ],
  },
};

void main() {
  final cart = CartController.instance;

  setUp(() {
    CartController.localReceipts = true;
    cart.clearAll();
  });

  group('stok', () {
    test('menambah melebihi stok ditolak dengan pesan, nota tidak berubah', () {
      expect(cart.add(_bekatul, _sack, 2), isNull);
      // 2 karung = 100 kg; tambah 1 karung lagi = 150 kg > 120 kg.
      final problem = cart.add(_bekatul, _sack, 1);
      expect(problem, contains('Stok Bekatul tinggal'));
      expect(cart.lines.single.qty, 2);

      // Satuan lain ikut dihitung: 20 kg masih boleh, 20,5 kg tidak.
      expect(cart.add(_bekatul, _kg, 20.5), contains('100 Kg sudah ada di nota'));
      expect(cart.add(_bekatul, _kg, 20), isNull);
      expect(cart.lines, hasLength(2));
    });

    test('ketik jumlah: naik dibatasi stok, turun selalu boleh', () {
      cart.add(_bekatul, _kg, 1);
      final line = cart.lines.single;
      expect(cart.setQty(line, 37.5), isNull);
      expect(line.qty, 37.5);
      expect(cart.setQty(line, 121), isNotNull);
      expect(line.qty, 37.5);
      expect(cart.setQty(line, 10), isNull);
      expect(line.qty, 10);
    });

    test('stok belum diketahui (katalog publik) tidak dibatasi', () {
      final p = _bekatul.copyWith(stockKg: 0, stockKnown: false);
      expect(cart.add(p, _kg, 999), isNull);
    });

    test('STOK_TIDAK_CUKUP dari server: barang ditandai dengan stok server', () {
      cart.add(_bekatul, _kg, 50);
      expect(cart.hasOverStock, isFalse);
      final hit = cart.applyServerStock(
        const ApiException(
          'STOK_TIDAK_CUKUP',
          'Stok Bekatul tidak cukup.',
          details: {'product_id': 1, 'available': '30.000', 'requested': '50'},
        ),
      );
      expect(hit, isTrue);
      expect(cart.overStock(cart.lines.single), isTrue);
      expect(cart.lines.single.product.stockKg, 30);
    });

    test('katalog dimuat ulang: stok di nota ikut data baru, satuan tetap', () {
      cart.add(_bekatul, _sack, 1);
      cart.refreshProducts([_bekatul.copyWith(stockKg: 20)]);
      expect(cart.lines.single.product.stockKg, 20);
      expect(cart.lines.single.unit.id, 12);
      expect(cart.hasOverStock, isTrue);
    });
  });

  group('nota ditahan', () {
    test('tahan nota A, layani B, lanjutkan A: B otomatis ditahan', () {
      cart.add(_bekatul, _kg, 5);
      expect(cart.hold(label: 'Pak Budi'), 'Pak Budi');
      expect(cart.isEmpty, isTrue);
      expect(cart.held.single.label, 'Pak Budi');

      cart.add(_jagung, _kg, 3);
      final a = cart.held.single;
      expect(cart.resume(a), 'Pelanggan 1');
      expect(cart.activeLabel, 'Pak Budi');
      expect(cart.lines.single.product.name, 'Bekatul');
      expect(cart.held.single.label, 'Pelanggan 1');
      expect(cart.held.single.lines.single.product.name, 'Jagung');
    });

    test('nama otomatis memakai nomor yang belum dipakai', () {
      cart.add(_bekatul, _kg, 1);
      cart.hold();
      cart.add(_jagung, _kg, 1);
      cart.hold();
      expect([for (final h in cart.held) h.label], ['Pelanggan 1', 'Pelanggan 2']);
      cart.discardHeld(cart.held.first);
      cart.add(_jagung, _kg, 1);
      expect(cart.hold(), 'Pelanggan 1');
    });

    test('nota yang ditahan setelah sinyal putus memakai kunci anti-dobel yang sama', () async {
      CartController.localReceipts = false;
      var fail = true;
      final keys = <String?>[];
      final s = _Server((o) {
        keys.add(o.headers['Idempotency-Key'] as String?);
        if (fail) throw DioException.connectionError(requestOptions: o, reason: 'offline');
        return _json(_detail(), 200);
      });
      cart.pos = ApiPosService(_api(s));
      addTearDown(() {
        cart.pos = null;
        CartController.localReceipts = true;
      });

      cart.add(_bekatul, _kg, 2);
      await expectLater(cart.submit(paid: 20000), throwsA(isA<ApiException>()));
      cart.hold(label: 'A');
      cart.add(_jagung, _kg, 1);
      cart.resume(cart.held.firstWhere((h) => h.label == 'A'));
      fail = false;
      await cart.submit(paid: 20000);
      expect(keys[0], isNotNull);
      expect(keys[1], keys[0]);
    });
  });

  test('nota berjalan dan nota ditahan tersimpan di HP dan kembali setelah aplikasi dibuka lagi', () async {
    final store = MemoryCartStore();
    await cart.attachStore(store);
    cart.add(_bekatul, _sack, 1);
    cart.lines.single.note = 'antar ke mobil';
    cart.hold(label: 'Bu Ani');
    cart.add(_jagung, _kg, 12.5);
    final saved = store.data!;

    // "Aplikasi ditutup": isi memori hilang, lalu dibuka lagi dari penyimpanan.
    cart.clearAll();
    await cart.attachStore(MemoryCartStore()..data = saved);

    expect(cart.lines.single.product.name, 'Jagung');
    expect(cart.lines.single.qty, 12.5);
    expect(cart.held.single.label, 'Bu Ani');
    final l = cart.held.single.lines.single;
    expect((l.product.name, l.unit.name, l.unit.id, l.qty, l.note), ('Bekatul', 'Karung', 12, 1.0, 'antar ke mobil'));

    // Data rusak tidak membuat aplikasi gagal dibuka.
    cart.clearAll();
    await cart.attachStore(MemoryCartStore()..data = '{rusak');
    expect(cart.isEmpty, isTrue);
    await cart.attachStore(MemoryCartStore());
  });

  group('mode latihan', () {
    test('nota asli disisihkan; transaksi latihan tidak ke server; matikan → nota asli kembali', () async {
      CartController.localReceipts = false;
      final s = _Server((o) => _json(_detail(), 201));
      final store = MemoryCartStore();
      await cart.attachStore(store);
      cart.pos = ApiPosService(_api(s));
      addTearDown(() {
        cart.pos = null;
        CartController.localReceipts = true;
        cart.stopTraining();
      });

      cart.add(_bekatul, _kg, 3);
      cart.hold(label: 'Pak Budi');
      cart.add(_jagung, _kg, 2);
      final saved = store.data;

      cart.startTraining();
      expect(cart.training, isTrue);
      expect(cart.isEmpty, isTrue);
      expect(cart.held, isEmpty);

      cart.add(_bekatul, _sack, 1);
      // Batas stok tetap berlaku di latihan.
      expect(cart.add(_bekatul, _sack, 5), isNotNull);
      final r = await cart.submit(paid: 300000);
      expect(s.requests, isEmpty);
      expect(r.training, isTrue);
      expect(r.number, 'LATIHAN-0001');
      expect(r.total, 285000);
      expect(r.change, 15000);
      // Penyimpanan HP tidak tersentuh selama latihan.
      expect(store.data, saved);

      cart.add(_jagung, _kg, 1);
      cart.stopTraining();
      expect(cart.training, isFalse);
      expect(cart.lines.single.product.name, 'Jagung');
      expect(cart.lines.single.qty, 2);
      expect(cart.held.single.label, 'Pak Budi');
      expect(cart.lastReceipt, isNull);
      await cart.attachStore(MemoryCartStore());
    });

    test('struk latihan dicetak dengan tanda LATIHAN', () {
      final r = Receipt(
        number: 'LATIHAN-0001',
        time: DateTime(2026, 12, 11, 9),
        customer: walkIn,
        method: PayMethod.tunai,
        lines: const [ReceiptLine('Bekatul', '1 Karung', 285000, price: 285000)],
        total: 285000,
        paid: 300000,
        training: true,
      );
      final text = latin1.decode(receiptBytes(r, store: const StoreInfo()), allowInvalid: true);
      expect(text, contains('*** LATIHAN ***'));
      expect(text, contains('BUKAN BUKTI PEMBAYARAN'));
      expect(text, contains('LATIHAN-0001'));
    });
  });

  group('struk', () {
    test('detail nota dari server untuk cetak ulang', () async {
      final s = _Server((o) => _json(_detail()));
      final r = await ApiSalesService(_api(s)).fetchReceipt(91);
      expect(s.requests.single.path, '/pos/transactions/91');
      expect(r.number, 'K01-20261210-0007');
      expect(r.cashier, 'Sari');
      expect(r.change, 28000);
      expect(r.lines.single.qty, '37,5 Kg');
    });

    test('struk cetak: kepala toko, barang, total; cetak ulang ditandai SALINAN', () {
      final r = receiptFromJson(_detail()['data'] as Map<String, dynamic>);
      const store = StoreInfo(name: 'MIR Pakan Ternak', address: 'Jl. Contoh 1, Salatiga', phone: '0812');
      final first = latin1.decode(receiptBytes(r, store: store), allowInvalid: true);
      expect(first, contains('MIR Pakan Ternak'));
      expect(first, contains('Jl. Contoh 1, Salatiga'));
      expect(first, contains('K01-20261210-0007'));
      expect(first, contains('37,5 Kg x 6.000'));
      expect(first, contains('Rp 222.000'));
      expect(first, contains('Kembalian'));
      expect(first, isNot(contains('SALINAN')));

      final copy = latin1.decode(receiptBytes(r, store: store, copy: true), allowInvalid: true);
      expect(copy, contains('SALINAN'));

      // Setiap baris teks muat di kertas 80 mm (48 huruf).
      for (final line in first.split('\n')) {
        final text = line.replaceAll(RegExp(r'[\x00-\x1F]'), '');
        expect(text.length, lessThanOrEqualTo(48 + 6), reason: line);
      }
    });
  });
}
