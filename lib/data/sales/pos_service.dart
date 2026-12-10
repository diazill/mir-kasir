import '../api/mir_api.dart';
import '../mock/cart_controller.dart';
import '../mock/mock_data.dart';

/// Satu baris nota yang dikirim ke server: satuan + jumlah. Harga TIDAK dikirim (dihitung server).
class SaleLine {
  const SaleLine(this.productUnitId, this.qty);
  final int productUnitId;
  final double qty;

  Map<String, Object> toJson() => {'product_unit_id': productUnitId, 'qty': qty};
}

/// Simpan penjualan (Mode Kasir, online).
abstract interface class PosService {
  /// [idempotencyKey] sama untuk kirim ulang nota yang sama: server tidak mencatat dua kali.
  Future<Receipt> createSale({
    required List<SaleLine> lines,
    required PayMethod method,
    required String idempotencyKey,
    int? paidAmount,
    String? notes,
  });
}

class ApiPosService implements PosService {
  ApiPosService(this._api);
  final MirApi _api;

  @override
  Future<Receipt> createSale({
    required List<SaleLine> lines,
    required PayMethod method,
    required String idempotencyKey,
    int? paidAmount,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/pos/transactions',
      {
        'items': [for (final l in lines) l.toJson()],
        'payment_method': method.name, // tunai | transfer | qris
        'paid_amount': ?paidAmount,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('RESPON_TIDAK_VALID', 'Nota tersimpan, tetapi jawaban server tidak bisa dibaca.');
    }
    return receiptFromJson(data);
  }
}

double _num(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

String _qty(double q) => q % 1 == 0 ? q.toInt().toString() : q.toString().replaceAll('.', ',');

/// Struk dari nota resmi server (nomor, waktu, harga, total, kembalian).
Receipt receiptFromJson(Map<String, dynamic> j) {
  final method = PayMethod.values.where((m) => m.name == j['payment_method']).firstOrNull ?? PayMethod.tunai;
  final total = _num(j['total_amount']).round();
  final c = j['customer'];
  final customerName = c is Map ? c['name'] as String? : null;
  final customerId = c is Map ? c['id'] : null;
  return Receipt(
    number: (j['invoice_no'] as String?) ?? '-',
    time: DateTime.tryParse((j['occurred_at'] as String?) ?? '')?.toLocal() ?? DateTime.now(),
    customer: customerName == null || customerName.isEmpty ? walkIn : Customer('c$customerId', customerName),
    method: method,
    lines: [
      for (final i in (j['items'] as List? ?? const []))
        if (i is Map)
          ReceiptLine(
            (i['title'] as String?) ?? 'Barang',
            '${_qty(_num(i['qty']))} ${(i['unit_name'] as String?) ?? ''}'.trim(),
            _num(i['subtotal']).round(),
            price: i['price'] == null ? null : _num(i['price']).round(),
          ),
    ],
    total: total,
    paid: j['paid_amount'] == null ? total : _num(j['paid_amount']).round(),
    cashier: j['cashier_name'] as String?,
    cancelled: j['status'] == 'cancelled',
  );
}
