import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import '../../../data/warehouse/warehouse_service.dart';
import 'warehouse_widgets.dart';

/// Scan untuk memasang barcode ke satu kemasan tertentu (dari detail barang).
class ScanTarget {
  const ScanTarget({required this.product, required this.unit});
  final WhProduct product;
  final WhUnit unit;
}

void _say(BuildContext context, String text) {
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Barcode sudah dipakai barang lain. true = buka barang pemiliknya.
Future<bool> showBarcodeTakenDialog(BuildContext context, String code, BarcodeOwner? owner) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.qr_code_2_rounded, size: 32, color: MirPalette.warnText),
      title: const Text('Barcode sudah dipakai'),
      content: Text(
        owner == null
            ? 'Barcode $code sudah terpasang di barang lain.'
            : 'Barcode $code sudah terpasang di ${owner.title} (${owner.unitName}).\n\n'
                  'Kalau barcode itu salah pasang, buka barangnya lalu ganti dulu.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tutup')),
        if (owner != null)
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Buka barang itu')),
      ],
    ),
  );
  return r ?? false;
}

/// Ganti barcode yang sudah ada: kasir yang memakai barcode lama akan gagal scan.
Future<bool> confirmReplaceBarcode(BuildContext context, WhUnit unit) => showMirConfirm(
  context,
  title: 'Ganti barcode ${unit.name}?',
  message: 'Barcode lama (${unit.barcode}) tidak akan dikenali lagi saat scan.',
  confirmLabel: 'Ganti',
);

// ───────────────────────── Layar scan ─────────────────────────

/// Pemindai gudang. Tanpa [target]: barcode dikenal → detail barang,
/// barcode baru → lembar pasang. Dengan [target]: langsung pasang ke kemasan itu.
class WarehouseScanScreen extends StatefulWidget {
  const WarehouseScanScreen({super.key, this.target});
  final ScanTarget? target;

  @override
  State<WarehouseScanScreen> createState() => _WarehouseScanScreenState();
}

class _WarehouseScanScreenState extends State<WarehouseScanScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  MobileScannerController? _cam;
  bool _busy = false;
  bool _torch = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (kHasCamera) {
      _cam = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [BarcodeFormat.all]);
    }
    context.read<WarehouseCubit>().ensureLoaded();
  }

  @override
  void dispose() {
    _cam?.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _resume() async {
    if (!mounted) return;
    setState(() => _busy = false);
    // Siap untuk scan berikutnya: kolom dikosongkan dan aktif lagi (scanner USB mengetik ke sini).
    _code.clear();
    if (_cam == null) _codeFocus.requestFocus();
    try {
      await _cam?.start();
    } catch (_) {}
  }

  Future<void> _handle(String raw) async {
    final code = raw.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    HapticFeedback.selectionClick();
    try {
      await _cam?.stop();
    } catch (_) {}
    if (!mounted) return;
    final cubit = context.read<WarehouseCubit>();
    final t = widget.target;

    try {
      if (t != null) {
        await cubit.service.setBarcode(t.unit.id, code);
        cubit.applyBarcode(t.product.id, t.unit.id, code);
        if (mounted) Navigator.pop(context, code);
        return;
      }

      // Cepat dulu dari data di HP, lalu tanya server (data bisa ketinggalan).
      final local = cubit.findByBarcode(code);
      if (local != null) return _open(local.$1.id, 'Barcode milik ${local.$1.title} (${local.$2.name})');
      final info = await cubit.service.lookupBarcode(code);
      if (!mounted) return;
      if (info != null) {
        cubit.load(); // segarkan data lokal di latar
        return _open(info.productId, 'Barcode milik ${info.title} (${info.unitName})');
      }

      final picked = await showAssignBarcodeSheet(context, code);
      if (!mounted) return;
      if (picked != null) return _open(picked, null);
      await _resume();
    } on BarcodeTakenException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      final open = await showBarcodeTakenDialog(context, code, e.owner);
      if (!mounted) return;
      if (open && e.owner != null) return _open(e.owner!.productId, null);
      await _resume();
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _error = e.message);
      await _resume();
    }
  }

  void _open(int productId, String? message) {
    if (message != null) _say(context, message);
    context.pushReplacement('/barang/$productId');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = widget.target;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          // Tablet: pemindai tidak membentang selebar layar.
          padding: MirLayout.hPadding(
            MediaQuery.sizeOf(context).width,
            max: 640,
          ).copyWith(top: MirSpace.s8, bottom: MirSpace.s24),
          children: [
            Row(
              children: [
                MirCircleButton(icon: Icons.arrow_back_rounded, tooltip: 'Kembali', onPressed: () => context.pop()),
                const SizedBox(width: MirSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t == null ? 'Mode Gudang' : t.product.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                      ),
                      Text(
                        t == null ? 'Scan barcode' : 'Pasang barcode ${t.unit.name}',
                        style: MirType.title.copyWith(color: cs.onSurface),
                      ),
                    ],
                  ),
                ),
                if (_cam != null)
                  MirCircleButton(
                    icon: _torch ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
                    tooltip: _torch ? 'Matikan senter' : 'Nyalakan senter',
                    onPressed: () async {
                      await _cam!.toggleTorch();
                      if (mounted) setState(() => _torch = !_torch);
                    },
                  ),
              ],
            ),
            const SizedBox(height: MirSpace.s16),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: _cam == null
                    ? const _NoCamera(
                        message:
                            'Scan pakai kamera hanya di HP/tablet Android.\nDi komputer: pakai scanner barcode USB atau ketik.',
                      )
                    : _CameraView(controller: _cam!, busy: _busy, onCode: _handle),
              ),
            ),
            const SizedBox(height: MirSpace.s12),
            Text(
              _cam == null
                  ? 'Pakai scanner barcode USB (langsung terbaca di kolom bawah), atau ketik angka di bawah garis-garis barcode.'
                  : 'Arahkan kamera ke barcode di kemasan. Label rusak? Ketik angkanya di bawah.',
              style: MirType.body.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: MirSpace.s12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    focusNode: _codeFocus,
                    // Tanpa kamera (Windows): kolom langsung aktif agar scanner USB bisa dipakai.
                    autofocus: _cam == null,
                    enabled: !_busy,
                    keyboardType: TextInputType.visiblePassword, // angka + huruf tanpa koreksi otomatis
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.\-]'))],
                    onSubmitted: _handle,
                    decoration: const InputDecoration(
                      labelText: 'Ketik barcode',
                      prefixIcon: Icon(Icons.keyboard_alt_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: MirSpace.s8),
                SizedBox(
                  width: 110,
                  child: MirPrimaryButton(
                    label: t == null ? 'Cari' : 'Pasang',
                    loading: _busy,
                    onPressed: () => _handle(_code.text),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[const SizedBox(height: MirSpace.s12), WhInlineMessage(text: _error!)],
          ],
        ),
      ),
    );
  }
}

