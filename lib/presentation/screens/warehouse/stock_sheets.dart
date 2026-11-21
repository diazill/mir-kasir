import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import 'warehouse_widgets.dart';

Future<StockResult?> _openSheet(BuildContext context, Widget child) => showModalBottomSheet<StockResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // Form: jangan tertutup karena geser/ketuk luar; tutup lewat tombol ✕ (dengan konfirmasi).
  isDismissible: false,
  enableDrag: false,
  backgroundColor: MirPalette.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (_) => BlocProvider.value(value: context.read<WarehouseCubit>(), child: child),
);

void _toast(BuildContext context, String text) {
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Isi hasil hitung fisik (opname). Hasil langsung berlaku dan tercatat.
Future<void> showStockCountSheet(BuildContext context, WhProduct product) async {
  final r = await _openSheet(context, _CountSheet(product: product));
  if (r != null && context.mounted) {
    _toast(context, 'Stok ${product.title} jadi ${qtyUnit(r.currentStock, r.baseUnitName)}');
  }
}

/// Koreksi ± (rusak, hilang, susut, …).
Future<void> showStockAdjustSheet(BuildContext context, WhProduct product) async {
  final r = await _openSheet(context, _AdjustSheet(product: product));
  if (r != null && context.mounted) {
    _toast(context, 'Stok ${product.title} jadi ${qtyUnit(r.currentStock, r.baseUnitName)}');
  }
}

/// Kerangka bersama kedua lembar: isi bergulir + tombol simpan di bawah.
class _SheetScaffold extends StatelessWidget {
  const _SheetScaffold({required this.header, required this.body, required this.footer});
  final Widget header;
  final List<Widget> body;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(MirSpace.s16, 10, MirSpace.s8, 0), child: header),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s8, MirSpace.s16, MirSpace.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              MirSpace.s16,
              0,
              MirSpace.s16,
              MirSpace.s16 + MediaQuery.paddingOf(context).bottom,
            ),
            child: footer,
          ),
        ],
      ),
    );
  }
}

class _ReasonChips extends StatelessWidget {
  const _ReasonChips({required this.options, required this.value, required this.onChanged});
  final List<StockReason> options;
  final StockReason value;
  final ValueChanged<StockReason> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: MirSpace.s8,
      runSpacing: MirSpace.s8,
      children: [
        for (final r in options)
          ChoiceChip(label: Text(r.label), selected: value == r, onSelected: (_) => onChanged(r)),
      ],
    );
  }
}

Widget _label(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: MirSpace.s16, bottom: MirSpace.s8),
  child: Text(text, style: MirType.bodyStrong.copyWith(color: Theme.of(context).colorScheme.onSurface)),
);

/// Baris ringkasan "label ……… nilai".
Widget _kv(BuildContext context, String k, String v, {bool big = false, Color? color}) {
  final cs = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(k, style: MirType.body.copyWith(color: cs.onSurfaceVariant)),
        ),
        Text(v, style: (big ? MirType.numberM : MirType.bodyStrong).copyWith(color: color ?? cs.onSurface)),
      ],
    ),
  );
}

String _signed(double v, String unit) =>
    v == 0 ? '0 ${unit.toLowerCase()}' : '${v > 0 ? '+' : '−'}${qtyUnit(v.abs(), unit)}';

// ───────────────────────── Isi hasil hitung ─────────────────────────

class _CountSheet extends StatefulWidget {
  const _CountSheet({required this.product});
  final WhProduct product;

  @override
  State<_CountSheet> createState() => _CountSheetState();
}

class _CountSheetState extends State<_CountSheet> {
  late final WhProduct p = widget.product;

  /// Kemasan besar dulu (karung), satuan dasar terakhir (kg lepasan).
  late final List<WhUnit> _units = [
    ...(p.units.where((u) => !u.isBase && u.conversionQty > 1).toList()
      ..sort((a, b) => b.conversionQty.compareTo(a.conversionQty))),
    if (p.baseUnit != null) p.baseUnit!,
  ];
  late final Map<int, double> _counts = {for (final u in _units) u.id: 0};

  /// Stok yang terlihat saat lembar dibuka → `expected_base_qty`.
  late final double _expected = p.currentStock;
  late StockReason _reason = p.stockEmpty ? StockReason.initial : StockReason.miscount;
  final _note = TextEditingController();

  /// Satu kunci untuk satu hitungan; dipakai ulang saat coba lagi.
  String _key = newIdempotencyKey();
  bool _touched = false;
  bool _busy = false;
  String? _error;

