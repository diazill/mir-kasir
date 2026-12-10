import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/data/catalog/catalog_cubit.dart';
import 'package:mirkasir/data/catalog/catalog_source.dart';
import 'package:mirkasir/data/mock/cart_controller.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_service.dart';
import 'package:mirkasir/presentation/screens/sell/kasir_scan_screen.dart';

/// Tanpa kamera (Windows): scanner USB = mengetik barcode + Enter di kolom yang selalu aktif.
Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  CartController.instance.clear();
  addTearDown(CartController.instance.clear);
  await tester.pumpWidget(
    RepositoryProvider<WarehouseService>(
      create: (_) => DemoWarehouseService(delay: Duration.zero),
      child: BlocProvider(
        create: (_) => CatalogCubit(const MockCatalogSource())..load(),
        child: MaterialApp(
          theme: MirTheme.light,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const KasirScanScreen(),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _scan(WidgetTester t, String code) async {
  await t.enterText(find.byType(TextField), code);
  await t.testTextInput.receiveAction(TextInputAction.done);
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('scan masuk daftar; scan lagi → jumlah 2; total ikut', (tester) async {
    await _pump(tester);
    expect(find.text('Belum ada barang'), findsOneWidget);
    expect(find.textContaining('Scanner USB'), findsOneWidget);

    await _scan(tester, '8991001000011'); // Bekatul, per Kg
    expect(find.text('Bekatul'), findsOneWidget);
    expect(find.text('1 barang'), findsOneWidget);
    expect(CartController.instance.lines.single.qty, 1);

    await _scan(tester, '8991001000011'); // scanner USB: scan dua kali memang disengaja
    expect(CartController.instance.lines.single.qty, 2);
    expect(find.textContaining('Lihat nota · Rp'), findsOneWidget);

    await _scan(tester, '8991004000015'); // Pakan Ayam Petelur, per Karung
    expect(find.text('2 barang'), findsOneWidget);
    // Yang terakhir di-scan di paling atas.
    expect(find.text('Pakan Ayam Petelur'), findsOneWidget);
    expect(CartController.instance.lines.last.product.name, 'Pakan Ayam Petelur');
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('barcode tak dikenal → pesan merah, daftar tetap', (tester) async {
    await _pump(tester);
    await _scan(tester, '1234567890');
    expect(find.textContaining('belum terdaftar'), findsOneWidget);
    expect(CartController.instance.isEmpty, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('tombol + / − di baris; jumlah 1 lalu − → baris terhapus', (tester) async {
    await _pump(tester);
    await _scan(tester, '8991001000011');
    await tester.tap(find.byTooltip('Tambah Bekatul'));
    await tester.pump();
    expect(CartController.instance.lines.single.qty, 2);
    await tester.tap(find.byTooltip('Kurangi Bekatul'));
    await tester.pump();
    await tester.tap(find.byTooltip('Hapus Bekatul'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(CartController.instance.isEmpty, isTrue);
    expect(find.text('Belum ada barang'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('lembar daftar: geser turun → kamera lebih luas, geser naik → daftar penuh, ketuk kepala → sedang', (
    tester,
  ) async {
    await _pump(tester);
    await _scan(tester, '8991001000011');
    double top() => tester.getTopLeft(find.text('Barang di-scan')).dy;
    final mid = top();

    await tester.drag(find.text('Barang di-scan'), const Offset(0, 400));
    await tester.pumpAndSettle();
    final low = top();
    expect(low, greaterThan(mid + 200));
    // Tombol Lihat nota tetap terlihat saat lembar kecil.
    expect(find.textContaining('Lihat nota'), findsOneWidget);

    await tester.drag(find.text('Barang di-scan'), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(top(), lessThan(mid - 150));

    await tester.tap(find.text('Barang di-scan'));
    await tester.pumpAndSettle();
    expect((top() - mid).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
