import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/utils/ean13.dart';

void main() {
  test('digit periksa cocok dengan barcode pabrik sungguhan', () {
    expect(isValidEan13('4006381333931'), isTrue);
    expect(isValidEan13('5901234123457'), isTrue);
    expect(isValidEan13('8991001000011'), isFalse); // contoh data, bukan EAN sah
    expect(isValidEan13('400638133393'), isFalse); // 12 digit
  });

  test('kode toko: awalan 20, unik per satuan, sah', () {
    expect(storeBarcodeFor(30), '2000000000305');
    expect(storeBarcodeFor(7), startsWith('20'));
    expect(storeBarcodeFor(7), isNot(storeBarcodeFor(8)));
    for (final id in [1, 7, 999, 1234567]) {
      expect(isValidEan13(storeBarcodeFor(id)), isTrue);
      expect(isStoreBarcode(storeBarcodeFor(id)), isTrue);
    }
    expect(isStoreBarcode('4006381333931'), isFalse); // barcode pabrik
  });

  test('pola garis: 95 modul, pembatas 101 di awal, tengah, akhir', () {
    final m = ean13Modules('4006381333931');
    expect(m.length, 95);
    String s(int a, int b) => m.sublist(a, b).map((x) => x ? '1' : '0').join();
    expect(s(0, 3), '101');
    expect(s(45, 50), '01010');
    expect(s(92, 95), '101');
  });
}
