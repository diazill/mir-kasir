import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mirkasir/core/app_mode.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/core/design/widgets/mir_shell.dart';
import 'package:mirkasir/core/printing/printer.dart';
import 'package:mirkasir/core/routes/app_router.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/auth/auth_service.dart';
import 'package:mirkasir/data/auth/session.dart';
import 'package:mirkasir/data/auth/session_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/sales/sales.dart';
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_cubit.dart';
import 'package:mirkasir/data/warehouse/warehouse_service.dart';

import 'support/fake_printer.dart';

/// Demo + mencatat isi PATCH terakhir.
class _Recording extends DemoWarehouseService {
  _Recording() : super(delay: Duration.zero);
  Map<String, Object?>? changes;
  Map<String, Object?>? expected;

  @override
  Future<ProductEdit> updateProduct(int productId, Map<String, Object?> changes, Map<String, Object?> expected) {
    this.changes = changes;
    this.expected = expected;
    return super.updateProduct(productId, changes, expected);
  }
}

/// Akun tes dengan peran tetap (DemoAuthService.me selalu owner).
class _Auth implements AuthService {
  const _Auth(this.role);
  final String role;
  StaffUser get _user => StaffUser(id: 1, name: 'Rina Nur', role: role);

  @override
  Future<Session> login({required String login, required String password, String? deviceCode}) async =>
      Session(token: 'demo', user: _user);

  @override
  Future<StaffUser> me() async => _user;

  @override
  Future<void> logout() async {}
}

class _Offline extends DemoWarehouseService {
  _Offline() : super(delay: Duration.zero);
  @override
  Future<ProductEdit> fetchEdit(int productId) async =>
      throw const ApiException('TIDAK_ADA_KONEKSI', 'Tidak ada koneksi internet.');
}

/// Data demo: id 1 = Bekatul, harga dasar Rp 6.000/kg, satuan Kg (dasar) dan Karung (isi 50).
Future<(GoRouter, WarehouseCubit)> _pump(
  WidgetTester tester,
  String path, {
  required DemoWarehouseService service,
  String role = 'gudang',
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3; // 360 x 780 dp
  addTearDown(tester.view.reset);
  appMode.value = MirAppMode.gudang;
  addTearDown(() => appMode.value = MirAppMode.kasir);

  final router = AppRouter.create();
  addTearDown(router.dispose);
  final warehouse = WarehouseCubit(service);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => SessionCubit(
            auth: _Auth(role),
            store: MemorySessionStore(
              session: Session(
                token: 'demo',
                user: StaffUser(id: 1, name: 'Rina Nur', role: role),
              ),
            ),
            api: MirApi(),
          )..restore(),
        ),
        BlocProvider(create: (_) => CatalogCubit(const MockCatalogSource())),
        BlocProvider.value(value: warehouse),
        BlocProvider(create: (_) => SalesCubit(const EmptySalesService())),
        BlocProvider(create: (_) => UpdateCubit(const NoUpdateService(), const ChannelAppPlatform())),
        BlocProvider(create: (_) => PrinterCubit(FakePrinterPort(), MemoryPrinterStore())),
      ],
      child: MaterialApp.router(theme: MirTheme.light, routerConfig: router),
    ),
  );
  router.go(path);
  await _settle(tester);
  return (router, warehouse);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _field(String label) => find.widgetWithText(TextField, label);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

