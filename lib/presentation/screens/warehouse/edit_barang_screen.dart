import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../data/catalog/catalog_cubit.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_service.dart';
import 'warehouse_widgets.dart';

/// Pesan saat HP tidak tersambung. Edit barang hanya online (tidak masuk antrean offline).
const kEditNeedsInternet = 'Butuh koneksi internet untuk mengubah data barang.';

/// Perubahan harga di atas batas ini minta konfirmasi dulu (salah ketik nol).
const kBigPriceChange = 0.30;

/// Nama kolom untuk pesan ke staf.
const _labels = {
  'title': 'Nama barang',
  'blurb': 'Deskripsi',
  'price': 'Harga dasar',
  'weight_gram': 'Berat',
  'min_stock': 'Stok minimum',
  'category_id': 'Kategori',
  'brand_id': 'Merek',
  'is_best_product': 'Tanda unggulan',
  'is_active': 'Status aktif',
};

bool _same(Object? a, Object? b) => a is num && b is num ? a.toDouble() == b.toDouble() : a == b;

bool _bigChange(int from, int to) => from > 0 && (to - from).abs() / from > kBigPriceChange;

/// Angka rupiah dengan titik ribuan saat mengetik ("12000" → "12.000").
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter();

  static String group(String digits) {
    final d = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i > 0 && (d.length - i) % 3 == 0) b.write('.');
      b.write(d[i]);
    }
    return b.toString();
  }

  static int? parse(String text) => int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), ''));

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final s = group(digits.length > 9 ? digits.substring(0, 9) : digits);
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }
}

double? _parseDec(String v) => double.tryParse(v.trim().replaceAll(',', '.'));
String _decText(double? v) => v == null ? '' : qty(v);

/// Ubah data barang dari HP (Mode Gudang, online). HPP, satuan, dan isi satuan tetap lewat dashboard.
class EditBarangScreen extends StatefulWidget {
  const EditBarangScreen({super.key, required this.productId});
  final int productId;

  @override
  State<EditBarangScreen> createState() => _EditBarangScreenState();
}

class _EditBarangScreenState extends State<EditBarangScreen> {
  // Kategori/merek jarang berubah: cukup dimuat sekali per sesi aplikasi.
  static List<NamedRef>? _cachedCategories;
  static List<NamedRef>? _cachedBrands;

  ProductEdit? _orig;
  ApiException? _loadError;
  bool _saving = false;

  final _title = TextEditingController();
  final _price = TextEditingController();
  final _weight = TextEditingController();
  final _minStock = TextEditingController();
  final _blurb = TextEditingController();
  int? _categoryId;
  int? _brandId;
  bool _isBest = false;
  bool _isActive = true;

  List<NamedRef> _categories = _cachedCategories ?? const [];
  List<NamedRef> _brands = _cachedBrands ?? const [];

  Map<String, String> _fieldErrors = const {};
  String? _banner;
  bool _bannerDanger = true;

  WarehouseService get _service => context.read<WarehouseCubit>().service;

