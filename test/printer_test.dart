import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mirkasir/core/app_mode.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/core/design/widgets/mir_shell.dart';
import 'package:mirkasir/core/printing/escpos.dart';
import 'package:mirkasir/core/printing/printer.dart';
import 'package:mirkasir/core/routes/app_router.dart';
import 'package:mirkasir/core/utils/ean13.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/auth/auth_service.dart';
import 'package:mirkasir/data/auth/session.dart';
import 'package:mirkasir/data/auth/session_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/sales/sales.dart';
import 'package:mirkasir/data/mock/mock_data.dart' show walkIn;
import 'package:mirkasir/data/mock/cart_controller.dart';
import 'package:mirkasir/data/sales/store_info.dart';
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_cubit.dart';

import 'support/fake_printer.dart';

/// Posisi pertama [needle] di [hay], atau -1.
int _find(List<int> hay, List<int> needle) {
  for (var i = 0; i + needle.length <= hay.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length && ok; j++) {
      ok = hay[i + j] == needle[j];
    }
    if (ok) return i;
  }
  return -1;
}

int _bits(int b) {
  var n = 0;
  for (var x = b; x > 0; x >>= 1) {
    n += x & 1;
  }
  return n;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  String path,
  PrinterCubit printer, {
  SalesService sales = const EmptySalesService(),
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  appMode.value = MirAppMode.gudang;
  addTearDown(() => appMode.value = MirAppMode.kasir);
  final router = AppRouter.create();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => SessionCubit(
            auth: const DemoAuthService(),
            store: MemorySessionStore(
              session: const Session(
                token: 'demo',
                user: StaffUser(id: 1, name: 'Rina Nur', role: 'owner'),
              ),
            ),
            api: MirApi(),
          )..restore(),
        ),
        BlocProvider(create: (_) => CatalogCubit(const MockCatalogSource())),
        BlocProvider(create: (_) => WarehouseCubit(DemoWarehouseService(delay: Duration.zero))..load()),
        BlocProvider(create: (_) => SalesCubit(sales)),
        BlocProvider(create: (_) => UpdateCubit(const NoUpdateService(), const ChannelAppPlatform())),
        BlocProvider.value(value: printer),
        BlocProvider(
          create: (_) => StoreInfoCubit(const _Store(StoreInfo(name: 'MIR Pakan Ternak', address: 'Salatiga')))..load(),
        ),
      ],
      child: MaterialApp.router(theme: MirTheme.light, routerConfig: router),
    ),
  );
  router.go(path);
  await _settle(tester);
  return router;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

