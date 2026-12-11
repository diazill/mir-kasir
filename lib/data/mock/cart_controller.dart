import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../core/utils/format.dart' as fmt;
import '../api/mir_api.dart';
import '../sales/pos_service.dart';
import 'mock_data.dart';

// SEMENTARA: state keranjang sederhana untuk tampilan.
// Ganti dengan Bloc/Riverpod setelah keputusan di docs/checklist-prd-03.md §0.

class CartLine {
  CartLine(this.product, this.unit, this.qty, {this.note = ''});

  /// Bisa diganti data terbaru saat katalog dimuat ulang (stok, harga pratinjau).
  Product product;
  ProductUnit unit;
  double qty;
  String note;

  int get subtotal => (unit.price * qty).round();

  /// Jumlah dalam satuan dasar stok (kg/pcs).
  double get baseQty => qty * unit.kgPerUnit;

  Map<String, Object?> toJson() => {'p': product.toJson(), 'u': unit.toJson(), 'q': qty, 'n': note};

  static CartLine? fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final p = j['p'];
    final u = j['u'];
    if (p is! Map<String, dynamic> || u is! Map<String, dynamic>) return null;
    final product = Product.fromJson(p);
    if (product.units.isEmpty) return null;
    final saved = ProductUnit.fromJson(u);
    final unit =
        product.units.where((x) => saved.id != null && x.id == saved.id).firstOrNull ??
        product.units.where((x) => x.name == saved.name).firstOrNull ??
        saved;
    final qty = (j['q'] as num?)?.toDouble() ?? 0;
    if (qty <= 0) return null;
    return CartLine(product, unit, qty, note: (j['n'] as String?) ?? '');
  }
}

enum PayMethod { tunai, transfer, qris, bon }

/// Cara bayar yang boleh dipakai sekarang (keputusan pemilik 7 Des 2026: tunai saja; QRIS menyusul).
const kEnabledPayMethods = {PayMethod.tunai};

extension PayMethodLabel on PayMethod {
  String get label => switch (this) {
    PayMethod.tunai => 'Tunai',
    PayMethod.transfer => 'Transfer',
    PayMethod.qris => 'QRIS',
    PayMethod.bon => 'Bon',
  };
}

/// Satu baris struk. [price] = harga per satuan dari server (null bila tidak ada).
class ReceiptLine {
  const ReceiptLine(this.name, this.qty, this.subtotal, {this.price});
  final String name;

  /// Jumlah + satuan, mis. "2 karung" atau "37,5 kg".
  final String qty;
  final int subtotal;
  final int? price;
}

/// Data struk: angka resmi dari server (POST /pos/transactions atau GET /pos/transactions/{id}).
class Receipt {
  Receipt({
    required this.number,
    required this.time,
    required this.customer,
    required this.method,
    required this.lines,
    required this.total,
    required this.paid,
    this.cashier,
    this.cancelled = false,
    this.training = false,
  });
  final String number;
  final DateTime time;
  final Customer customer;
  final PayMethod method;
  final List<ReceiptLine> lines;
  final int total;
  final int paid;
  final String? cashier;
  final bool cancelled;

  /// Struk mode latihan: tidak tersimpan di server, bukan bukti pembayaran.
  final bool training;

  int get change => paid > total ? paid - total : 0;
  int get unpaid => paid < total ? total - paid : 0;
}

/// Nota yang ditahan: pelanggan masih memilih barang, kasir melayani pelanggan lain dulu.
class HeldNote {
  HeldNote({required this.label, required this.lines, required this.heldAt, this.saleKey});
  final String label;
  final List<CartLine> lines;
  final DateTime heldAt;

  /// Kunci anti-dobel ikut ditahan: nota yang sempat dikirim saat sinyal putus tidak tercatat dua kali.
  final String? saleKey;

  int get previewTotal => lines.fold(0, (s, l) => s + l.subtotal);
  int get itemCount => lines.length;