class _CameraView extends StatelessWidget {
  const _CameraView({required this.controller, required this.busy, required this.onCode});
  final MobileScannerController controller;
  final bool busy;
  final ValueChanged<String> onCode;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: controller,
          onDetect: (c) {
            final v = c.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (v != null && !busy) onCode(v);
          },
          errorBuilder: (context, e) => _NoCamera(
            message: e.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Izin kamera ditolak. Izinkan di Pengaturan HP, atau ketik barcode di bawah.'
                : 'Kamera tidak bisa dibuka. Ketik barcode di bawah.',
          ),
        ),
        // Bingkai bidik.
        IgnorePointer(
          child: Center(
            child: Container(
              width: 250,
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
          ),
        ),
        if (busy)
          const ColoredBox(
            color: Color(0x99081E12),
            child: Center(
              child: CircularProgressIndicator(color: Colors.white, semanticsLabel: 'Mencari barcode'),
            ),
          ),
      ],
    );
  }
}

class _NoCamera extends StatelessWidget {
  const _NoCamera({this.message = 'Kamera tidak tersedia di perangkat ini.'});
  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MirPalette.ink900,
      // Bergulir bila kotak kamera pendek (HP kecil, teks diperbesar).
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(MirSpace.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 36),
              const SizedBox(height: MirSpace.s8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: MirType.body.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Lembar pasang barcode baru ─────────────────────────

/// Barcode baru: pilih barang dan kemasannya. Mengembalikan id barang yang dibuka setelahnya.
Future<int?> showAssignBarcodeSheet(BuildContext context, String code) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: MirPalette.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (_) => BlocProvider.value(
    value: context.read<WarehouseCubit>(),
    child: FractionallySizedBox(heightFactor: 0.92, child: _AssignSheet(code: code)),
  ),
);

class _AssignSheet extends StatefulWidget {
  const _AssignSheet({required this.code});
  final String code;

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  final _search = TextEditingController();
  String _query = '';
  WhProduct? _product;
  WhUnit? _unit;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Kemasan bawaan: barcode tercetak di kemasan, jadi kemasan besar tanpa barcode dulu.
  WhUnit? _defaultUnit(WhProduct p) {
    if (p.units.length == 1) return p.units.first;
    final free = p.units.where((u) => !u.hasBarcode).toList()
      ..sort((a, b) => b.conversionQty.compareTo(a.conversionQty));
    return free.firstOrNull;
  }

