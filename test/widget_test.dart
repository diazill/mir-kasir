import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirkasir/core/app_mode.dart';
import 'package:mirkasir/core/design/widgets/mir_shell.dart';
import 'package:mirkasir/core/printing/printer.dart';
import 'package:mirkasir/core/routes/app_router.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/data/api/mir_api.dart';
import 'package:mirkasir/data/auth/auth_service.dart';
import 'package:mirkasir/data/auth/session.dart';
import 'package:mirkasir/data/auth/session_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/sales/sales.dart';
import 'package:mirkasir/data/sales/store_info.dart';
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_cubit.dart';
import 'package:mirkasir/data/warehouse/warehouse_service.dart';
import 'package:mirkasir/data/mock/cart_controller.dart';
import 'package:mirkasir/data/mock/mock_data.dart';
import 'package:mirkasir/main.dart';

import 'package:mirkasir/presentation/widgets/training_mode.dart';

import 'support/fake_printer.dart';

/// Layar membaca produk dari CatalogCubit; di tes pakai data contoh, tanpa internet.
Widget _withCatalog(Widget child) => RepositoryProvider<WarehouseService>(
  create: (_) => DemoWarehouseService(delay: Duration.zero),
  child: MultiBlocProvider(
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
      BlocProvider(create: (_) => CatalogCubit(const MockCatalogSource())..load()),
      BlocProvider(create: (_) => WarehouseCubit(DemoWarehouseService(delay: Duration.zero))),
      BlocProvider(create: (_) => SalesCubit(const EmptySalesService())),
      BlocProvider(create: (_) => UpdateCubit(const NoUpdateService(), const ChannelAppPlatform())),
      BlocProvider(create: (_) => PrinterCubit(FakePrinterPort(), MemoryPrinterStore())),
      BlocProvider(create: (_) => StoreInfoCubit(const DefaultStoreInfoService())),
    ],
    child: child,
  ),
);

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

