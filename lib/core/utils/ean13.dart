/// EAN-13 untuk barcode toko (barang tanpa barcode pabrik).
///
/// Awalan 20–29 disediakan GS1 untuk kode internal toko, jadi tidak pernah
/// bentrok dengan barcode pabrik. Kode MirKasir: `2` + `0` + id satuan produk
/// (10 digit) + digit periksa. Id satuan unik di server → kode juga unik
/// (server tetap menolak bila ternyata sudah dipakai).
library;

/// Digit periksa EAN-13 untuk 12 digit pertama.
int ean13CheckDigit(String first12) {
  assert(first12.length == 12 && RegExp(r'^\d{12}$').hasMatch(first12));
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final d = first12.codeUnitAt(i) - 48;
    sum += i.isEven ? d : d * 3;
  }
  return (10 - sum % 10) % 10;
}

bool isValidEan13(String code) =>
    RegExp(r'^\d{13}$').hasMatch(code) && ean13CheckDigit(code.substring(0, 12)) == code.codeUnitAt(12) - 48;

/// Kode toko untuk satuan produk [productUnitId], mis. 30 → `2000000000301`.
String storeBarcodeFor(int productUnitId) {
  assert(productUnitId > 0 && productUnitId < 10000000000);
  final body = '20${productUnitId.toString().padLeft(10, '0')}';
  return '$body${ean13CheckDigit(body)}';
}

/// Barcode buatan toko (awalan 2, EAN-13 sah).
bool isStoreBarcode(String? code) => code != null && code.startsWith('2') && isValidEan13(code);

// Pola modul EAN-13: L (ganjil), G (genap), R (kanan).
const _l = [
  '0001101',
  '0011001',
  '0010011',
  '0111101',
  '0100011',
  '0110001',
  '0101111',
  '0111011',
  '0110111',
  '0001011',
];
const _g = [
  '0100111',
  '0110011',
  '0011011',
  '0100001',
  '0011101',
  '0111001',
  '0000101',
  '0010001',
  '0001001',
  '0010111',
];
const _r = [
  '1110010',
  '1100110',
  '1101100',
  '1000010',
  '1011100',
  '1001110',
  '1010000',
  '1000100',
  '1001000',
  '1110100',
];
const _parity = ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'];

/// 95 modul (true = garis hitam) untuk menggambar EAN-13.
List<bool> ean13Modules(String code) {
  assert(isValidEan13(code));
  final d = [for (final c in code.codeUnits) c - 48];
  final b = StringBuffer('101');
  final parity = _parity[d[0]];
  for (var i = 1; i <= 6; i++) {
    b.write(parity[i - 1] == 'L' ? _l[d[i]] : _g[d[i]]);
  }
  b.write('01010');
  for (var i = 7; i <= 12; i++) {
    b.write(_r[d[i]]);
  }
  b.write('101');
  return [for (final c in b.toString().codeUnits) c == 49];
}