/// Server palsu untuk memeriksa bentuk request ApiWarehouseService.
class _Server implements HttpClientAdapter {
  _Server(this.handler);
  final ResponseBody Function(RequestOptions o, String body) handler;
  final requests = <(RequestOptions, String)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? _) async {
    final bytes = <int>[];
    if (body != null) {
      await for (final c in body) {
        bytes.addAll(c);
      }
    }
    final text = utf8.decode(bytes);
    requests.add((o, text));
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

const _editJson = {
  'id': 64,
  'title': 'Takari 250gr',
  'blurb': null,
  'price': 11000,
  'weight_gram': 250,
  'min_stock': null,
  'current_stock': '0.000',
  'is_active': false,
  'is_best_product': false,
  'category': {'id': 6, 'name': 'Ikan'},
  'brand': {'id': 28, 'name': 'Takari'},
  'units': [
    {
      'product_unit_id': 101,
      'unit_name': 'Bungkus',
      'conversion_qty': '1.000',
      'base_unit_name': 'Bungkus',
      'barcode': null,
      'allow_decimal_qty': false,
      'is_sellable': true,
      'price': 11000,
      'price_tiers': [
        {'price_type': 'grosir', 'min_qty': '5.000', 'price': 10500},
      ],
      'stock_base_qty': '0.000',
    },
  ],
  'images': [],
  'updated_at': '2026-12-01T12:00:00+00:00',
};

void main() {
  testWidgets('ubah harga dasar: kirim hanya kolom berubah + expected; data lokal ikut', (tester) async {
    final svc = _Recording();
    final (_, wh) = await _pump(tester, '/barang/1/ubah', service: svc);
    wh.load(); // daftar lokal (kasir/gudang di HP yang sama)
    await _settle(tester);
    expect(find.text('Bekatul'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(_field('Harga dasar per kg'), '6500');
    await _settle(tester);
    expect(find.text('6.500'), findsOneWidget); // titik ribuan saat mengetik
    await _tap(tester, find.text('Simpan perubahan'));

    expect(svc.changes, {'price': 6500});
    expect(svc.expected, {'price': 6000});
    expect(find.text('Data barang tersimpan'), findsOneWidget);
    expect(wh.state.byId(1)!.price, 6500);
    expect(find.text('Belum ada perubahan'), findsOneWidget);
  });

  testWidgets('harga berubah > 30% minta konfirmasi; Batal = tidak dikirim', (tester) async {
    final svc = _Recording();
    await _pump(tester, '/barang/1/ubah', service: svc);
    await tester.enterText(_field('Harga dasar per kg'), '60000');
    await _settle(tester);
    await _tap(tester, find.text('Simpan perubahan'));
    expect(find.text('Harga berubah banyak'), findsOneWidget);
    expect(find.textContaining('dari Rp 6.000 ke Rp 60.000'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await _settle(tester);
    expect(svc.updateCalls, 0);
  });

  testWidgets('409: nilai terbaru tampil, kolom dimuat ulang, tidak dikirim ulang otomatis', (tester) async {
    final svc = _Recording();
    await _pump(tester, '/barang/1/ubah', service: svc);
    // Owner mengubah harga di dashboard setelah form dibuka.
    svc.changeOnServer(1, price: 7000);
    await tester.enterText(_field('Harga dasar per kg'), '6500');
    await tester.enterText(_field('Berat'), '1200');
    await _settle(tester);
    await _tap(tester, find.text('Simpan perubahan'));

    expect(svc.updateCalls, 1);
    expect(find.textContaining('Harga dasar sudah diubah orang lain menjadi Rp 7.000'), findsOneWidget);
    // Kolom yang bentrok diganti nilai server; isian lain milik staf tetap.
    expect(find.text('7.000'), findsOneWidget);
    expect(find.text('1200'), findsOneWidget);
    await _settle(tester);
    expect(svc.updateCalls, 1);

    // Staf memutuskan lagi: simpan → expected memakai harga terbaru.
    await _tap(tester, find.text('Simpan perubahan'));
    expect(svc.updateCalls, 2);
    expect(svc.expected, {'weight_gram': 1000});
    expect(find.text('Data barang tersimpan'), findsOneWidget);
  });

  testWidgets('tombol aktif hanya untuk owner/admin', (tester) async {
    await _pump(tester, '/barang/1/ubah', service: DemoWarehouseService(delay: Duration.zero));
    // Gudang: hanya saklar "Barang unggulan".
    expect(find.byType(Switch), findsOneWidget);
    expect(find.textContaining('owner yang mengaktifkan'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await _pump(
      tester,
      '/barang/1/ubah',
      service: DemoWarehouseService(delay: Duration.zero),
      role: 'owner',
    );
    expect(find.byType(Switch), findsNWidgets(2));
  });

  testWidgets('harga per satuan: tambah harga khusus Karung → label "harga khusus"', (tester) async {
    await _pump(tester, '/barang/1/ubah', service: DemoWarehouseService(delay: Duration.zero));
    await tester.scrollUntilVisible(find.textContaining('dasar × 50'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('dasar × 50'), findsOneWidget); // Rp 300.000 dari harga dasar
    await _tap(tester, find.bySemanticsLabel('Atur harga Karung'));
    expect(find.text('Harga Karung'), findsOneWidget);
    await _tap(tester, find.text('Tambah harga'));
    await tester.enterText(_field('Harga per karung'), '290000');
    await _settle(tester);
    await _tap(tester, find.text('Simpan harga Karung'));
    expect(find.text('Harga Karung tersimpan'), findsOneWidget);
    expect(find.textContaining('(harga khusus)'), findsOneWidget);
    expect(find.textContaining('Eceran · mulai 1 karung · Rp 290.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline: pesan butuh internet, bukan form kosong', (tester) async {
    await _pump(tester, '/barang/1/ubah', service: _Offline());
    expect(find.text('Butuh koneksi internet'), findsOneWidget);
    expect(find.text('Butuh koneksi internet untuk mengubah data barang.'), findsOneWidget);
    expect(find.text('Simpan perubahan'), findsNothing);
  });

  testWidgets('daftar: barang nonaktif perlu dicek → saring → buka Ubah barang', (tester) async {
    final svc = DemoWarehouseService(delay: Duration.zero);
    await tester.runAsync(() => svc.updateProduct(1, {'is_active': false}, const {}));
    final (router, _) = await _pump(tester, '/stock', service: svc);
    expect(find.text('1 barang nonaktif perlu dicek'), findsOneWidget);
    await _tap(tester, find.text('1 barang nonaktif perlu dicek'));
    await tester.scrollUntilVisible(find.text('Nonaktif').last, 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Bekatul'), findsOneWidget);
    expect(find.text('Jagung Giling'), findsNothing);
    await _tap(tester, find.text('Bekatul'));
    await _tap(tester, find.text('Ubah data & harga'));
    expect(router.state.uri.path, '/barang/1/ubah');
    expect(tester.takeException(), isNull);
  });

  group('ApiWarehouseService', () {
    test('PATCH mengirim perubahan + expected; 409 jadi ProductConflictException', () async {
      var conflict = false;
      final s = _Server(
        (o, body) => conflict
            ? _json({
                'code': 'DATA_SUDAH_BERUBAH',
                'message': 'Data barang sudah diubah orang lain.',
                'details': {'price': 11500},
              }, 409)
            : _json({'data': _editJson}),
      );
      final api = MirApi(dio: Dio(BaseOptions(baseUrl: 'https://x.test/api/v1'))..httpClientAdapter = s);
      final svc = ApiWarehouseService(api);

      final r = await svc.updateProduct(64, {'price': 12000}, {'price': 11000});
      expect(s.requests.last.$1.method, 'PATCH');
      expect(s.requests.last.$1.path, '/products/64');
      expect(jsonDecode(s.requests.last.$2), {
        'price': 12000,
        'expected': {'price': 11000},
      });
      expect(r.units.single.tiers.single.type, PriceType.grosir);
      expect(r.isActive, isFalse);

      conflict = true;
      await expectLater(
        svc.updateProduct(64, {'price': 12000}, {'price': 11000}),
        throwsA(isA<ProductConflictException>().having((e) => e.current, 'current', {'price': 11500})),
      );
    });

    test('PUT harga satuan mengganti seluruh daftar; 422 membawa pesan per kolom', () async {
      var invalid = false;
      final s = _Server(
        (o, body) => invalid
            ? _json({
                'code': 'VALIDASI_GAGAL',
                'message': 'Data tidak valid.',
                'errors': {
                  'prices': ['Jenis harga + mulai jumlah tidak boleh sama.'],
                },
              }, 422)
            : _json({'data': (_editJson['units']! as List).first}),
      );
      final svc = ApiWarehouseService(
        MirApi(dio: Dio(BaseOptions(baseUrl: 'https://x.test/api/v1'))..httpClientAdapter = s),
      );
      await svc.setUnitPrices(101, const [PriceTier(type: PriceType.eceran, minQty: 1, price: 430000)]);
      expect(s.requests.last.$1.method, 'PUT');
      expect(s.requests.last.$1.path, '/product-units/101/prices');
      expect(jsonDecode(s.requests.last.$2), {
        'prices': [
          {'price_type': 'eceran', 'min_qty': 1.0, 'price': 430000},
        ],
      });

      invalid = true;
      await expectLater(
        svc.setUnitPrices(101, const []),
        throwsA(
          isA<ApiException>().having(
            (e) => e.fieldError('prices'),
            'fieldError',
            'Jenis harga + mulai jumlah tidak boleh sama.',
          ),
        ),
      );
    });
  });
}