  double get _total => _units.fold(0, (s, u) => s + (_counts[u.id] ?? 0) * (u.isBase ? 1 : u.conversionQty));

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy) return;
    if (_touched && !await confirmDiscard(context)) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_reason.needsNote && _note.text.trim().isEmpty) {
      setState(() => _error = 'Tulis catatan untuk alasan "Lainnya".');
      return;
    }
    if (_total == 0 && _expected > 0) {
      final ok = await showMirConfirm(
        context,
        title: 'Kosongkan stok?',
        message: 'Stok ${p.title} akan jadi 0 (sekarang ${qtyUnit(_expected, p.baseUnitName)}).',
        confirmLabel: 'Ya, kosongkan',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final cubit = context.read<WarehouseCubit>();
    try {
      final r = await cubit.service.opname(
        productId: p.id,
        countedBaseQty: _total,
        expectedBaseQty: _expected,
        reason: _reason,
        notes: _note.text,
        idempotencyKey: _key,
      );
      cubit.applyStock(r);
      if (mounted) Navigator.pop(context, r);
    } on ApiException catch (e) {
      // Bukan masalah jaringan: permintaan ditolak → hitungan berikutnya kunci baru.
      if (!e.isNetwork) _key = newIdempotencyKey();
      if (mounted) {
        HapticFeedback.heavyImpact();
        setState(() {
          _busy = false;
          _error = e.isNetwork ? '${e.message} Tekan Simpan lagi; tidak akan tercatat dua kali.' : e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = _total;
    final diff = total - _expected;
    final hasBig = _units.length > 1;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _SheetScaffold(
        header: WhSheetHeader(title: 'Isi hasil hitung', subtitle: p.title, onClose: _close),
        body: [
          Text('Hitung yang ada di rak sekarang.', style: MirType.body.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: MirSpace.s12),
          for (final u in _units) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(MirSpace.s12, 8, 8, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: MirPalette.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u.isBase ? (hasBig ? '${u.name} lepasan' : u.name) : '${u.name} utuh',
                          style: MirType.bodyStrong.copyWith(color: cs.onSurface),
                        ),
                        Text(
                          u.isBase
                              ? (u.allowDecimal ? 'boleh pecahan' : 'satuan dasar')
                              : 'isi ${qtyUnit(u.conversionQty, p.baseUnitName)}',
                          style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  WhCounter(
                    label: u.isBase ? '${u.name} lepasan' : '${u.name} utuh',
                    value: _counts[u.id] ?? 0,
                    allowDecimal: u.isBase && u.allowDecimal,
                    onChanged: _busy
                        ? (_) {}
                        : (v) => setState(() {
                            _counts[u.id] = v;
                            _touched = true;
                            _error = null;
                          }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: MirSpace.s8),
          ],
          const SizedBox(height: MirSpace.s4),
          Container(
            padding: const EdgeInsets.all(MirSpace.s12),
            decoration: BoxDecoration(color: MirPalette.green50, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                _kv(context, 'Stok di sistem', qtyUnit(_expected, p.baseUnitName)),
                _kv(context, 'Hasil hitung', qtyUnit(total, p.baseUnitName), big: true),
                if (_touched)
                  _kv(
                    context,
                    'Selisih',
                    _signed(diff, p.baseUnitName),
                    color: diff < 0 ? MirPalette.dangerText : MirPalette.okText,
                  ),
              ],
            ),
          ),
          _label(context, 'Alasan'),
          _ReasonChips(
            options: const [StockReason.initial, StockReason.miscount, StockReason.shrinkage, StockReason.other],
            value: _reason,
            onChanged: (r) => setState(() {
              _reason = r;
              _error = null;
            }),
          ),
          const SizedBox(height: MirSpace.s12),
          TextField(
            controller: _note,
            enabled: !_busy,
            maxLength: 200,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: _reason.needsNote ? 'Catatan (wajib)' : 'Catatan (opsional)',
              hintText: 'mis. rak depan',
              counterText: '',
            ),
          ),
          if (_error != null) ...[const SizedBox(height: MirSpace.s12), WhInlineMessage(text: _error!)],
        ],
        footer: MirPrimaryButton(
          label: _touched ? 'Simpan · stok jadi ${qtyUnit(total, p.baseUnitName)}' : 'Isi jumlah dulu',
          loading: _busy,
          onPressed: _touched ? _save : null,
        ),
      ),
    );
  }
}

// ───────────────────────── Koreksi ± ─────────────────────────

class _AdjustSheet extends StatefulWidget {
  const _AdjustSheet({required this.product});
  final WhProduct product;

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  late final WhProduct p = widget.product;
  bool _add = false; // kebanyakan koreksi = barang berkurang (rusak, hilang)
  late WhUnit _unit = p.baseUnit!;
  double _qty = 0;
  StockReason _reason = StockReason.damaged;
  final _note = TextEditingController();
  String _key = newIdempotencyKey();
  bool _busy = false;
  String? _error;

  static const _minusReasons = [
    StockReason.damaged,
    StockReason.lost,
    StockReason.shrinkage,
    StockReason.expired,
    StockReason.miscount,
    StockReason.other,
  ];
  static const _plusReasons = [StockReason.miscount, StockReason.other];

  double get _deltaBase => (_add ? 1 : -1) * _qty * (_unit.isBase ? 1 : _unit.conversionQty);
  double get _after => p.currentStock + _deltaBase;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy) return;
    if (_qty > 0 && !await confirmDiscard(context)) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_reason.needsNote && _note.text.trim().isEmpty) {
      setState(() => _error = 'Tulis catatan untuk alasan "Lainnya".');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final cubit = context.read<WarehouseCubit>();
    try {
      final r = await cubit.service.adjust(
        productId: p.id,
        productUnitId: _unit.isBase ? null : _unit.id,
        qty: _add ? _qty : -_qty,
        reason: _reason,
        notes: _note.text,
        idempotencyKey: _key,
      );
      cubit.applyStock(r);
      if (mounted) Navigator.pop(context, r);
    } on ApiException catch (e) {
      if (!e.isNetwork) _key = newIdempotencyKey();
      if (mounted) {
        HapticFeedback.heavyImpact();
        setState(() {
          _busy = false;
          _error = e.isNetwork ? '${e.message} Tekan Simpan lagi; tidak akan tercatat dua kali.' : e.message;
        });
      }
    }
  }

  void _change(VoidCallback f) => setState(() {
    f();
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final short = _after < 0;
    final reasons = _add ? _plusReasons : _minusReasons;
    if (!reasons.contains(_reason)) _reason = reasons.first;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _SheetScaffold(
        header: WhSheetHeader(title: 'Koreksi stok', subtitle: p.title, onClose: _close),
        body: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              textStyle: MirType.bodyStrong,
              selectedBackgroundColor: _add ? MirPalette.okBg : MirPalette.dangerBg,
            ),
            segments: const [
              ButtonSegment(value: false, label: Text('Kurangi'), icon: Icon(Icons.remove_circle_outline_rounded)),
              ButtonSegment(value: true, label: Text('Tambah'), icon: Icon(Icons.add_circle_outline_rounded)),
            ],
            selected: {_add},
            onSelectionChanged: _busy ? null : (v) => _change(() => _add = v.first),
          ),
          if (p.units.length > 1) ...[
            _label(context, 'Kemasan'),
            Wrap(
              spacing: MirSpace.s8,
              runSpacing: MirSpace.s8,
              children: [
                for (final u in p.units)
                  ChoiceChip(
                    label: Text(u.isBase ? u.name : '${u.name} (${qtyUnit(u.conversionQty, p.baseUnitName)})'),
                    selected: _unit.id == u.id,
                    onSelected: _busy
                        ? null
                        : (_) => _change(() {
                            _unit = u;
                            if (!(u.isBase && u.allowDecimal)) _qty = _qty.roundToDouble();
                          }),
                  ),
              ],
            ),
          ],
          _label(context, 'Jumlah'),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_add ? 'Tambah' : 'Kurangi'} berapa ${_unit.name.toLowerCase()}?',
                  style: MirType.body.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
              WhCounter(
                label: 'Jumlah ${_unit.name.toLowerCase()}',
                value: _qty,
                allowDecimal: _unit.isBase && _unit.allowDecimal,
                onChanged: _busy ? (_) {} : (v) => _change(() => _qty = v),
              ),
            ],
          ),
          const SizedBox(height: MirSpace.s12),
          Container(
            padding: const EdgeInsets.all(MirSpace.s12),
            decoration: BoxDecoration(
              color: short ? MirPalette.dangerBg : MirPalette.green50,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                _kv(context, 'Stok sekarang', qtyUnit(p.currentStock, p.baseUnitName)),
                _kv(
                  context,
                  'Perubahan',
                  _signed(_deltaBase, p.baseUnitName),
                  color: _deltaBase < 0 ? MirPalette.dangerText : MirPalette.okText,
                ),
                _kv(
                  context,
                  'Stok jadi',
                  qtyUnit(_after, p.baseUnitName),
                  big: true,
                  color: short ? MirPalette.dangerText : null,
                ),
              ],
            ),
          ),
          _label(context, 'Alasan'),
          _ReasonChips(options: reasons, value: _reason, onChanged: (r) => _change(() => _reason = r)),
          const SizedBox(height: MirSpace.s12),
          TextField(
            controller: _note,
            enabled: !_busy,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: _reason.needsNote ? 'Catatan (wajib)' : 'Catatan (opsional)',
              hintText: 'mis. karung sobek',
              counterText: '',
            ),
          ),
          if (short) ...[
            const SizedBox(height: MirSpace.s12),
            const WhInlineMessage(
              text:
                  'Stok tidak cukup untuk dikurangi sebanyak itu. Kalau stok di sistem salah, pakai "Isi hasil hitung".',
            ),
          ],
          if (_error != null) ...[const SizedBox(height: MirSpace.s12), WhInlineMessage(text: _error!)],
        ],
        footer: MirPrimaryButton(
          label: _qty == 0 ? 'Isi jumlah dulu' : 'Simpan · stok jadi ${qtyUnit(_after, p.baseUnitName)}',
          loading: _busy,
          onPressed: _qty > 0 && !short ? _save : null,
        ),
      ),
    );
  }
}
