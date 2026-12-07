import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mirkasir/core/app_mode.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/core/design/widgets/mir_shell.dart';
import 'package:mirkasir/core/design/widgets/mir_soft.dart';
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
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_cubit.dart';
import 'package:mirkasir/data/warehouse/warehouse_models.dart';
import 'package:mirkasir/data/warehouse/warehouse_service.dart';
import 'package:mirkasir/presentation/screens/warehouse/photo_flow.dart';

import 'support/fake_printer.dart';

/// Data demo (dari mock_data): id 1 Bekatul 220 kg (barcode di Kg), id 6 Jagung Giling 0 kg
/// (Kg + Karung, tanpa barcode), id 7 Pakan Ayam Petelur (barcode Karung 8991004000015).
Future<GoRouter> _pump(WidgetTester tester, String path, {WarehouseService? service, double textScale = 1.0}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3; // 360 x 780 dp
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
        BlocProvider(create: (_) => WarehouseCubit(service ?? DemoWarehouseService(delay: Duration.zero))),
        BlocProvider(create: (_) => SalesCubit(const EmptySalesService())),
        BlocProvider(create: (_) => UpdateCubit(const NoUpdateService(), const ChannelAppPlatform())),
        BlocProvider(create: (_) => PrinterCubit(FakePrinterPort(), MemoryPrinterStore())),
      ],
      child: MaterialApp.router(
        theme: MirTheme.light,
        routerConfig: router,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  router.go(path);
  await _settle(tester);
  return router;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Gulir sampai [f] terbangun dan terlihat (layar 360dp: tombol bisa di bawah).
Future<void> _reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    final scrollables = find.byWidgetPredicate(
      (w) => w is Scrollable && (w.axisDirection == AxisDirection.down || w.axisDirection == AxisDirection.up),
    );
    await t.scrollUntilVisible(f, 200, scrollable: scrollables.last);
  }
  await t.ensureVisible(f.last);
  await t.pump();
}

Future<void> _tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  await _reveal(t, f);
  await t.tap(f.last);
  await _settle(t);
}

