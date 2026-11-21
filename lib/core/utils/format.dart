import 'package:intl/intl.dart';

final NumberFormat _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
final NumberFormat _number = NumberFormat.decimalPattern('id_ID');

String rupiah(num value) => _rupiah.format(value);

/// Angka dengan pemisah ribuan, desimal hanya bila perlu (1,5 kg).
String qty(num value) => _number.format(value);

String jam(DateTime t) => '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

/// Rupiah ringkas untuk ruang sempit: (954, 'rb'), (1,17, 'jt').
(String, String) rupiahShort(num v) {
  if (v >= 1000000) return (NumberFormat('#,##0.##', 'id_ID').format(v / 1000000), 'jt');
  if (v >= 1000) return (NumberFormat('#,##0', 'id_ID').format(v / 1000), 'rb');
  return (qty(v), '');
}
