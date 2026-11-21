import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/app_mode.dart';
import 'package:mirkasir/core/design/widgets/mir_shell.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/auth/auth_service.dart';
import 'package:mirkasir/data/auth/session.dart';
import 'package:mirkasir/data/auth/session_cubit.dart';
import 'package:mirkasir/data/warehouse/warehouse_models.dart';
import 'package:mirkasir/data/warehouse/warehouse_service.dart';

/// Server palsu: mencatat request dan menjawab sesuai [handler].
class _Server implements HttpClientAdapter {
  _Server(this.handler);
  final Future<ResponseBody> Function(RequestOptions o, String body) handler;
  final requests = <(RequestOptions, String)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? _) async {
    final bytes = <int>[];
    if (body != null) {
      await for (final c in body) {
        bytes.addAll(c);
      }
    }
    final text = utf8.decode(bytes, allowMalformed: true);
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

MirApi _api(_Server s) => MirApi(dio: Dio(BaseOptions(baseUrl: 'https://x.test/api/v1'))..httpClientAdapter = s);

const _user = {'id': 7, 'name': 'Rina Nur', 'username': 'rina', 'email': 'rina@toko.id', 'role': 'gudang'};

void main() {
  tearDown(() {
    allowedModes.value = {MirAppMode.kasir, MirAppMode.gudang};
    appMode.value = MirAppMode.kasir;
  });

  group('Login', () {
    test('mengirim username, kode perangkat huruf besar, dan nama perangkat', () async {
      final s = _Server(
        (o, _) async => _json({
          'access_token': '1|abc',
          'token_type': 'Bearer',
          'expires_at': '2026-12-20T10:00:00+07:00',
          'device_code': 'K01',
          'user': _user,
        }),
      );
      final session = await ApiAuthService(_api(s)).login(login: ' rina ', password: 'rahasia', deviceCode: 'k01');
      final body = jsonDecode(s.requests.single.$2) as Map<String, dynamic>;
      expect(s.requests.single.$1.path, '/auth/login');
      expect(body['login'], 'rina');
      expect(body.containsKey('email'), isFalse); // bukan email → tidak dikirim sebagai email
      expect(body['device_code'], 'K01');
      expect(body['device_name'], startsWith('MirKasir'));
      expect(session.token, '1|abc');
      expect(session.user.role, 'gudang');
      expect(session.user.initials, 'RN');
      expect(session.deviceCode, 'K01');
    });

    test('isian email juga dikirim sebagai email (server lama)', () async {
      final s = _Server((o, _) async => _json({'access_token': 't', 'user': _user}));
      await ApiAuthService(_api(s)).login(login: 'rina@toko.id', password: 'x');
      final body = jsonDecode(s.requests.single.$2) as Map<String, dynamic>;
      expect(body['email'], 'rina@toko.id');
      expect(body.containsKey('device_code'), isFalse);
    });

    test('salah sandi: pesan server diteruskan', () async {
      final s = _Server(
        (o, _) async =>
            _json({'code': 'KREDENSIAL_TIDAK_VALID', 'message': 'Username/email atau kata sandi salah.'}, 401),
      );
      expect(
        () => ApiAuthService(_api(s)).login(login: 'rina', password: 'salah'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Username/email atau kata sandi salah.')),
      );
    });
  });

  group('SessionCubit', () {
    test('masuk: token tersimpan, dipasang ke API, mode mengikuti peran gudang', () async {
      final s = _Server((o, _) async => _json({'access_token': '1|abc', 'device_code': 'K01', 'user': _user}));
      final api = _api(s);
      final store = MemorySessionStore();
      final c = SessionCubit(auth: ApiAuthService(api), store: store, api: api);

      expect(await c.login(login: 'rina', password: 'x', deviceCode: 'k01'), isTrue);
      expect(c.state.status, SessionStatus.signedIn);
      expect(api.token, '1|abc');
      expect(api.deviceCode, 'K01');
      expect((await store.read())?.token, '1|abc');
      expect(await store.lastLogin(), 'rina');
      expect(await store.lastDeviceCode(), 'K01');
      expect(allowedModes.value, {MirAppMode.gudang});
      expect(appMode.value, MirAppMode.gudang);
      await c.close();
    });

    test('gagal masuk: tetap keluar dengan pesan', () async {
      final s = _Server((o, _) async => _json({'code': 'AKUN_NONAKTIF', 'message': 'Akun tidak aktif.'}, 403));
      final api = _api(s);
      final c = SessionCubit(auth: ApiAuthService(api), store: MemorySessionStore(), api: api);
      expect(await c.login(login: 'rina', password: 'x'), isFalse);
      expect(c.state.status, SessionStatus.signedOut);
      expect(c.state.error?.code, 'AKUN_NONAKTIF');
      await c.close();
    });

    test('buka ulang aplikasi tanpa sinyal: tetap masuk dengan sesi tersimpan', () async {
      final s = _Server((o, _) async => throw DioException.connectionError(requestOptions: o, reason: 'offline'));
      final api = _api(s);
      final store = MemorySessionStore(
        session: Session(token: 't', user: StaffUser.fromJson(_user), deviceCode: 'K01'),
      );
      final c = SessionCubit(auth: ApiAuthService(api), store: store, api: api);
      await c.restore();
      expect(c.state.status, SessionStatus.signedIn);
      expect(c.state.user?.name, 'Rina Nur');
      expect(api.token, 't');
      await c.close();
    });

    test('token dicabut (401): kembali ke layar masuk dengan pemberitahuan', () async {
      final s = _Server(
        (o, _) async => _json({'code': 'TIDAK_TERAUTENTIKASI', 'message': 'Autentikasi diperlukan.'}, 401),
      );
      final api = _api(s);
      final store = MemorySessionStore(
        session: Session(token: 't', user: StaffUser.fromJson(_user)),
      );
      final c = SessionCubit(auth: ApiAuthService(api), store: store, api: api);
      await c.restore();
      await Future<void>.delayed(Duration.zero);
      expect(c.state.status, SessionStatus.signedOut);
      expect(c.state.notice, contains('Sesi berakhir'));
      expect(await store.read(), isNull);
      expect(api.token, isNull);
      await c.close();
    });

    test('keluar tetap jalan walau server tidak terjangkau', () async {
      final s = _Server((o, _) async => throw DioException.connectionError(requestOptions: o, reason: 'offline'));
      final api = _api(s);
      final store = MemorySessionStore(
        session: Session(token: 't', user: StaffUser.fromJson(_user)),
      );
      final c = SessionCubit(auth: ApiAuthService(api), store: store, api: api);
      await c.restore();
      await c.logout();
      expect(c.state.status, SessionStatus.signedOut);
      expect(await store.read(), isNull);
      await c.close();
    });
  });

  group('Kelola barang (API gudang)', () {
    test('katalog: satuan digabung ke produk, produk terhapus dilewati, status kelengkapan', () async {
      final s = _Server(
        (o, _) async => _json({
          'server_time': '2026-11-20T09:00:00+07:00',
          'products': [
            {
              'id': 12,
              'title': 'Pakan  Ayam',
              'price': 8400,
              'current_stock': '0.000',
              'image_url': null,
              'image_count': 0,
              'is_deleted': false,
            },
            {
              'id': 13,
              'title': 'Bolt 800gr',
              'price': 19000,
              'current_stock': '12.000',
              'image_url': 'https://cdn/x.jpg',
              'image_count': 2,
            },
            {'id': 14, 'title': 'Lama', 'price': 1, 'current_stock': '0', 'is_deleted': true},
          ],
          'product_units': [
            {
              'id': 30,
              'product_id': 12,
              'unit_name': 'Karung',
              'conversion_qty': '50.000',
              'is_base': false,
              'barcode': null,
            },
            {
              'id': 29,
              'product_id': 12,
              'unit_name': 'Kg',
              'conversion_qty': '1.000',
              'is_base': true,
              'allow_decimal_qty': true,
              'barcode': null,
            },
            {
              'id': 31,
              'product_id': 13,
              'unit_name': 'Pcs',
              'conversion_qty': '1.000',
              'is_base': true,
              'barcode': '8991',
            },
          ],
        }),
      );
      final list = await ApiWarehouseService(_api(s)).fetchProducts();
      expect(s.requests.single.$1.path, '/sync/catalog');
      expect(list.map((p) => p.title), ['Bolt 800gr', 'Pakan Ayam']);
      final ayam = list[1];
      expect(ayam.units.map((u) => u.name), ['Kg', 'Karung']); // satuan dasar dulu
      expect(ayam.baseUnitName, 'Kg');
      expect(ayam.hasBarcode, isFalse);
      expect(ayam.hasPhoto, isFalse);
      expect(ayam.stockEmpty, isTrue);
      expect(ayam.missingCount, 3);
      expect(list[0].complete, isTrue);
    });

    test('scan barcode belum terdaftar → null', () async {
      final s = _Server(
        (o, _) async => _json({'code': 'BARCODE_TIDAK_DITEMUKAN', 'message': 'Barcode 123 tidak terdaftar.'}, 404),
      );
      expect(await ApiWarehouseService(_api(s)).lookupBarcode('123'), isNull);
    });

    test('pasang barcode yang sudah dipakai → pemiliknya ikut terbaca', () async {
      final s = _Server(
        (o, _) async => _json({
          'code': 'BARCODE_SUDAH_DIPAKAI',
          'message': 'Barcode 8991 sudah dipakai Bolt 800gr (Pcs).',
          'details': {'product_id': 13, 'product_unit_id': 31, 'title': 'Bolt 800gr', 'unit_name': 'Pcs'},
        }, 409),
      );
      try {
        await ApiWarehouseService(_api(s)).setBarcode(30, '8991');
        fail('harus melempar');
      } on BarcodeTakenException catch (e) {
        expect(e.owner?.title, 'Bolt 800gr');
        expect(e.owner?.unitName, 'Pcs');
        expect(e.message, contains('sudah dipakai'));
      }
      expect(s.requests.single.$1.method, 'PUT');
      expect(s.requests.single.$1.path, '/product-units/30/barcode');
    });

    test('opname: header Idempotency-Key + angka bertitik desimal + replayed', () async {
      final s = _Server(
        (o, _) async => _json({
          'replayed': true,
          'data': {
            'product_id': 12,
            'current_stock': '37.500',
            'base_unit_name': 'Kg',
            'movement': {
              'id': 501,
              'type': 'OPNAME',
              'reason': 'stok_awal',
              'unit_name': 'Kg',
              'qty': '37.500',
              'qty_change': '37.500',
              'stock_after': '37.500',
              'created_at': '2026-11-20T09:15:00+07:00',
            },
          },
        }),
      );
      final key = newIdempotencyKey();
      final r = await ApiWarehouseService(_api(s)).opname(
        productId: 12,
        countedBaseQty: 37.5,
        expectedBaseQty: 0,
        reason: StockReason.initial,
        idempotencyKey: key,
      );
      final (req, body) = s.requests.single;
      expect(req.headers['Idempotency-Key'], key);
      expect(jsonDecode(body), {
        'product_id': 12,
        'counted_base_qty': '37.5',
        'expected_base_qty': '0',
        'reason': 'stok_awal',
      });
      expect(r.currentStock, 37.5);
      expect(r.reason, StockReason.initial);
      expect(r.replayed, isTrue);
    });

    test('koreksi: satuan dipakai, stok tidak cukup diteruskan', () async {
      final s = _Server(
        (o, _) async => _json({'code': 'STOK_TIDAK_CUKUP', 'message': 'Stok Pakan Ayam tidak cukup.'}, 422),
      );
      try {
        await ApiWarehouseService(
          _api(s),
        ).adjust(productId: 12, productUnitId: 30, qty: -1, reason: StockReason.damaged, idempotencyKey: 'k');
        fail('harus melempar');
      } on ApiException catch (e) {
        expect(e.code, 'STOK_TIDAK_CUKUP');
      }
      expect(jsonDecode(s.requests.single.$2), {
        'product_id': 12,
        'product_unit_id': 30,
        'qty': '-1',
        'reason': 'rusak',
      });
    });

    test('upload foto: multipart berisi berkas', () async {
      final s = _Server(
        (o, _) async => _json({
          'data': {'id': 88, 'url': 'https://cdn/a.jpg', 'is_primary': true, 'sort_order': 1},
          'product': {'id': 12, 'image_url': 'https://cdn/a.jpg', 'image_count': 1},
        }, 201),
      );
      final r = await ApiWarehouseService(
        _api(s),
      ).uploadImage(productId: 12, bytes: Uint8List.fromList([1, 2, 3]), filename: 'foto.jpg');
      final (req, body) = s.requests.single;
      expect(req.path, '/products/12/images');
      expect(req.contentType, startsWith('multipart/form-data'));
      expect(body, contains('filename="foto.jpg"'));
      expect(r.imageCount, 1);
      expect(r.productImageUrl, 'https://cdn/a.jpg');
    });

    test('validasi 422: pesan field pertama yang ditampilkan', () async {
      final s = _Server(
        (o, _) async => _json({
          'code': 'VALIDASI_GAGAL',
          'message': 'Data yang dikirim tidak valid.',
          'errors': {
            'barcode': ['Barcode hanya boleh huruf, angka, - dan .'],
          },
        }, 422),
      );
      expect(
        () => ApiWarehouseService(_api(s)).setBarcode(30, '!!'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Barcode hanya boleh huruf, angka, - dan .')),
      );
    });

    test('kunci idempotensi: UUID v4 unik', () {
      final a = newIdempotencyKey();
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(a), isTrue);
      expect(newIdempotencyKey(), isNot(a));
    });
  });
}