  Map<String, Object?> toJson() => {
    'label': label,
    'at': heldAt.toIso8601String(),
    'key': saleKey,
    'lines': [for (final l in lines) l.toJson()],
  };

  static HeldNote? fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final lines = [for (final l in (j['lines'] as List? ?? const [])) ?CartLine.fromJson(l)];
    if (lines.isEmpty) return null;
    return HeldNote(
      label: (j['label'] as String?) ?? 'Pelanggan',
      lines: lines,
      heldAt: DateTime.tryParse((j['at'] as String?) ?? '') ?? DateTime.now(),
      saleKey: j['key'] as String?,
    );
  }
}

/// Tempat nota disimpan di HP supaya tidak hilang saat aplikasi ditutup atau HP mati.
abstract interface class CartStore {
  Future<String?> read();
  Future<void> write(String data);
}

/// Satu isian teks di kotak Hive `kasir_nota` ([key] `nota` = nota, `toko` = kepala struk).
class HiveCartStore implements CartStore {
  HiveCartStore({this.key = 'nota'});
  final String key;
  static const _boxName = 'kasir_nota';
  static Future<Box<String>>? _box;

  static Future<Box<String>> _open() => _box ??= Hive.openBox<String>(_boxName);

  @override
  Future<String?> read() async => (await _open()).get(key);

  @override
  Future<void> write(String data) async => (await _open()).put(key, data);
}

class MemoryCartStore implements CartStore {
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String data) async => this.data = data;
}

class CartController extends ChangeNotifier {
  CartController._();
  static final CartController instance = CartController._();

  final List<CartLine> lines = [];
  Customer customer = walkIn;
  PayMethod method = PayMethod.tunai;
  Receipt? lastReceipt;
  int _seq = 1;

  /// Nama/ciri pelanggan untuk nota berjalan (diisi saat nota ditahan lalu dilanjutkan).
  String? activeLabel;

  /// Nota yang sedang ditahan, urut dari yang paling lama.
  final List<HeldNote> held = [];

  /// Struk lokal tanpa server. Hanya untuk mode demo (`MIR_DEMO=true`) dan tes.
  /// Di aplikasi asli nota tidak boleh tampak "tersimpan" sebelum server menerimanya.
  static bool localReceipts = const bool.fromEnvironment('MIR_DEMO');

  /// Pengirim nota ke server (diisi di main.dart).
  PosService? pos;

  /// Kunci anti-dobel untuk nota yang sedang dibayar. Tetap sama saat simpan diulang
  /// (sinyal putus), diganti begitu isi nota berubah atau nota selesai.
  String? _saleKey;

  CartStore? _store;

  /// Nota asli yang disisihkan selama mode latihan; null = mode asli.
  ({List<CartLine> lines, List<HeldNote> held, String? label, String? key})? _stash;
  int _trainSeq = 1;

  /// Mode latihan (owner/admin, untuk tes dan demo): transaksi TIDAK dikirim ke server,
  /// stok dan riwayat tidak berubah, struk bernomor LATIHAN-xxxx. Tidak disimpan di HP:
  /// aplikasi dibuka lagi = mode asli.
  bool get training => _stash != null;

  /// Nyalakan mode latihan. Nota asli (berjalan dan ditahan) disisihkan, nota latihan mulai kosong.
  void startTraining() {
    if (training) return;
    _stash = (lines: List.of(lines), held: List.of(held), label: activeLabel, key: _saleKey);
    lines.clear();
    held.clear();
    activeLabel = null;
    _saleKey = null;
    customer = walkIn;
    method = PayMethod.tunai;
    lastReceipt = null;
    _trainSeq = 1;
    super.notifyListeners();
  }

