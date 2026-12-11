import 'package:intl/intl.dart';

import '../../core/printing/escpos.dart';
import '../../core/utils/format.dart' as fmt;
import '../mock/cart_controller.dart';
import '../mock/mock_data.dart' show walkIn;
import 'store_info.dart';

String _rp(int v) => 'Rp ${fmt.qty(v)}';

/// Struk penjualan untuk printer thermal (ESC/POS). Kertas 80 mm = 48 huruf, 58 mm = 32 huruf.
/// [copy] = cetak ulang: ditandai "SALINAN" supaya tidak dikira nota baru.
List<int> receiptBytes(Receipt r, {required StoreInfo store, bool copy = false, int dotsPerLine = 576}) {
  final p = EscPos(dotsPerLine: dotsPerLine, charsPerLine: dotsPerLine >= 576 ? 48 : 32)..init();

  // Kepala: nama toko, alamat, telepon.
  p
    ..align(PosAlign.center)
    ..bold(true)
    ..size(height: 2)
    ..wrapped(store.name, maxLines: 2)
    ..size()
    ..bold(false);
  if (store.address != null) p.wrapped(store.address!, maxLines: 3);
  if (store.phone != null) p.line('Telp ${store.phone}');
  if (copy) {
    p
      ..feed(1)
      ..bold(true)
      ..line('*** SALINAN / CETAK ULANG ***')
      ..bold(false);
  }
  if (r.training) {
    p
      ..feed(1)
      ..bold(true)
      ..size(height: 2)
      ..line('*** LATIHAN ***')
      ..size()
      ..line('BUKAN BUKTI PEMBAYARAN')
      ..bold(false);
  }
  if (r.cancelled) {
    p
      ..bold(true)
      ..line('*** NOTA DIBATALKAN ***')
      ..bold(false);
  }

  // Data nota.
  p
    ..align(PosAlign.left)
    ..rule()
    ..cols('No', r.number)
    ..cols('Waktu', DateFormat('dd/MM/yyyy HH.mm').format(r.time));
  if (r.cashier != null && r.cashier!.isNotEmpty) p.cols('Kasir', r.cashier!);
  if (r.customer.id != walkIn.id) p.cols('Pelanggan', r.customer.name);
  p.rule();

  // Barang.
  for (final l in r.lines) {
    p.wrapped(l.name, maxLines: 2);
    final detail = l.price == null ? '  ${l.qty}' : '  ${l.qty} x ${fmt.qty(l.price!)}';
    p.cols(detail, fmt.qty(l.subtotal));
  }
  p.rule();

  // Total dan pembayaran.
  p
    ..bold(true)
    ..cols('TOTAL', _rp(r.total))
    ..bold(false)
    ..cols('Bayar (${r.method.label})', _rp(r.paid));
  if (r.change > 0) p.cols('Kembalian', _rp(r.change));
  if (r.unpaid > 0) p.cols('Sisa (bon)', _rp(r.unpaid));
  p
    ..rule()
    ..align(PosAlign.center)
    ..wrapped(store.footer, maxLines: 3);
  if (r.training) {
    p
      ..bold(true)
      ..line('*** LATIHAN - TIDAK TERCATAT ***')
      ..bold(false);
  }
  if (copy) p.line('Dicetak ${DateFormat('dd/MM/yyyy HH.mm').format(DateTime.now())}');
  // Jarak untuk menyobek kertas.
  p.feed(4);
  return p.bytes;
}
