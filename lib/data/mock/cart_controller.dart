import 'package:flutter/foundation.dart';

import '../api/mir_api.dart';
import 'mock_data.dart';

// SEMENTARA: state keranjang sederhana untuk tampilan.
// Ganti dengan Bloc/Riverpod setelah keputusan di docs/checklist-prd-03.md §0.

class CartLine {
  CartLine(this.product, this.unit, this.qty);
  final Product product;
  ProductUnit unit;
  double qty;
  String note = '';

  int get subtotal => (unit.price * qty).round();
}

enum PayMethod { tunai, transfer, qris, bon }

extension PayMethodLabel on PayMethod {
  String get label => switch (this) {
    PayMethod.tunai => 'Tunai',
    PayMethod.transfer => 'Transfer',
    PayMethod.qris => 'QRIS',
    PayMethod.bon => 'Bon',
  };
}

/// Data struk. Nanti diisi dari respons POST /pos/transactions (angka resmi server).
class Receipt {
  Receipt({
    required this.number,
    required this.time,
    required this.customer,
    required this.method,
    required this.lines,
    required this.total,
    required this.paid,
  });
  final String number;
  final DateTime time;
  final Customer customer;
  final PayMethod method;
  final List<(String name, String qty, int subtotal)> lines;
  final int total;
  final int paid;

  int get change => paid > total ? paid - total : 0;
  int get unpaid => paid < total ? total - paid : 0;
}

class CartController extends ChangeNotifier {
  CartController._();
  static final CartController instance = CartController._();

  final List<CartLine> lines = [];
  Customer customer = walkIn;
  PayMethod method = PayMethod.tunai;
  Receipt? lastReceipt;
  int _seq = 1;

  /// Struk lokal tanpa server. Hanya untuk mode demo (`MIR_DEMO=true`) dan tes.
  /// Di aplikasi asli nota tidak boleh tampak "tersimpan" sebelum server menerimanya.
  static bool localReceipts = const bool.fromEnvironment('MIR_DEMO');

  /// TODO(POS-03): POST /pos/transactions dengan Idempotency-Key.
  /// Kirim product_unit_id, jumlah, cara bayar, uang diterima. Bukan harga.
  Future<Receipt> submit({required int paid}) async {
    if (!localReceipts) {
      throw const ApiException(
        'BELUM_TERSAMBUNG',
        'Nota belum bisa disimpan: penyimpanan nota ke server belum tersambung di aplikasi ini.',
      );
    }
    await Future.delayed(const Duration(milliseconds: 900));
    final r = Receipt(
      number: 'TRX-${(_seq++).toString().padLeft(4, '0')}',
      time: DateTime.now(),
      customer: customer,
      method: method,
      lines: [for (final l in lines) (l.product.name, '${_fmtQty(l.qty)} ${l.unit.name}', l.subtotal)],
      total: previewTotal,
      paid: paid,
    );
    lastReceipt = r;
    clear();
    return r;
  }

  static String _fmtQty(double q) => q % 1 == 0 ? q.toInt().toString() : q.toString().replaceAll('.', ',');

  int get itemCount => lines.length;
  bool get isEmpty => lines.isEmpty;

  /// Pratinjau saja. Server menghitung ulang saat transaksi disimpan.
  int get previewTotal => lines.fold(0, (s, l) => s + l.subtotal);

  void add(Product p, ProductUnit unit, double qty) {
    final existing = lines.where((l) => l.product.id == p.id && l.unit.name == unit.name).firstOrNull;
    if (existing != null) {
      existing.qty += qty;
    } else {
      lines.add(CartLine(p, unit, qty));
    }
    notifyListeners();
  }

  void setQty(CartLine line, double qty) {
    if (qty <= 0) {
      lines.remove(line);
    } else {
      line.qty = qty;
    }
    notifyListeners();
  }

  void setUnit(CartLine line, ProductUnit unit) {
    line.unit = unit;
    line.qty = 1;
    notifyListeners();
  }

  void setNote(CartLine line, String note) {
    line.note = note;
    notifyListeners();
  }

  void remove(CartLine line) {
    lines.remove(line);
    notifyListeners();
  }

  void insertAt(int index, CartLine line) {
    lines.insert(index.clamp(0, lines.length), line);
    notifyListeners();
  }

  void setCustomer(Customer c) {
    customer = c;
    if (c.id == walkIn.id && method == PayMethod.bon) method = PayMethod.tunai;
    notifyListeners();
  }

  void setMethod(PayMethod m) {
    method = m;
    notifyListeners();
  }

  void clear() {
    lines.clear();
    customer = walkIn;
    method = PayMethod.tunai;
    notifyListeners();
  }
}