  /// Matikan mode latihan: nota latihan dibuang, nota asli kembali seperti semula.
  void stopTraining() {
    final st = _stash;
    if (st == null) return;
    _stash = null;
    lines
      ..clear()
      ..addAll(st.lines);
    held
      ..clear()
      ..addAll(st.held);
    activeLabel = st.label;
    _saleKey = st.key;
    customer = walkIn;
    method = PayMethod.tunai;
    if (lastReceipt?.training ?? false) lastReceipt = null;
    super.notifyListeners();
  }

  /// Pasang penyimpanan HP lalu muat nota yang tersimpan (dipanggil sekali di main.dart).
  Future<void> attachStore(CartStore store) async {
    _store = store;
    try {
      final raw = await store.read();
      if (raw != null && raw.isNotEmpty) _restore(jsonDecode(raw));
    } catch (_) {
      // Data rusak: mulai dengan nota kosong, jangan sampai aplikasi gagal dibuka.
    }
    super.notifyListeners();
  }

  void _restore(Object? j) {
    if (j is! Map<String, dynamic>) return;
    lines
      ..clear()
      ..addAll([for (final l in (j['lines'] as List? ?? const [])) ?CartLine.fromJson(l)]);
    activeLabel = j['label'] as String?;
    _saleKey = lines.isEmpty ? null : j['key'] as String?;
    held
      ..clear()
      ..addAll([for (final h in (j['held'] as List? ?? const [])) ?HeldNote.fromJson(h)]);
  }

  Map<String, Object?> _toJson() => {
    'v': 1,
    'lines': [for (final l in lines) l.toJson()],
    'label': activeLabel,
    'key': _saleKey,
    'held': [for (final h in held) h.toJson()],
  };

  void _save() {
    final s = _store;
    // Mode latihan: nota latihan tidak pernah ditulis ke HP (nota asli di penyimpanan tetap utuh).
    if (s == null || training) return;
    s.write(jsonEncode(_toJson())).catchError((_) {});
  }

  /// Simpan nota ke server (`POST /pos/transactions` + Idempotency-Key).
  /// Yang dikirim hanya satuan, jumlah, cara bayar, dan uang diterima; harga dan total dari server.
  Future<Receipt> submit({required int paid}) async {
    if (!localReceipts && !training) {
      final service = pos;
      if (service == null) {
        throw const ApiException('BELUM_TERSAMBUNG', 'Penyimpanan nota belum tersambung di aplikasi ini.');
      }
      if (!kEnabledPayMethods.contains(method)) {
        throw ApiException('CARA_BAYAR_BELUM_ADA', 'Pembayaran ${method.label} belum bisa dipakai. Pakai tunai.');
      }
      final missing = lines.where((l) => l.unit.id == null).map((l) => l.product.name).toList();
      if (missing.isNotEmpty) {
        throw ApiException(
          'BARANG_BELUM_SINKRON',
          'Data ${missing.join(', ')} belum lengkap di HP ini, jadi nota belum bisa disimpan. '
              'Hapus barang itu lalu scan barcode-nya, atau keluar dan masuk lagi dengan kode perangkat.',
        );
      }
      if (_saleKey == null) {
        _saleKey = newIdempotencyKey();
        // Kunci ikut tersimpan di HP: aplikasi tertutup saat menunggu jawaban server → kirim ulang aman.
        _save();
      }
      final r = await service.createSale(
        lines: [for (final l in lines) SaleLine(l.unit.id!, l.qty)],
        method: method,
        idempotencyKey: _saleKey!,
        paidAmount: method == PayMethod.tunai ? paid : null,
        notes: _notes,
      );
      lastReceipt = r;
      clear();
      return r;
    }
    await Future.delayed(Duration(milliseconds: training ? 500 : 900));
    final r = Receipt(
      number: training
          ? 'LATIHAN-${(_trainSeq++).toString().padLeft(4, '0')}'
          : 'TRX-${(_seq++).toString().padLeft(4, '0')}',
      training: training,
      time: DateTime.now(),
      customer: customer,
      method: method,
      lines: [
        for (final l in lines)
          ReceiptLine(l.product.name, '${_fmtQty(l.qty)} ${l.unit.name}', l.subtotal, price: l.unit.price),
      ],
      total: previewTotal,
      paid: paid,
    );
    lastReceipt = r;
    clear();
    return r;
  }