  List<WhProduct> _candidates(List<WhProduct> all) {
    final q = _query.trim().toLowerCase();
    final list = all
        .where((p) => q.isEmpty || p.title.toLowerCase().contains(q) || (p.brand?.toLowerCase().contains(q) ?? false))
        .toList();
    list.sort((a, b) {
      if (a.hasBarcode != b.hasBarcode) return a.hasBarcode ? 1 : -1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  Future<void> _save() async {
    final p = _product, u = _unit;
    if (p == null || u == null || _busy) return;
    if (u.hasBarcode && !await confirmReplaceBarcode(context, u)) return;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final cubit = context.read<WarehouseCubit>();
    try {
      await cubit.service.setBarcode(u.id, widget.code);
      cubit.applyBarcode(p.id, u.id, widget.code);
      if (!mounted) return;
      _say(context, 'Barcode terpasang ke ${p.title} (${u.name})');
      Navigator.pop(context, p.id);
    } on BarcodeTakenException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final open = await showBarcodeTakenDialog(context, widget.code, e.owner);
      if (open && mounted && e.owner != null) Navigator.pop(context, e.owner!.productId);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = context.watch<WarehouseCubit>().state.products;
    final list = _candidates(all);
    final p = _product;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(MirSpace.s16, 10, MirSpace.s8, 0),
            child: WhSheetHeader(title: 'Barcode baru', onClose: () => Navigator.pop(context)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MirSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(widget.code, style: MirType.numberM.copyWith(letterSpacing: 1, color: cs.onSurface)),
                const SizedBox(height: MirSpace.s4),
                Text(
                  'Belum terpasang di barang mana pun. Pasang ke barang apa?',
                  style: MirType.body.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: MirSpace.s12),
                TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama barang',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: MirSpace.s8),
          Expanded(
            child: list.isEmpty
                ? MirEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Barang tidak ketemu',
                    message: all.isEmpty ? 'Daftar barang belum dimuat.' : 'Coba kata lain.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: MirSpace.s16),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final x = list[i];
                      final sel = p?.id == x.id;
                      return Semantics(
                        selected: sel,
                        button: true,
                        child: Material(
                          color: sel ? MirPalette.green50 : Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: sel ? cs.primary : MirPalette.line, width: sel ? 2 : 1),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _busy
                                ? null
                                : () => setState(() {
                                    _product = x;
                                    _unit = _defaultUnit(x);
                                    _error = null;
                                  }),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: MirProductImage(image: whImage(x, width: 120), radius: 10, showLabel: false),
                                  ),
                                  const SizedBox(width: MirSpace.s12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          x.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: MirType.bodyStrong.copyWith(color: cs.onSurface, height: 1.25),
                                        ),
                                        Text(
                                          x.hasBarcode ? 'sudah ada barcode' : 'belum ada barcode',
                                          style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                                    color: sel ? cs.primary : cs.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              MirSpace.s16,
              MirSpace.s12,
              MirSpace.s16,
              MirSpace.s16 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: MirPalette.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p != null && p.units.length > 1) ...[
                  Text('Barcode ini untuk kemasan:', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
                  const SizedBox(height: MirSpace.s8),
                  Wrap(
                    spacing: MirSpace.s8,
                    runSpacing: MirSpace.s8,
                    children: [
                      for (final u in p.units)
                        ChoiceChip(
                          label: Text(u.isBase ? u.name : '${u.name} · ${qtyUnit(u.conversionQty, p.baseUnitName)}'),
                          avatar: u.hasBarcode ? const Icon(Icons.qr_code_2_rounded, size: 18) : null,
                          selected: _unit?.id == u.id,
                          onSelected: _busy ? null : (_) => setState(() => _unit = u),
                        ),
                    ],
                  ),
                  const SizedBox(height: MirSpace.s12),
                ],
                if (_error != null) ...[WhInlineMessage(text: _error!), const SizedBox(height: MirSpace.s12)],
                MirPrimaryButton(
                  label: p == null
                      ? 'Pilih barangnya dulu'
                      : _unit == null
                      ? 'Pilih kemasannya'
                      : 'Pasang ke ${_unit!.name}',
                  loading: _busy,
                  onPressed: p != null && _unit != null ? _save : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