class _NoDevice implements WarehouseService {
  @override
  Future<List<WhProduct>> fetchProducts() async => throw const ApiException(
    'PERANGKAT_TIDAK_DIKENAL',
    'Login ulang dari aplikasi HP dengan kode perangkat terdaftar untuk memakai sinkron.',
    status: 403,
  );
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

const _png1x1 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  testWidgets('daftar: ringkasan, saring lewat angka, rapi di 360dp teks 130%', (tester) async {
    await _pump(tester, '/stock', textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.text('Kelola barang'), findsOneWidget);
    expect(find.textContaining('dari 8 barang lengkap'), findsOneWidget);

    // Bekatul sudah punya barcode → hilang saat saring "tanpa barcode".
    Finder row(String name) => find.descendant(of: find.byType(MirSoftCard), matching: find.text(name));
    await _reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Bekatul');
    await _settle(tester);
    await _reveal(tester, row('Bekatul'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await _settle(tester);
    await _tapText(tester, 'tanpa barcode');
    await _reveal(tester, find.text('Barang tidak ketemu'));
    expect(row('Bekatul'), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000)); // kembali ke atas
    await _settle(tester);
    await _reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'jagung');
    await _settle(tester);
    await _reveal(tester, row('Jagung Giling'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('isi hasil hitung per kemasan: 3 karung → 150 kg, alasan stok awal', (tester) async {
    await _pump(tester, '/barang/6', textScale: 1.3);
    expect(find.text('Jagung Giling'), findsOneWidget);
    await _reveal(tester, find.text('Belum diisi'));

    await _tapText(tester, 'Isi hasil hitung');
    expect(find.text('Karung utuh'), findsOneWidget);
    expect(find.text('Kg lepasan'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Tambah Karung utuh'));
      await tester.pump();
    }
    expect(find.text('Simpan · stok jadi 150 kg'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Stok awal')).selected, isTrue);
    expect(tester.takeException(), isNull);

    await _tapText(tester, 'Simpan · stok jadi 150 kg');
    expect(find.text('Stok Jagung Giling jadi 150 kg'), findsOneWidget);
    await _reveal(tester, find.text('3 karung')); // rincian kemasan di kartu stok
  });

  testWidgets('angka penghitung bisa diketik', (tester) async {
    await _pump(tester, '/barang/6');
    await _tapText(tester, 'Isi hasil hitung');
    await tester.tap(find.bySemanticsLabel(RegExp('Kg lepasan 0')));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).last, '12,5');
    await _tapText(tester, 'Pakai');
    expect(find.text('Simpan · stok jadi 12,5 kg'), findsOneWidget);
  });

  testWidgets('koreksi: melebihi stok ditahan, lalu kurangi 4 karung → 20 kg', (tester) async {
    await _pump(tester, '/barang/1');
    await _tapText(tester, 'Koreksi: rusak, hilang, susut');
    expect(find.text('Kurangi'), findsOneWidget);
    await _tapText(tester, 'Karung (50 kg)');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Tambah Jumlah karung'));
      await tester.pump();
    }
    await _settle(tester);
    expect(find.textContaining('Stok tidak cukup'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan · stok jadi -30 kg')).onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Kurangi Jumlah karung'));
    await _settle(tester);
    await _tapText(tester, 'Simpan · stok jadi 20 kg');
    expect(find.text('Stok Bekatul jadi 20 kg'), findsOneWidget);
  });

  testWidgets('scan barcode baru → pilih barang & kemasan → terpasang', (tester) async {
    final router = await _pump(tester, '/gudang/scan');
    expect(find.textContaining('hanya di HP/tablet Android'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1234567890123');
    await _tapText(tester, 'Cari');
    expect(find.text('Barcode baru'), findsOneWidget);
    expect(find.text('Pilih barangnya dulu'), findsOneWidget);

    await _tapText(tester, 'Jagung Giling');
    // Kemasan bawaan = karung (barcode tercetak di karung).
    expect(find.text('Pasang ke Karung'), findsOneWidget);
    await _tapText(tester, 'Pasang ke Karung');

    expect(router.state.uri.path, '/barang/6');
    expect(find.text('1234567890123'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows)); // tanpa kamera: ketik barcode

  testWidgets('scan barcode yang sudah terdaftar → langsung detail barangnya', (tester) async {
    final router = await _pump(tester, '/gudang/scan');
    await tester.enterText(find.byType(TextField), '8991004000015');
    await _tapText(tester, 'Cari');
    expect(router.state.uri.path, '/barang/7');
    expect(find.text('Barcode milik Pakan Ayam Petelur (Karung)'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows)); // tanpa kamera: ketik barcode

  testWidgets('pasang barcode milik barang lain → dialog berisi pemiliknya', (tester) async {
    await _pump(tester, '/barang/6');
    await tester.tap(find.bySemanticsLabel('Scan barcode Kg'));
    await _settle(tester);
    expect(find.text('Pasang barcode Kg'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '8991001000011');
    await _tapText(tester, 'Pasang');
    expect(find.text('Barcode sudah dipakai'), findsOneWidget);
    expect(find.textContaining('Bekatul (Kg)'), findsOneWidget);
    expect(find.text('Buka barang itu'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows)); // tanpa kamera: ketik barcode

  testWidgets('foto: pilih → pratinjau → unggah', (tester) async {
    photoPicker = (_) async => XFile.fromData(Uint8List.fromList(base64Decode(_png1x1)), name: 'foto.png');
    addTearDown(() => photoPicker = (s) => ImagePicker().pickImage(source: s));

    await _pump(tester, '/barang/6');
    expect(find.text('Belum ada foto'), findsOneWidget);
    expect(find.text('Ambil foto'), findsNothing); // tanpa kamera: galeri saja
    await _tapText(tester, 'Galeri');
    expect(find.text('Pakai foto ini'), findsOneWidget);
    await _tapText(tester, 'Pakai foto ini');
    expect(find.text('Foto tersimpan · tampil juga di toko online'), findsOneWidget);
    expect(find.text('Belum ada foto'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows)); // tanpa kamera: ketik barcode

  testWidgets('perangkat belum terdaftar → penjelasan + masuk ulang', (tester) async {
    await _pump(tester, '/stock', service: _NoDevice());
    expect(find.text('Perangkat belum terdaftar'), findsOneWidget);
    expect(find.text('Masuk ulang'), findsOneWidget);
  });

  testWidgets('lengkapi beruntun: mulai dari daftar, lewati, nomor urut', (tester) async {
    await _pump(tester, '/stock');
    await _tapText(tester, 'Mulai lengkapi (8)');
    expect(find.text('Lengkapi beruntun · 1 dari 8'), findsOneWidget);
    expect(find.text('Yang kurang: '), findsOneWidget);
    await _tapText(tester, 'Lewati');
    expect(find.text('Lengkapi beruntun · 2 dari 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lengkapi beruntun: barang jadi lengkap → lanjut sendiri → selesai', (tester) async {
    photoPicker = (_) async => XFile.fromData(Uint8List.fromList(base64Decode(_png1x1)), name: 'foto.png');
    addTearDown(() => photoPicker = (s) => ImagePicker().pickImage(source: s));
    final router = await _pump(tester, '/stock');
    // Bekatul (id 1) hanya kurang foto; Jagung Giling (id 6) kurang semua.
    router.push('/barang/lengkapi', extra: [1, 6]);
    await _settle(tester);
    expect(find.text('Lengkapi beruntun · 1 dari 2'), findsOneWidget);
    expect(find.text('Bekatul'), findsOneWidget);

    await _tapText(tester, 'Galeri');
    await _tapText(tester, 'Pakai foto ini');
    // Lanjut sendiri setelah jeda singkat (tanpa menekan Berikutnya).
    await tester.pump(const Duration(seconds: 1));
    await _settle(tester);
    expect(find.text('Lengkapi beruntun · 2 dari 2'), findsOneWidget);
    expect(find.text('Jagung Giling'), findsOneWidget);

    await _tapText(tester, 'Selesai');
    debugPrint(
      'DBG ${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).where((t) => t != null).join(' | ')}',
    );
    expect(find.text('Putaran selesai'), findsOneWidget);
    expect(find.text('Lanjutkan yang kurang (1)'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('buat barcode toko untuk kemasan tanpa barcode pabrik → label tampil', (tester) async {
    await _pump(tester, '/barang/6');
    // Jagung Giling: Kg (id satuan 7) dan Karung (id 8), dua-duanya tanpa barcode.
    await tester.tap(find.bySemanticsLabel('Buat barcode toko untuk Kg'));
    await _settle(tester);
    expect(find.text('Buat barcode toko?'), findsOneWidget);
    await _tapText(tester, 'Buat kode');
    expect(find.text('Label barcode'), findsOneWidget);
    expect(find.text('Barcode toko'), findsOneWidget);
    expect(find.text('Salin kode ${storeBarcodeFor(7)}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
