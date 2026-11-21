import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/design/widgets/mir_widgets.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/catalog/catalog_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/mock/mock_data.dart';
import 'package:mirkasir/presentation/screens/sell/sell_screen.dart';

/// Server palsu: mengembalikan halaman JSON sesuai `?page=`.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions) handler;
  final calls = <Uri>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<List<int>>? _, Future<void>? _) {
    calls.add(o.uri);
    return handler(o);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body, [int status = 200]) => ResponseBody.fromString(
  body,
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

MirApi _api(_FakeAdapter a) => MirApi(dio: Dio(BaseOptions(baseUrl: 'https://x.test/api/v1'))..httpClientAdapter = a);

// Contoh asli dari https://www.mirpakanternak.store/api/v1/products (19 Nov 2026).
const _bolt = '''{"id":8,"title":"BOLT Adult Cat Food Salmon Flavor 800gr","blurb":"","price":19000,
"weight_gram":800,"stock_status":"habis","is_best_product":true,"category":{"id":2,"name":"Kucing"},
"brand":{"id":3,"name":"BOLT"},"image":null,"images":[]}''';

void main() {
  skeletonTests();

  group('productFromPublicJson', () {
    test('memetakan produk API ke model aplikasi', () {
      final p = productFromPublicJson({
        'id': 12,
        'title': '  Beauty Premium  Cat Food 800gr ',
        'price': 28000,
        'category': {'id': 2, 'name': 'Kucing'},
        'brand': {'id': 5, 'name': 'Beauty'},
        'image': 'https://cdn.test/beauty.webp',
        'stock_status': 'habis',
      })!;
      expect(p.id, '12');
      expect(p.name, 'Beauty Premium Cat Food 800gr');
      expect(p.brand, 'Beauty');
      expect(p.category, 'Kucing');
      expect(p.mainUnit.price, 28000);
      expect(p.imageUrl, 'https://cdn.test/beauty.webp');
      // Stok publik bukan stok asli: tidak boleh memblokir jual.
      expect(p.stockKnown, isFalse);
      expect(p.level, StockLevel.ok);
      expect(p.stockShort, 'stok belum sinkron');
    });

    test('kategori/merek/foto kosong tetap aman', () {
      final p = productFromPublicJson({'id': 1, 'title': 'Jagung', 'price': 6500, 'category': null, 'brand': null})!;
      expect(p.category, 'Lainnya');
      expect(p.brand, '');
      expect(p.imageUrl, isNull);
    });

    test('data inti rusak dilewati', () {
      expect(productFromPublicJson({'id': 1, 'title': '', 'price': 1}), isNull);
      expect(productFromPublicJson({'id': 1, 'title': 'A', 'price': '1000'}), isNull);
      expect(productFromPublicJson({'title': 'A', 'price': 1}), isNull);
    });
  });

  group('PublicCatalogSource', () {
    test('mengambil semua halaman', () async {
      final a = _FakeAdapter((o) async {
        final page = o.queryParameters['page'];
        return _json(
          page == 1
              ? '{"current_page":1,"last_page":2,"data":[$_bolt]}'
              : '{"current_page":2,"last_page":2,"data":[{"id":9,"title":"Milet","price":16000}]}',
        );
      });
      final list = await PublicCatalogSource(_api(a)).fetchProducts();
      expect(list.map((p) => p.name), ['BOLT Adult Cat Food Salmon Flavor 800gr', 'Milet']);
      expect(a.calls, hasLength(2));
      expect(a.calls.first.path, '/api/v1/products');
    });

    test('pesan error dari server diteruskan', () async {
      final a = _FakeAdapter((_) async => _json('{"code":"TERLALU_BANYAK","message":"Coba lagi 1 menit."}', 429));
      expect(
        () => PublicCatalogSource(_api(a)).fetchProducts(),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'TERLALU_BANYAK')),
      );
    });

    test('tanpa internet jadi pesan yang jelas', () async {
      final a = _FakeAdapter((o) async => throw DioException.connectionError(requestOptions: o, reason: 'offline'));
      expect(
        () => PublicCatalogSource(_api(a)).fetchProducts(),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'TIDAK_ADA_KONEKSI')),
      );
    });
  });

  group('CatalogCubit', () {
    test('sukses: ready + kategori urut terbanyak', () async {
      final c = CatalogCubit(const MockCatalogSource());
      await c.load();
      expect(c.state.status, CatalogStatus.ready);
      expect(c.state.products, isNotEmpty);
      expect(c.state.categories.first, 'Semua');
      await c.close();
    });

    test('muat ulang gagal: data lama tetap ada', () async {
      var fail = false;
      final c = CatalogCubit(_Switch(() => fail));
      await c.load();
      final before = c.state.products;
      fail = true;
      await c.load();
      expect(c.state.status, CatalogStatus.failure);
      expect(c.state.products, before);
      expect(c.state.error?.code, 'TIDAK_ADA_KONEKSI');
      await c.close();
    });
  });
}

class _Switch implements CatalogSource {
  _Switch(this.fail);
  final bool Function() fail;

  @override
  Future<List<Product>> fetchProducts() async {
    if (fail()) throw const ApiException('TIDAK_ADA_KONEKSI', 'offline');
    return products;
  }
}

class _Slow implements CatalogSource {
  final completer = Completer<List<Product>>();
  @override
  Future<List<Product>> fetchProducts() => completer.future;
}

void skeletonTests() {
  for (final reduce in [false, true]) {
    testWidgets('layar Jual: kerangka saat memuat lalu daftar produk (kurangi animasi: $reduce)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final src = _Slow();
      await tester.pumpWidget(
        BlocProvider(
          create: (_) => CatalogCubit(src)..load(),
          child: MaterialApp(
            theme: MirTheme.light,
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(disableAnimations: reduce),
              child: child!,
            ),
            home: const SellScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(MirSkeletonList), findsOneWidget);
      expect(find.byType(MirSkeletonChips), findsOneWidget);
      expect(find.bySemanticsLabel('Memuat produk'), findsOneWidget);

      src.completer.complete(products);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(MirSkeletonList), findsNothing);
      expect(find.byType(MirSkeletonChips), findsNothing);
      expect(find.text('Bekatul'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