  /// Catatan per barang digabung jadi catatan nota (server menyimpan satu catatan per nota).
  String? get _notes {
    final n = [
      if (activeLabel != null) 'Pelanggan: $activeLabel',
      for (final l in lines)
        if (l.note.trim().isNotEmpty) '${l.product.name}: ${l.note.trim()}',
    ];
    return n.isEmpty ? null : n.join('; ');
  }

  /// Isi nota berubah = nota lain: kunci anti-dobel baru.
  @override
  void notifyListeners() {
    _saleKey = null;
    _notifyKeepKey();
  }

  /// Simpan dan beri tahu layar tanpa mengganti kunci anti-dobel (isi yang dikirim tidak berubah).
  void _notifyKeepKey() {
    _save();
    super.notifyListeners();
  }

  static String _fmtQty(double q) => q % 1 == 0 ? q.toInt().toString() : q.toString().replaceAll('.', ',');

  int get itemCount => lines.length;
  bool get isEmpty => lines.isEmpty;

  /// Pratinjau saja. Server menghitung ulang saat transaksi disimpan.
  int get previewTotal => lines.fold(0, (s, l) => s + l.subtotal);

  // ---------------------------------------------------------------- stok

  double _usedBase(String productId, {CartLine? except}) =>
      lines.where((l) => l.product.id == productId && !identical(l, except)).fold(0.0, (s, l) => s + l.baseQty);

  /// Null = jumlah [qty] satuan [u] boleh masuk nota (menggantikan [line] bila ada).
  /// Selain itu pesan untuk kasir. Stok belum diketahui (katalog publik) tidak dibatasi.
  String? stockProblem(Product p, ProductUnit u, double qty, {CartLine? line}) {
    if (!p.stockKnown) return null;
    final others = _usedBase(p.id, except: line);
    if (others + qty * u.kgPerUnit <= p.stockKg + 1e-9) return null;
    if (p.stockKg <= 0) return 'Stok ${p.name} habis.';
    final inNote = others > 0 ? ' ${fmt.qty(others)} ${p.baseUnitName} sudah ada di nota.' : '';
    return 'Stok ${p.name} tinggal ${p.stockLabel}.$inNote';
  }

  /// Jumlah di nota melebihi stok terakhir yang diketahui (data berubah, atau ditolak server).
  bool overStock(CartLine l) => l.product.stockKnown && _usedBase(l.product.id) > l.product.stockKg + 1e-9;

  bool get hasOverStock => lines.any(overStock);

  /// Server menolak karena `STOK_TIDAK_CUKUP`: pakai angka stok dari server untuk barang itu.
  /// True bila ada baris nota yang ditandai.
  bool applyServerStock(ApiException e) {
    if (e.code != 'STOK_TIDAK_CUKUP') return false;
    final id = e.details?['product_id'];
    final available = double.tryParse('${e.details?['available']}');
    if (id is! num || available == null) return false;
    var hit = false;
    for (final l in lines) {
      if (l.product.id == 'p${id.toInt()}') {
        l.product = l.product.copyWith(stockKg: available, stockKnown: true);
        hit = true;
      }
    }
    if (hit) _notifyKeepKey();
    return hit;
  }

  /// Katalog dimuat ulang: stok dan harga pratinjau di nota (dan nota ditahan) ikut data terbaru.
  void refreshProducts(List<Product> fresh) {
    if (fresh.isEmpty) return;
    final byId = {for (final p in fresh) p.id: p};
    var changed = false;
    void apply(CartLine l) {
      final p = byId[l.product.id];
      if (p == null || identical(p, l.product)) return;
      final u = l.unit.id != null
          ? p.units.where((x) => x.id == l.unit.id).firstOrNull
          : p.units.where((x) => x.name == l.unit.name).firstOrNull;
      // Katalog publik tidak punya id satuan: jangan timpa data login yang lebih lengkap.
      if (u == null) return;
      l
        ..product = p
        ..unit = u;
      changed = true;
    }

    lines.forEach(apply);
    for (final h in held) {
      h.lines.forEach(apply);
    }
    if (changed) _notifyKeepKey();
  }