  bool get _canActivate {
    final role = context.read<SessionCubit>().state.user?.role;
    return role == 'owner' || role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _price, _weight, _minStock, _blurb]) {
      c.addListener(_changed);
    }
    _load();
    _loadRefs();
  }

  @override
  void dispose() {
    for (final c in [_title, _price, _weight, _minStock, _blurb]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final e = await _service.fetchEdit(widget.productId);
      if (!mounted) return;
      setState(() {
        _orig = e;
        _fill(e);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  Future<void> _loadRefs() async {
    try {
      final r = await Future.wait([
        _cachedCategories != null ? Future.value(_cachedCategories!) : _service.fetchCategories(),
        _cachedBrands != null ? Future.value(_cachedBrands!) : _service.fetchBrands(),
      ]);
      _cachedCategories = r[0];
      _cachedBrands = r[1];
      if (mounted) {
        setState(() {
          _categories = r[0];
          _brands = r[1];
        });
      }
    } on ApiException {
      // Daftar pilihan gagal dimuat: kolom tetap menampilkan nilai sekarang.
    }
  }

  /// Isi kolom dari data server. [only] = hanya kolom ini (sisanya isian staf dipertahankan).
  void _fill(ProductEdit e, {Set<String>? only}) {
    bool f(String k) => only == null || only.contains(k);
    if (f('title')) _title.text = e.title;
    if (f('price')) _price.text = RupiahInputFormatter.group('${e.price}');
    if (f('weight_gram')) _weight.text = e.weightGram?.toString() ?? '';
    if (f('min_stock')) _minStock.text = _decText(e.minStock);
    if (f('blurb')) _blurb.text = e.blurb ?? '';
    if (f('category_id')) _categoryId = e.category?.id;
    if (f('brand_id')) _brandId = e.brand?.id;
    if (f('is_best_product')) _isBest = e.isBest;
    if (f('is_active')) _isActive = e.isActive;
  }

  /// Nilai form dalam format server, plus kesalahan isian lokal.
  (Map<String, Object?>, Map<String, String>) _read() {
    final errors = <String, String>{};
    final title = _title.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (title.length < 2) errors['title'] = 'Nama barang minimal 2 karakter.';
    final price = RupiahInputFormatter.parse(_price.text);
    if (price == null) errors['price'] = 'Isi harga dasar.';
    final weightText = _weight.text.trim();
    final weight = int.tryParse(weightText);
    if (weightText.isEmpty && _orig?.weightGram != null) {
      errors['weight_gram'] = 'Isi berat dalam gram.';
    } else if (weightText.isNotEmpty && (weight == null || weight < 1 || weight > 100000)) {
      errors['weight_gram'] = 'Berat 1–100.000 gram.';
    }
    final minText = _minStock.text.trim();
    final minStock = minText.isEmpty ? null : _parseDec(minText);
    if (minText.isNotEmpty && (minStock == null || minStock < 0)) errors['min_stock'] = 'Isi angka 0 atau lebih.';
    final blurb = _blurb.text.trim();
    return (
      {
        'title': title,
        'blurb': blurb.isEmpty ? null : blurb,
        'price': price ?? _orig?.price,
        'weight_gram': weightText.isEmpty ? null : weight,
        'min_stock': minStock,
        'category_id': _categoryId,
        'brand_id': _brandId,
        'is_best_product': _isBest,
        if (_canActivate) 'is_active': _isActive,
      },
      errors,
    );
  }

  Map<String, Object?> _changes() {
    final o = _orig;
    if (o == null) return const {};
    final (now, _) = _read();
    final before = o.fields;
    return {
      for (final e in now.entries)
        if (!_same(e.value, before[e.key])) e.key: e.value,
    };
  }

  bool get _dirty => _changes().isNotEmpty;

  String _show(String field, Object? v, ProductEdit fresh) {
    if (v == null) return 'kosong';
    return switch (field) {
      'price' => rupiah(v as num),
      'weight_gram' => '$v gram',
      'min_stock' => qtyUnit((v as num).toDouble(), fresh.baseUnitName),
      'category_id' => fresh.category?.name ?? _categories.where((c) => c.id == v).firstOrNull?.name ?? 'kategori lain',
      'brand_id' => fresh.brand?.name ?? _brands.where((b) => b.id == v).firstOrNull?.name ?? 'merek lain',
      'is_best_product' => v == true ? 'unggulan' : 'bukan unggulan',
      'is_active' => v == true ? 'aktif' : 'nonaktif',
      _ => '"$v"',
    };
  }

  Future<void> _save() async {
    final o = _orig;
    if (o == null || _saving) return;
    final (_, localErrors) = _read();
    if (localErrors.isNotEmpty) {
      setState(() {
        _fieldErrors = localErrors;
        _banner = 'Periksa kolom yang ditandai merah.';
        _bannerDanger = true;
      });
      return;
    }
    final changes = _changes();
    if (changes.isEmpty) return;

    final newPrice = changes['price'];
    if (newPrice is int && _bigChange(o.price, newPrice)) {
      final ok = await showMirConfirm(
        context,
        icon: Icons.price_change_outlined,
        title: 'Harga berubah banyak',
        message: 'Harga dasar berubah dari ${rupiah(o.price)} ke ${rupiah(newPrice)}. Yakin?',
        confirmLabel: 'Ya, simpan',
      );
      if (!ok || !mounted) return;
    }

    final expected = {for (final k in changes.keys) k: o.fields[k]};
    setState(() {
      _saving = true;
      _fieldErrors = const {};
      _banner = null;
    });
    try {
      final r = await _service.updateProduct(o.id, changes, expected);
      if (!mounted) return;
      _applySaved(r);
      setState(() {
        _orig = r;
        _fill(r);
      });
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data barang tersimpan')));
    } on ProductConflictException catch (e) {
      await _onConflict(e);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _fieldErrors = {
          for (final k in _labels.keys)
            if (e.fieldError(k) != null) k: e.fieldError(k)!,
        };
        _banner = e.isNetwork ? '$kEditNeedsInternet Periksa sinyal lalu tekan Simpan lagi.' : e.message;
        _bannerDanger = true;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 409: tampilkan nilai terbaru, muat ulang form, biarkan staf memutuskan lagi. Tidak dikirim ulang otomatis.
  Future<void> _onConflict(ProductConflictException e) async {
    ProductEdit? fresh;
    try {
      fresh = await _service.fetchEdit(widget.productId);
    } on ApiException {
      fresh = null;
    }
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    final base = fresh ?? _orig!;
    final lines = [
      for (final c in e.current.entries)
        '${_labels[c.key] ?? c.key} sudah diubah orang lain menjadi ${_show(c.key, c.value, base)}.',
    ];
    setState(() {
      if (fresh != null) {
        _orig = fresh;
        // Kolom yang bentrok diganti nilai terbaru; isian lain milik staf tetap.
        _fill(fresh, only: e.current.keys.toSet());
      }
      _banner = [
        if (lines.isEmpty) e.message else ...lines,
        'Periksa lagi, lalu tekan Simpan bila tetap ingin mengubahnya.',
      ].join('\n');
      _bannerDanger = true;
    });
  }

  /// Data lokal di HP ini ikut jawaban server, supaya kasir langsung memakai data baru.
  void _applySaved(ProductEdit r) {
    context.read<WarehouseCubit>().applyEdit(r);
    context.read<CatalogCubit>().load();
  }

  Future<void> _editUnit(EditUnit u) async {
    final o = _orig;
    if (o == null) return;
    final saved = await showModalBottomSheet<EditUnit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: MirPalette.card,
      builder: (_) => _UnitPriceSheet(unit: u, basePrice: o.price, service: _service),
    );
    if (saved == null || !mounted) return;
    setState(() => _orig = _orig!.withUnit(saved));
    context.read<CatalogCubit>().load();
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Harga ${saved.unitName} tersimpan')));
  }

  Future<void> _leave() async {
    if (!_dirty) {
      context.pop();
      return;
    }
    final ok = await showMirConfirm(
      context,
      title: 'Buang perubahan?',
      message: 'Perubahan data barang belum disimpan.',
      confirmLabel: 'Buang',
      destructive: true,
    );
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final o = _orig;
    final pad = MirLayout.hPadding(MediaQuery.sizeOf(context).width, max: 720);
    final dirty = o != null && _dirty;

    Widget body;
    if (o == null && _loadError != null) {
      final e = _loadError!;
      body = MirEmptyState(
        icon: e.isNetwork ? Icons.cloud_off_rounded : Icons.inventory_2_outlined,
        title: e.isNetwork
            ? 'Butuh koneksi internet'
            : e.code == 'TIDAK_DITEMUKAN'
            ? 'Barang tidak ditemukan'
            : 'Data barang belum bisa dimuat',
        message: e.isNetwork ? kEditNeedsInternet : e.message,
        actionLabel: 'Coba lagi',
        onAction: _load,
      );
    } else if (o == null) {
      body = const MirSkeletonList(count: 3, label: 'Memuat data barang');
    } else {
      body = ListView(
        padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, MirSpace.s24),
        children: [
          if (_banner != null) ...[
            WhInlineMessage(text: _banner!, danger: _bannerDanger),
            const SizedBox(height: MirSpace.s12),
          ],
          _statusCard(o, cs),
          const SizedBox(height: MirSpace.s12),
          _formCard(o, cs),
          const SizedBox(height: MirSpace.s20),
          Text('Harga per satuan', style: MirType.section.copyWith(color: cs.onSurface)),
          Text(
            'Disimpan per satuan, terpisah dari tombol Simpan di bawah.',
            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: MirSpace.s8),
          for (final u in o.units) ...[
            _UnitPriceCard(unit: u, baseUnitName: o.baseUnitName, onEdit: () => _editUnit(u)),
            const SizedBox(height: MirSpace.s8),
          ],
          const SizedBox(height: MirSpace.s8),
          Text(
            'HPP, satuan, dan isi satuan hanya bisa diubah di dashboard.',
            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      );
    }

    return PopScope(
      canPop: !dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _leave();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: pad.copyWith(top: MirSpace.s8, bottom: MirSpace.s12),
                child: Row(
                  children: [
                    MirCircleButton(icon: Icons.arrow_back_rounded, tooltip: 'Kembali', onPressed: _leave),
                    const SizedBox(width: MirSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ubah barang', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                          Text(
                            o?.title ?? 'Memuat…',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: MirType.title.copyWith(color: cs.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
        bottomNavigationBar: o == null
            ? null
            : Container(
                padding: EdgeInsets.fromLTRB(
                  MirSpace.screen,
                  MirSpace.s12,
                  MirSpace.screen,
                  MirSpace.s12 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: MirPalette.card,
                  border: Border(top: BorderSide(color: MirPalette.line)),
                ),
                child: MirCentered(
                  maxWidth: 640,
                  child: MirPrimaryButton(
                    label: dirty ? 'Simpan perubahan' : 'Belum ada perubahan',
                    icon: Icons.save_outlined,
                    loading: _saving,
                    onPressed: dirty ? _save : null,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _statusCard(ProductEdit o, ColorScheme cs) {
    final activeNow = _canActivate ? _isActive : o.isActive;
    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s12, MirSpace.s8, MirSpace.s12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WhPill(label: activeNow ? 'Aktif' : 'Nonaktif', status: activeNow ? MirStatus.ok : MirStatus.warning),
                const SizedBox(height: 4),
                Text(
                  activeNow
                      ? 'Tampil di kasir dan toko online.'
                      : _canActivate
                      ? 'Belum tampil di kasir dan toko online. Aktifkan setelah data dicek.'
                      : 'Belum tampil di kasir dan toko online. Periksa datanya; owner yang mengaktifkan.',
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (_canActivate) Switch(value: _isActive, onChanged: _saving ? null : (v) => setState(() => _isActive = v)),
        ],
      ),
    );
  }

  InputDecoration _dec(String field, String label, {String? hint, String? suffix, String? prefix, String? helper}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        prefixText: prefix,
        helperText: helper,
        helperMaxLines: 2,
        errorText: _fieldErrors[field],
        errorMaxLines: 3,
      );

  Widget _formCard(ProductEdit o, ColorScheme cs) {
    final base = o.baseUnitName.toLowerCase();
    final enabled = !_saving;
    return MirSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            enabled: enabled,
            maxLength: 255,
            textCapitalization: TextCapitalization.words,
            decoration: _dec('title', 'Nama barang').copyWith(counterText: ''),
          ),
          const SizedBox(height: MirSpace.s8),
          TextField(
            controller: _price,
            enabled: enabled,
            keyboardType: TextInputType.number,
            inputFormatters: const [RupiahInputFormatter()],
            decoration: _dec(
              'price',
              'Harga dasar per $base',
              prefix: 'Rp ',
              helper: 'Harga eceran 1 $base. Dipakai satuan yang tidak punya harga khusus.',
            ),
          ),
          const SizedBox(height: MirSpace.s16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _weight,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _dec('weight_gram', 'Berat', suffix: 'gram', helper: 'Per 1 $base, untuk ongkir'),
                ),
              ),
              const SizedBox(width: MirSpace.s12),
              Expanded(
                child: TextField(
                  controller: _minStock,
                  enabled: enabled,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: _dec('min_stock', 'Stok minimum', suffix: base, helper: 'Kosong = tanpa peringatan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: MirSpace.s16),
          _refField(
            field: 'category_id',
            label: 'Kategori',
            empty: 'Tanpa kategori',
            value: _categoryId,
            current: o.category,
            options: _categories,
            onChanged: (v) => setState(() => _categoryId = v),
          ),
          const SizedBox(height: MirSpace.s16),
          _refField(
            field: 'brand_id',
            label: 'Merek',
            empty: 'Tanpa merek',
            value: _brandId,
            current: o.brand,
            options: _brands,
            onChanged: (v) => setState(() => _brandId = v),
          ),
          const SizedBox(height: MirSpace.s16),
          TextField(
            controller: _blurb,
            enabled: enabled,
            minLines: 2,
            maxLines: 6,
            maxLength: 5000,
            decoration: _dec(
              'blurb',
              'Deskripsi',
              hint: 'Keterangan singkat untuk toko online (boleh kosong)',
            ).copyWith(counterText: ''),
          ),
          // Material transparan: kartu Soft UI bukan Material, efek sentuh ListTile perlu permukaan.
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              value: _isBest,
              onChanged: enabled ? (v) => setState(() => _isBest = v) : null,
              contentPadding: EdgeInsets.zero,
              title: const Text('Barang unggulan'),
              subtitle: const Text('Ditonjolkan di toko online'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _refField({
    required String field,
    required String label,
    required String empty,
    required int? value,
    required NamedRef? current,
    required List<NamedRef> options,
    required ValueChanged<int?> onChanged,
  }) {
    // Daftar belum/tidak termuat: tetap tampilkan nilai sekarang.
    final all = [...options, if (current != null && !options.any((x) => x.id == current.id)) current];
    final known = value == null || all.any((x) => x.id == value);
    return DropdownButtonFormField<int?>(
      initialValue: known ? value : null,
      isExpanded: true,
      decoration: _dec(field, label),
      items: [
        DropdownMenuItem<int?>(value: null, child: Text(empty)),
        for (final x in all)
          DropdownMenuItem<int?>(
            value: x.id,
            child: Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _saving ? null : onChanged,
    );
  }
}

/// Satu satuan: harga yang berlaku sekarang dan daftar harga khususnya.
class _UnitPriceCard extends StatelessWidget {
  const _UnitPriceCard({required this.unit, required this.baseUnitName, required this.onEdit});
  final EditUnit unit;
  final String baseUnitName;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = unit;
    final source = u.hasCustomPrice
        ? 'harga khusus'
        : u.conversionQty == 1
        ? 'harga dasar'
        : 'dasar × ${qty(u.conversionQty)}';
    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s12, MirSpace.s8, MirSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.conversionQty == 1
                          ? u.unitName
                          : '${u.unitName} · isi ${qtyUnit(u.conversionQty, baseUnitName)}',
                      style: MirType.bodyStrong.copyWith(color: cs.onSurface),
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: rupiah(u.price),
                            style: MirType.price.copyWith(color: cs.onSurface),
                          ),
                          TextSpan(
                            text: '  ($source)',
                            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onEdit,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.edit_outlined),
                label: Text('Atur', semanticsLabel: 'Atur harga ${u.unitName}'),
              ),
            ],
          ),
          for (final t in u.tiers)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${t.type.label} · mulai ${qtyUnit(t.minQty, u.unitName)} · ${rupiah(t.price)}',
                style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _TierRow {
  _TierRow(this.type, double minQty, int? price)
    : minQty = TextEditingController(text: qty(minQty)),
      price = TextEditingController(text: price == null ? '' : RupiahInputFormatter.group('$price'));
  PriceType type;
  final TextEditingController minQty;
  final TextEditingController price;

  void dispose() {
    minQty.dispose();
    price.dispose();
  }
}

/// Lembar atur harga satu satuan. Menyimpan = mengganti seluruh daftar harga satuan itu.
class _UnitPriceSheet extends StatefulWidget {
  const _UnitPriceSheet({required this.unit, required this.basePrice, required this.service});
  final EditUnit unit;
  final int basePrice;
  final WarehouseService service;

  @override
  State<_UnitPriceSheet> createState() => _UnitPriceSheetState();
}

class _UnitPriceSheetState extends State<_UnitPriceSheet> {
  late final List<_TierRow> _rows = [for (final t in widget.unit.tiers) _TierRow(t.type, t.minQty, t.price)];
  bool _saving = false;
  String? _error;

  EditUnit get u => widget.unit;
  int get _fallback => (widget.basePrice * u.conversionQty).round();

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _add() => setState(() {
    final hasRetail = _rows.any((r) => r.type == PriceType.eceran);
    _rows.add(_TierRow(hasRetail ? PriceType.grosir : PriceType.eceran, hasRetail ? 5 : 1, null));
  });

  Future<void> _save() async {
    final tiers = <PriceTier>[];
    for (final (i, r) in _rows.indexed) {
      final m = _parseDec(r.minQty.text);
      final p = RupiahInputFormatter.parse(r.price.text);
      if (m == null || m <= 0) return setState(() => _error = 'Baris ${i + 1}: isi "mulai jumlah" lebih dari 0.');
      if (p == null) return setState(() => _error = 'Baris ${i + 1}: isi harganya.');
      tiers.add(PriceTier(type: r.type, minQty: m, price: p));
    }
    final keys = tiers.map((t) => '${t.type.name}|${t.minQty}').toList();
    if (keys.toSet().length != keys.length) {
      return setState(() => _error = 'Jenis harga + mulai jumlah tidak boleh sama.');
    }
    final big = tiers.where((t) => _bigChange(u.price, t.price)).firstOrNull;
    if (big != null) {
      final ok = await showMirConfirm(
        context,
        icon: Icons.price_change_outlined,
        title: 'Harga berubah banyak',
        message: 'Harga ${u.unitName} berubah dari ${rupiah(u.price)} ke ${rupiah(big.price)}. Yakin?',
        confirmLabel: 'Ya, simpan',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.service.setUnitPrices(u.productUnitId, tiers);
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _saving = false;
        _error = e.isNetwork ? '$kEditNeedsInternet Periksa sinyal lalu tekan Simpan lagi.' : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MirSpace.s16,
        0,
        MirSpace.s16,
        MirSpace.s16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WhSheetHeader(
            title: 'Harga ${u.unitName}',
            subtitle: 'Tanpa harga khusus: ${rupiah(_fallback)} (dasar × ${qty(u.conversionQty)})',
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: MirSpace.s8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: MirSpace.s12),
                    child: Text(
                      'Belum ada harga khusus. Satuan ini memakai harga dasar × isi.',
                      style: MirType.body.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                for (final (i, r) in _rows.indexed) ...[_tierEditor(i, r), const SizedBox(height: MirSpace.s12)],
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving || _rows.length >= 20 ? null : _add,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah harga'),
            ),
          ),
          if (_error != null) ...[WhInlineMessage(text: _error!), const SizedBox(height: MirSpace.s12)],
          MirPrimaryButton(
            label: _rows.isEmpty ? 'Simpan (pakai harga dasar)' : 'Simpan harga ${u.unitName}',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Widget _tierEditor(int i, _TierRow r) {
    return Container(
      padding: const EdgeInsets.fromLTRB(MirSpace.s12, MirSpace.s8, MirSpace.s4, MirSpace.s12),
      decoration: BoxDecoration(color: MirPalette.canvas, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SegmentedButton<PriceType>(
                  segments: [for (final t in PriceType.values) ButtonSegment(value: t, label: Text(t.label))],
                  selected: {r.type},
                  showSelectedIcon: false,
                  onSelectionChanged: _saving ? null : (s) => setState(() => r.type = s.first),
                ),
              ),
              IconButton(
                tooltip: 'Hapus baris ${i + 1}',
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _rows.removeAt(i).dispose();
                      }),
                icon: const Icon(Icons.delete_outline_rounded, color: MirPalette.dangerText),
              ),
            ],
          ),
          const SizedBox(height: MirSpace.s8),
          Padding(
            padding: const EdgeInsets.only(right: MirSpace.s8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: r.minQty,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: InputDecoration(labelText: 'Mulai jumlah', suffixText: u.unitName.toLowerCase()),
                  ),
                ),
                const SizedBox(width: MirSpace.s8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: r.price,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [RupiahInputFormatter()],
                    decoration: InputDecoration(labelText: 'Harga per ${u.unitName.toLowerCase()}', prefixText: 'Rp '),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