void main() {
  // Tes alur bayar memakai struk lokal (tanpa server).
  setUpAll(() => CartController.localReceipts = true);

  testWidgets('login, jual, bayar tunai, struk', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MirKasirApp(
        catalog: const MockCatalogSource(),
        auth: const DemoAuthService(),
        sessionStore: MemorySessionStore(),
        warehouse: DemoWarehouseService(delay: Duration.zero),
        sales: const EmptySalesService(),
        printerPort: FakePrinterPort(),
        printerStore: MemoryPrinterStore(),
      ),
    );
    expect(find.text('MirKasir'), findsOneWidget);
    await _settle(tester);

    // Login: validasi lalu masuk
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Isi username atau email.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'kasir');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await _settle(tester);
    expect(find.text('Mulai jual'), findsOneWidget);

    // Tab Jual, tambah produk pertama
    await tester.tap(find.byTooltip('Jual'));
    await _settle(tester);
    await tester.tap(find.text('Bekatul'));
    await _settle(tester);
    await tester.tap(find.textContaining('Tambah · '));
    await _settle(tester);
    expect(find.textContaining('lihat nota'), findsOneWidget);

    // Keranjang -> langsung bayar tunai (sementara satu-satunya cara bayar)
    await tester.tap(find.textContaining('lihat nota'));
    await _settle(tester);
    await tester.tap(find.text('Lanjut ke pembayaran'));
    await _settle(tester);
    await tester.tap(find.text('Uang pas'));
    await tester.pump();
    await tester.tap(find.text('Simpan transaksi'));
    await _settle(tester);
    expect(find.text('Transaksi tersimpan'), findsOneWidget);
  });

  // Semua layar harus tampil tanpa meluber di HP kecil dengan teks 130%.
  for (final path in [
    '/login',
    '/design',
    '/home',
    '/sell',
    '/orders',
    '/history',
    '/stock',
    '/stock?filter=menipis',
    '/scanner',
    '/cart',
    '/checkout',
    '/checkout/cash',
    '/receipt',
    '/settings',
    '/stock/receive',
  ]) {
    testWidgets('layar $path tampil rapi (360dp, teks 130%)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3; // 360 x 780 dp
      addTearDown(tester.view.reset);

      final cart = CartController.instance..clear();
      cart.add(products[0], products[0].mainUnit, 2);
      cart.add(products[6], products[6].units[1], 1.5);
      if (path == '/receipt') await tester.runAsync(() => cart.submit(paid: 2000000));

      final router = AppRouter.create();
      addTearDown(router.dispose);
      await tester.pumpWidget(
        _withCatalog(
          MaterialApp.router(
            theme: MirTheme.light,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
          ),
        ),
      );
      // Mulai dari layar netral supaya sisa layar test sebelumnya tidak ikut terbangun.
      router.go(path);
      // Bukan pumpAndSettle: layar scanner punya animasi berulang.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      // Lepas layar supaya timer (mis. splash) tidak tertinggal.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('tahan nota pelanggan A, layani B, lanjutkan A (360dp, teks 130%)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final cart = CartController.instance..clearAll();
    addTearDown(cart.clearAll);
    cart.add(products[0], products[0].mainUnit, 2);

    final router = AppRouter.create();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _withCatalog(
        MaterialApp.router(
          theme: MirTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
        ),
      ),
    );
    router.go('/sell');
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.bySemanticsLabel('Tahan nota'));
    await settle();
    await tester.enterText(find.byType(TextField).last, 'Pak Budi');
    await tester.tap(find.widgetWithText(FilledButton, 'Tahan nota'));
    await settle();
    expect(cart.isEmpty, isTrue);
    expect(find.text('Pak Budi'), findsOneWidget);
    expect(find.text('1 nota ditahan · ketuk untuk melanjutkan'), findsOneWidget);

    // Pelanggan B, lalu kembali ke Pak Budi: nota B ikut ditahan otomatis.
    cart.add(products[1], products[1].mainUnit, 1);
    await settle();
    await tester.tap(find.text('Pak Budi'));
    await settle();
    expect(cart.activeLabel, 'Pak Budi');
    expect(cart.lines.single.product.id, products[0].id);
    expect(find.text('Pelanggan 1'), findsOneWidget);
    // Pesan "dilanjutkan" tidak menutupi bilah total (tombol Tahan dan Bayar).
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      tester.getBottomLeft(find.textContaining('dilanjutkan')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.bySemanticsLabel('Tahan nota')).dy),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('mode latihan hanya untuk owner dan admin', () {
    StaffUser u(String role) => StaffUser(id: 1, name: 'A', role: role);
    expect(
      [
        for (final r in ['owner', 'admin', 'kasir', 'gudang']) canUseTraining(u(r)),
      ],
      [true, true, false, false],
    );
    expect(canUseTraining(null), isFalse);
  });

  testWidgets('owner: nyalakan mode latihan di Pengaturan → pita di semua layar → matikan (360dp, teks 130%)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final cart = CartController.instance..clearAll();
    addTearDown(cart.clearAll);
    cart.add(products[0], products[0].mainUnit, 2); // nota asli

    final router = AppRouter.create();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _withCatalog(
        MaterialApp.router(
          theme: MirTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: TrainingFrame(navigatorKey: router.routerDelegate.navigatorKey, child: child!),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    router.go('/settings');
    await settle();
    await tester.ensureVisible(find.text('Mode latihan'));
    await tester.tap(find.text('Mode latihan'));
    await settle();
    await tester.tap(find.text('Nyalakan'));
    await settle();
    expect(cart.training, isTrue);
    expect(cart.isEmpty, isTrue);
    expect(find.text('MODE LATIHAN · transaksi tidak disimpan'), findsOneWidget);

    router.go('/sell');
    await settle();
    expect(find.text('MODE LATIHAN · transaksi tidak disimpan'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Matikan'));
    await settle();
    await tester.tap(find.widgetWithText(FilledButton, 'Matikan'));
    await settle();
    expect(cart.training, isFalse);
    expect(cart.lines.single.qty, 2);
    expect(find.textContaining('MODE LATIHAN'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('beranda Mode Gudang tampil rapi dan navigasinya berganti', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(() => appMode.value = MirAppMode.kasir);

    final router = AppRouter.create();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _withCatalog(
        MaterialApp.router(
          theme: MirTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
        ),
      ),
    );
    router.go('/home');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Mulai jual'), findsOneWidget);

    // Pindah mode lewat pil di kepala.
    await tester.tap(find.text('Kasir').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gudang'));
    await tester.pumpAndSettle();

    expect(find.text('Cek barang di rak'), findsOneWidget);
    expect(find.byTooltip('Lengkapi'), findsOneWidget);
    expect(find.byTooltip('Jual'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('geser ke kiri/kanan memindah tab, geser di chip tetap menggulir', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final router = AppRouter.create();
    addTearDown(router.dispose);
    await tester.pumpWidget(_withCatalog(MaterialApp.router(theme: MirTheme.light, routerConfig: router)));
    router.go('/home');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(router.state.uri.path, '/home');

    // Jari ke kiri di area beranda -> tab berikutnya (Pesanan).
    await tester.fling(find.text('Siap melayani pembeli'), const Offset(-250, 0), 1200);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/orders');

    // Jari ke kanan -> kembali ke Beranda.
    await tester.fling(find.text('Pesanan online'), const Offset(250, 0), 1200);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/home');

    // Geser di atas chip kategori -> chip menggulir, tab tidak berubah.
    router.go('/sell');
    await tester.pumpAndSettle();
    await tester.drag(find.text('Semua'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/sell');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