  // ---------------------------------------------------------------- ubah isi

  /// Tambah [qty] satuan [unit]. Null = berhasil; selain itu pesan (stok tidak cukup), nota tidak berubah.
  String? add(Product p, ProductUnit unit, double qty) {
    final existing = lines.where((l) => l.product.id == p.id && l.unit.name == unit.name).firstOrNull;
    final problem = stockProblem(p, unit, qty + (existing?.qty ?? 0), line: existing);
    if (problem != null) return problem;
    if (existing != null) {
      existing
        ..product = p
        ..qty += qty;
    } else {
      lines.add(CartLine(p, unit, qty));
    }
    notifyListeners();
    return null;
  }

  /// Ubah jumlah. Mengurangi selalu boleh; menambah dibatasi stok (pesan dikembalikan).
  String? setQty(CartLine line, double qty) {
    if (qty <= 0) {
      lines.remove(line);
      notifyListeners();
      return null;
    }
    if (qty > line.qty) {
      final problem = stockProblem(line.product, line.unit, qty, line: line);
      if (problem != null) return problem;
    }
    line.qty = qty;
    notifyListeners();
    return null;
  }

  String? setUnit(CartLine line, ProductUnit unit) {
    final problem = stockProblem(line.product, unit, 1, line: line);
    if (problem != null) return problem;
    line.unit = unit;
    line.qty = 1;
    notifyListeners();
    return null;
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

  /// Kosongkan nota berjalan (nota ditahan tetap ada).
  void clear() {
    lines.clear();
    customer = walkIn;
    method = PayMethod.tunai;
    activeLabel = null;
    notifyListeners();
  }

  /// Keluar akun: nota berjalan dan semua nota ditahan dihapus.
  void clearAll() {
    _stash = null;
    held.clear();
    clear();
  }

  // ---------------------------------------------------------------- nota ditahan

  /// "Pelanggan N" dengan N terkecil yang belum dipakai.
  String nextLabel() {
    final used = {activeLabel, for (final h in held) h.label};
    var n = 1;
    while (used.contains('Pelanggan $n')) {
      n++;
    }
    return 'Pelanggan $n';
  }

  /// Tahan nota berjalan (pelanggan masih memilih). Nota berjalan jadi kosong untuk pelanggan berikutnya.
  /// Mengembalikan nama nota yang ditahan, atau null bila nota kosong.
  String? hold({String? label}) {
    if (lines.isEmpty) return null;
    final name = (label != null && label.trim().isNotEmpty) ? label.trim() : (activeLabel ?? nextLabel());
    held.add(HeldNote(label: name, lines: List.of(lines), heldAt: DateTime.now(), saleKey: _saleKey));
    lines.clear();
    customer = walkIn;
    method = PayMethod.tunai;
    activeLabel = null;
    _saleKey = null;
    _notifyKeepKey();
    return name;
  }

  /// Lanjutkan nota yang ditahan. Nota berjalan yang belum kosong ikut ditahan dulu;
  /// namanya dikembalikan untuk pemberitahuan.
  String? resume(HeldNote note) {
    if (!held.contains(note)) return null;
    final parked = hold();
    held.remove(note);
    lines
      ..clear()
      ..addAll(note.lines);
    activeLabel = note.label;
    _saleKey = note.saleKey;
    _notifyKeepKey();
    return parked;
  }

  /// Hapus nota yang ditahan (pelanggan batal membeli).
  void discardHeld(HeldNote note) {
    if (held.remove(note)) _notifyKeepKey();
  }
}
