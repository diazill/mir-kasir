import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/data/warehouse/demo_warehouse_service.dart';
import 'package:mirkasir/data/warehouse/warehouse_cubit.dart';
import 'package:mirkasir/data/warehouse/warehouse_models.dart';

class _Counting extends DemoWarehouseService {
  _Counting() : super(delay: Duration.zero);
  int fetches = 0;

  @override
  Future<List<WhProduct>> fetchProducts() {
    fetches++;
    return super.fetchProducts();
  }
}

void main() {
  test('stok dimuat ulang hanya bila data sudah lebih tua dari batas', () async {
    final s = _Counting();
    final c = WarehouseCubit(s);

    c.refreshIfStale(); // belum pernah dimuat → muat
    await c.stream.firstWhere((x) => x.status == WhStatus.ready);
    expect(s.fetches, 1);
    expect(c.state.loadedAt, isNotNull);

    c.refreshIfStale(); // baru saja dimuat → tidak memuat lagi
    expect(s.fetches, 1);

    c.refreshIfStale(maxAge: Duration.zero); // sudah basi → muat ulang, data lama tetap ada
    expect(c.state.status, WhStatus.loading);
    expect(c.state.products, isNotEmpty);
    await c.stream.firstWhere((x) => x.status == WhStatus.ready);
    expect(s.fetches, 2);
    await c.close();
  });
}