void main() {
  group('ESC/POS', () {
    test('label: mulai ESC @, teks ASCII, barcode raster 80 mm dengan garis tepat', () {
      final code = storeBarcodeFor(30); // 2000000000305
      final b = labelBytes(title: 'Bekatul · Super', unitLine: 'Karung - isi 50 kg', barcode: code);
      expect(b.take(2), [0x1B, 0x40]);
      expect(_find(b, ascii.encode('Bekatul - Super')), isNonNegative); // "·" diganti "-"
      expect(_find(b, ascii.encode('2  000000  000305')), isNonNegative);

      // GS v 0, lebar 72 byte (576 titik), pita 24 baris.
      final head = _find(b, [0x1D, 0x76, 0x30, 0x00, 72, 0, 24, 0]);
      expect(head, isNonNegative);
      final row = b.sublist(head + 8, head + 8 + 72);
      final darkModules = ean13Modules(code).where((m) => m).length;
      expect(row.fold<int>(0, (s, x) => s + _bits(x)), darkModules * 3);
      // Tepi putih kiri cukup lebar untuk pemindai (≥ 10 modul × 3 titik).
      expect(row.take(4).every((x) => x == 0), isTrue);
      // Tidak ada huruf di luar ASCII yang terkirim.
      expect(b.every((x) => x < 0x100), isTrue);
    });

    test('jumlah label: barcode tercetak sebanyak salinan', () {
      final b = labelBytes(title: 'A', unitLine: 'Kg', barcode: storeBarcodeFor(1), copies: 3);
      var n = 0;
      for (var i = _find(b, [0x1B, 0x45, 0x01]); i >= 0 && i < b.length; i++) {
        if (b[i] == 0x32 && i + 3 < b.length && b[i + 1] == 0x20 && b[i + 2] == 0x20) n++;
      }
      expect(n, 3);
    });

    test('barcode pabrik bukan EAN-13 → perintah CODE128 printer, angka apa adanya', () {
      final b = labelBytes(title: 'Whiskas', unitLine: 'Bungkus', barcode: '012345678905X');
      expect(_find(b, [0x1D, 0x76, 0x30]), -1); // bukan gambar EAN-13
      expect(_find(b, [0x1D, 0x6B, 73, 15, 0x7B, 0x42, ...ascii.encode('012345678905X')]), isNonNegative);
      expect(_find(b, ascii.encode('012345678905X\n')), isNonNegative);
    });

    test('bungkus teks per kata', () {
      expect(EscPos.wrap('Pakan Ayam Petelur Layer Super', 12), ['Pakan Ayam', 'Petelur', 'Layer Super']);
      expect(EscPos.wrap('ABCDEFGHIJKLMNO', 5), ['ABCDE', 'FGHIJ', 'KLMNO']);
    });
  });

  group('PrinterCubit', () {
    test('belum memilih printer → pesan; izin ditolak → arahan ke Pengaturan', () async {
      final port = FakePrinterPort(permission: false);
      final c = PrinterCubit(port, MemoryPrinterStore());
      await expectLater(
        c.printBytes([1]),
        throwsA(isA<PrinterException>().having((e) => e.message, 'm', 'Pilih printer dulu.')),
      );
      await c.select(port.devices.first);
      await expectLater(
        c.printBytes([1]),
        throwsA(isA<PrinterException>().having((e) => e.message, 'm', contains('Perangkat sekitar'))),
      );
    });

    test('menyambung otomatis lalu mengirim; gagal sambung → pesan jelas', () async {
      final port = FakePrinterPort();
      final store = MemoryPrinterStore();
      final c = PrinterCubit(port, store);
      await c.select(port.devices.first);
      expect(await store.read(), port.devices.first);
      await c.printBytes([1, 2, 3]);
      expect(port.connected, isTrue);
      expect(port.writes.single, [1, 2, 3]);

      port
        ..connected = false
        ..connectOk = false;
      await expectLater(
        c.printBytes([4]),
        throwsA(isA<PrinterException>().having((e) => e.message, 'm', contains('tidak tersambung'))),
      );
      expect(c.state.busy, isFalse);
    });

    test('Bluetooth mati → minta dinyalakan', () async {
      final port = FakePrinterPort(bluetooth: false);
      final c = PrinterCubit(port, MemoryPrinterStore(port.devices.first))..restore();
      await Future<void>.delayed(Duration.zero);
      await expectLater(
        c.printBytes([1]),
        throwsA(isA<PrinterException>().having((e) => e.message, 'm', contains('Nyalakan Bluetooth'))),
      );
    });
  });

  testWidgets('riwayat: detail nota → cetak ulang struk bertanda SALINAN, tanpa transaksi baru', (tester) async {
    final port = FakePrinterPort();
    final printer = PrinterCubit(port, MemoryPrinterStore());
    await printer.select(port.devices.first);
    final sales = _OneSale();
    await _pump(tester, '/nota/91', printer, sales: sales);
    appMode.value = MirAppMode.kasir;
    expect(find.text('INV-0091 · 10.05'), findsOneWidget);
    expect(find.text('Kasir Sari'), findsOneWidget);
    await _tap(tester, find.text('Cetak ulang struk'));
    expect(find.text('Salinan struk dikirim ke printer'), findsOneWidget);
    final bytes = port.writes.single;
    expect(_find(bytes, ascii.encode('MIR Pakan Ternak')), isNonNegative);
    expect(_find(bytes, ascii.encode('SALINAN')), isNonNegative);
    expect(_find(bytes, ascii.encode('INV-0091')), isNonNegative);
    expect(sales.fetched, [91]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('label barcode: belum ada printer → pilih → tercetak 2 lembar', (tester) async {
    final port = FakePrinterPort();
    final printer = PrinterCubit(port, MemoryPrinterStore());
    await _pump(tester, '/barang/1', printer);
    // Bekatul: kemasan Kg sudah punya barcode pabrik → tombol Label.
    await _tap(tester, find.bySemanticsLabel('Lihat label barcode Kg'));
    expect(find.text('Printer belum dipilih'), findsOneWidget);
    await _tap(tester, find.byTooltip('Tambah'));
    await _tap(tester, find.text('Cetak 2 label'));
    // Lembar pilih printer muncul dulu.
    expect(find.text('Pilih printer'), findsOneWidget);
    await _tap(tester, find.text('RPP-80'));
    expect(find.text('2 label dikirim ke printer'), findsOneWidget);
    expect(port.writes, hasLength(1));
    expect(_find(port.writes.single, ascii.encode('Bekatul')), isNonNegative);
    expect(find.text('RPP-80'), findsOneWidget); // printer pilihan tampil di lembar label
    expect(tester.takeException(), isNull);
  });

  testWidgets('pengaturan: pilih printer lalu cetak uji', (tester) async {
    final port = FakePrinterPort();
    final printer = PrinterCubit(port, MemoryPrinterStore());
    await _pump(tester, '/settings', printer);
    await _tap(tester, find.text('Pilih printer'));
    await _tap(tester, find.text('RPP-80'));
    expect(find.text('Cetak uji'), findsOneWidget);
    await _tap(tester, find.text('Cetak uji'));
    expect(find.text('Halaman uji dikirim'), findsOneWidget);
    expect(_find(port.writes.single, ascii.encode('Tes printer MIR Kasir')), isNonNegative);
  });
}

class _Store implements StoreInfoService {
  const _Store(this.info);
  final StoreInfo info;
  @override
  Future<StoreInfo> fetch() async => info;
}

class _OneSale implements SalesService {
  final fetched = <int>[];
  @override
  Future<List<SaleRow>> fetchDay(DateTime day) async => const [];
  @override
  Future<Receipt> fetchReceipt(int id) async {
    fetched.add(id);
    return Receipt(
      number: 'INV-0091',
      time: DateTime(2026, 12, 10, 10, 5),
      customer: walkIn,
      method: PayMethod.tunai,
      lines: const [ReceiptLine('Bekatul', '2 Kg', 12000, price: 6000)],
      total: 12000,
      paid: 20000,
      cashier: 'Sari',
    );
  }
}
