import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/catalog/catalog_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';
import '../../widgets/held_notes.dart';
import '../../../data/warehouse/warehouse_models.dart';
import '../../../data/warehouse/warehouse_service.dart';
import '../warehouse/warehouse_widgets.dart';

/// Scan kasir: kamera di atas, barang yang ter-scan langsung masuk daftar di bawah
/// (nota berjalan). Scan barcode yang sama lagi → jumlah +1.
class KasirScanScreen extends StatefulWidget {
  const KasirScanScreen({super.key});

  @override
  State<KasirScanScreen> createState() => _KasirScanScreenState();
}

enum _Tone { ok, warn, error, busy }

class _Banner {
  const _Banner(this.text, this.tone);
  final String text;
  final _Tone tone;
}

class _KasirScanScreenState extends State<KasirScanScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  MobileScannerController? _cam;
  bool _torch = false;

  /// Hasil cari barcode di sesi ini: scan ulang tidak perlu ke server.
  final Map<String, BarcodeInfo> _cache = {};

  /// Kamera melihat barcode yang sama terus-menerus: abaikan pengulangan dalam jeda ini.
  static const _repeatGap = Duration(milliseconds: 1500);
  String? _lastCode;
  DateTime _lastAt = DateTime(2000);
  final Set<String> _inFlight = {};

  _Banner? _banner;
  int _bannerId = 0;

  /// Baris yang baru ditambah (disorot sebentar).
  String? _flashKey;

  /// Lembar daftar: geser turun → kamera hampir penuh, geser naik → daftar layar penuh.
  final _sheet = DraggableScrollableController();

  @override
  void initState() {
    super.initState();
    if (kHasCamera) {
      _cam = MobileScannerController(detectionSpeed: DetectionSpeed.normal, formats: const [BarcodeFormat.all]);
    }
  }

  @override
  void dispose() {
    _cam?.dispose();
    _sheet.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _show(String text, _Tone tone) => setState(() {
    _banner = _Banner(text, tone);
    _bannerId++;
  });

  /// Barang dari hasil scan → model nota. Foto diambil dari katalog bila ada.
  Product _toProduct(BarcodeInfo i) {
    final fromCatalog = context
        .read<CatalogCubit>()
        .state
        .products
        .where((p) => p.id == '${i.productId}' || p.id == 'p${i.productId}')
        .firstOrNull;
    return Product(
      id: 'p${i.productId}',
      name: i.title,
      brand: fromCatalog?.brand ?? '',
      category: fromCatalog?.category ?? '',
      barcode: i.barcode,
      units: [
        ProductUnit(
          i.unitName,
          i.price,
          kgPerUnit: i.conversionQty,
          step: 1,
          id: i.productUnitId,
          allowDecimal: i.allowDecimal,
        ),
      ],
      stockKg: i.stockBaseQty,
      imageUrl: fromCatalog?.imageUrl,
      imageAsset: fromCatalog?.imageAsset,
    );
  }

  /// [camera]: dari kamera → abaikan barcode sama yang masih terlihat. Scanner USB/ketik
  /// tidak dijeda: scan dua kali memang disengaja (pembeli ambil 2).
  Future<void> _handle(String raw, {bool camera = false}) async {
    final code = raw.trim();
    if (code.isEmpty) return;
    final now = DateTime.now();
    if (camera && code == _lastCode && now.difference(_lastAt) < _repeatGap) return;
    if (_inFlight.contains(code)) return;
    _lastCode = code;
    _lastAt = now;
    _code.clear();

    var info = _cache[code];
    if (info == null) {
      _inFlight.add(code);
      _show('Mencari $code…', _Tone.busy);
      try {
        info = await context.read<WarehouseService>().lookupBarcode(code);
      } on ApiException catch (e) {
        _inFlight.remove(code);
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        _show(e.message, _Tone.error);
        _refocus();
        return;
      }
      _inFlight.remove(code);
      if (!mounted) return;
      if (info == null) {
        HapticFeedback.heavyImpact();
        _show('Barcode $code belum terdaftar. Cari barangnya lewat nama di layar Jual.', _Tone.error);
        _refocus();
        return;
      }
      _cache[code] = info;
    }

    if (!info.isActive || !info.isSellable) {
      HapticFeedback.heavyImpact();
      _show('${info.title} (${info.unitName}) tidak dijual.', _Tone.error);
      _refocus();
      return;
    }

    final product = _toProduct(info);
    final cart = CartController.instance;
    final problem = cart.add(product, product.units.first, 1);
    if (problem != null) {
      HapticFeedback.heavyImpact();
      _show(problem, _Tone.error);
      _refocus();
      return;
    }
    HapticFeedback.mediumImpact();
    final line = cart.lines.firstWhere((l) => l.product.id == product.id && l.unit.name == product.units.first.name);
    final lowStock = info.stockBaseQty < line.qty * info.conversionQty;
    setState(() => _flashKey = '${product.id}|${info!.unitName}');
    _show(
      lowStock
          ? '${info.title} ×${qty(line.qty)} · stok di sistem tinggal ${qtyUnit(info.stockBaseQty, info.baseUnitName ?? info.unitName)}'
          : '${info.title} (${info.unitName}) ×${qty(line.qty)} · ${rupiah(info.price)}',
      lowStock ? _Tone.warn : _Tone.ok,
    );
    _refocus();
  }

  /// Tanpa kamera: kolom ketik siap lagi untuk scanner USB.
  void _refocus() {
    if (_cam == null && mounted) _codeFocus.requestFocus();
  }

  Future<void> _typeCode() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ketik barcode'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.visiblePassword,
          autocorrect: false,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.\-]'))],
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: const InputDecoration(hintText: 'Angka di bawah garis barcode'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Tambah')),
        ],
      ),
    );
    if (code != null) await _handle(code);
  }

  /// Ketuk pegangan/kepala lembar: kecil → sedang → penuh → sedang.
  void _cycleSheet(double min, double mid, double max) {
    if (!_sheet.isAttached) return;
    final now = _sheet.size;
    final target = now < mid - 0.02 ? mid : (now < max - 0.02 ? max : mid);
    _sheet.animateTo(target, duration: MirMotion.of(context, MirMotion.base), curve: MirMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: MirPalette.ink900,
      body: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight;
          // Tiga posisi lembar: kecil (kepala + tombol nota), sedang (kamera ±42%), penuh (di bawah status bar).
          final camH = (h * 0.42).clamp(260.0, 420.0);
          final maxS = ((h - pad.top) / h).clamp(0.5, 1.0);
          final midS = ((h - camH + 24) / h).clamp(0.3, maxS);
          final minS = ((200 + pad.bottom) / h).clamp(0.12, midS);

          return Stack(
            children: [
              // Kamera selalu selebar layar; yang terlihat = bagian di atas lembar.
              Positioned.fill(child: _cam == null ? _desktopInput(context) : _camera()),
              AnimatedBuilder(
                animation: _sheet,
                builder: (context, _) {
                  final sheetPx = (_sheet.isAttached ? _sheet.size : midS) * h;
                  final visible = h - sheetPx;
                  return Stack(
                    children: [
                      // Bingkai bidik di tengah area kamera yang terlihat.
                      if (_cam != null && visible > 220)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: (pad.top + (visible - pad.top) / 2 - 75 - 12).clamp(pad.top + 64, double.infinity),
                          child: IgnorePointer(
                            child: Center(
                              child: Container(
                                width: 240,
                                height: 150,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFF4ADE80), width: 3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Pesan hasil scan terakhir, tepat di atas lembar.
                      Positioned(
                        left: MirSpace.s12,
                        right: MirSpace.s12,
                        bottom: sheetPx + MirSpace.s12,
                        child: AnimatedSwitcher(
                          duration: MirMotion.of(context, MirMotion.fast),
                          child: _banner == null || visible < pad.top + 120
                              ? const SizedBox.shrink()
                              : _BannerView(key: ValueKey(_bannerId), banner: _banner!),
                        ),
                      ),
                    ],
                  );
                },
              ),
              // Tombol tutup/senter/ketik di pojok atas.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.all(MirSpace.s12),
                    child: Row(
                      children: [
                        _GlassButton(icon: Icons.close_rounded, tooltip: 'Tutup', onTap: () => context.pop()),
                        const Spacer(),
                        if (_cam != null) ...[
                          _GlassButton(
                            icon: _torch ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
                            tooltip: _torch ? 'Matikan senter' : 'Nyalakan senter',
                            onTap: () async {
                              await _cam!.toggleTorch();
                              if (mounted) setState(() => _torch = !_torch);
                            },
                          ),
                          const SizedBox(width: MirSpace.s8),
                          _GlassButton(icon: Icons.keyboard_alt_outlined, tooltip: 'Ketik barcode', onTap: _typeCode),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              DraggableScrollableSheet(
                controller: _sheet,
                initialChildSize: midS,
                minChildSize: minS,
                maxChildSize: maxS,
                snap: true,
                snapSizes: [midS],
                builder: (context, scroll) => _ScannedPanel(
                  flashKey: _flashKey,
                  scroll: scroll,
                  onHandleTap: () => _cycleSheet(minS, midS, maxS),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _camera() {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _cam,
          onDetect: (c) {
            final v = c.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (v != null) _handle(v, camera: true);
          },
          errorBuilder: (context, e) => _CameraMessage(
            text: e.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Izin kamera ditolak. Izinkan di Pengaturan HP, atau ketik barcode.'
                : 'Kamera tidak bisa dibuka. Ketik barcode lewat tombol keyboard.',
          ),
        ),
      ],
    );
  }

  /// Windows / tanpa kamera: kolom untuk scanner USB (selalu aktif) atau ketik.
  Widget _desktopInput(BuildContext context) {
    return ColoredBox(
      color: MirPalette.ink900,
      child: SafeArea(
        bottom: false,
        // Di bawah tombol tutup, di atas pesan hasil scan.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, 72, MirSpace.s16, 0),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Label di atas (bukan label mengambang yang menabrak garis tepi di latar gelap).
                  Text('Scan atau ketik barcode', style: MirType.bodyStrong.copyWith(color: Colors.white)),
                  const SizedBox(height: MirSpace.s8),
                  TextField(
                    controller: _code,
                    focusNode: _codeFocus,
                    autofocus: true,
                    keyboardType: TextInputType.visiblePassword,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.\-]'))],
                    onSubmitted: _handle,
                    style: MirType.body.copyWith(color: MirPalette.ink900),
                    decoration: InputDecoration(
                      hintText: 'mis. 8991001000011',
                      prefixIcon: const Icon(Icons.qr_code_scanner_rounded),
                      filled: true,
                      fillColor: MirPalette.white,
                      // Putih bersih di latar gelap: tanpa garis tebal, fokus cukup garis tipis hijau muda.
                      enabledBorder: OutlineInputBorder(borderRadius: MirRadius.mediaAll, borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: MirRadius.mediaAll,
                        borderSide: const BorderSide(color: Color(0xFF4ADE80), width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: MirSpace.s8),
                  Text(
                    'Scanner USB langsung terbaca. Ketik manual lalu tekan Enter.',
                    style: MirType.caption.copyWith(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Daftar barang di nota berjalan, total, dan tombol lihat nota.
/// Lembar daftar barang di nota berjalan: kepala (jumlah + total), daftar, tombol lihat nota.
/// Seluruh lembar bisa digeser (lewat [scroll]); tombol Lihat nota selalu di bawah.
class _ScannedPanel extends StatelessWidget {
  const _ScannedPanel({required this.flashKey, required this.scroll, required this.onHandleTap});
  final String? flashKey;
  final ScrollController scroll;
  final VoidCallback onHandleTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        // Yang terakhir di-scan paling atas.
        final lines = cart.lines.reversed.toList();
        final header = Semantics(
          button: true,
          label: 'Geser naik atau turun untuk mengubah ukuran daftar',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onHandleTap,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(color: MirPalette.ink300, borderRadius: BorderRadius.circular(3)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s12, MirSpace.screen, MirSpace.s8),
                  child: MirCentered(
                    maxWidth: 720,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Barang di-scan', style: MirType.title.copyWith(color: cs.onSurface)),
                              Text(
                                '${cart.itemCount} barang',
                                style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: MirSpace.s8),
                        // Total maks separuh lebar; mengecil bila angkanya panjang (teks besar).
                        Flexible(
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.bottomRight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Total', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                                  MirSwap(
                                    id: cart.previewTotal,
                                    child: Text(
                                      rupiah(cart.previewTotal),
                                      style: MirType.numberM.copyWith(color: cs.primary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        // Ruang di bawah daftar supaya baris terakhir tidak tertutup tombol Lihat nota.
        final barSpace = 96 + bottom;

        return Material(
          color: MirPalette.canvas,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          elevation: 8,
          shadowColor: const Color(0x66000000),
          child: Stack(
            children: [
              CustomScrollView(
                controller: scroll,
                slivers: [
                  SliverToBoxAdapter(child: header),
                  if (lines.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: barSpace),
                        child: MirEmptyState(
                          icon: Icons.qr_code_scanner_rounded,
                          title: 'Belum ada barang',
                          message: kHasCamera
                              ? 'Arahkan kamera ke barcode. Barang yang ter-scan langsung muncul di sini.'
                              : 'Scan dengan scanner USB atau ketik barcode. Barangnya langsung muncul di sini.',
                        ),
                      ),
                    )
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s4, MirSpace.screen, 0),
                      sliver: SliverList.separated(
                        itemCount: lines.length,
                        separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s8),
                        itemBuilder: (_, i) {
                          final l = lines[i];
                          final key = '${l.product.id}|${l.unit.name}';
                          return MirCentered(
                            maxWidth: 720,
                            child: _ScannedRow(key: ValueKey(key), line: l, flash: key == flashKey),
                          );
                        },
                      ),
                    ),
                    // Petunjuk di bawah daftar: ruang kosong tidak terlihat seperti tampilan rusak.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: MirSpace.s16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.qr_code_scanner_rounded, size: 18, color: cs.onSurfaceVariant),
                            const SizedBox(width: MirSpace.s8),
                            Flexible(
                              child: Text(
                                'Scan barang berikutnya',
                                style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(child: SizedBox(height: barSpace)),
                  ],
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s12, MirSpace.screen, MirSpace.s12 + bottom),
                  // Warna sama dengan lembar: satu permukaan, bukan bilah putih terpisah.
                  color: MirPalette.canvas,
                  child: MirCentered(
                    maxWidth: 640,
                    child: MirPrimaryButton(
                      label: cart.isEmpty ? 'Lihat nota' : 'Lihat nota · ${rupiah(cart.previewTotal)}',
                      icon: Icons.receipt_long_rounded,
                      onPressed: cart.isEmpty ? null : () => context.push('/cart'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScannedRow extends StatelessWidget {
  const _ScannedRow({super.key, required this.line, required this.flash});
  final CartLine line;
  final bool flash;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = line;
    final p = l.product;
    final image = p.imageAsset != null
        ? AssetImage(p.imageAsset!) as ImageProvider
        : p.imageUrl != null
        ? ResizeImage(NetworkImage(p.imageUrl!), width: 160, policy: ResizeImagePolicy.fit)
        : null;

    return TweenAnimationBuilder<double>(
      // Baris yang baru di-scan disorot hijau lalu memudar.
      key: ValueKey('${l.qty}-$flash'),
      tween: Tween(begin: flash ? 1 : 0, end: 0),
      duration: MirMotion.of(context, const Duration(milliseconds: 900)),
      builder: (context, t, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(MirPalette.card, MirPalette.green50, t),
          borderRadius: MirRadius.cardAll,
          border: Border.all(color: Color.lerp(MirPalette.line, cs.primary, t)!, width: 1 + t),
        ),
        child: child,
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        // Nama selebar kartu (nama produk asli panjang), di bawahnya harga + jumlah.
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 52, height: 52, child: MirProductImage(image: image, radius: 14, showLabel: false)),
            const SizedBox(width: MirSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MirType.bodyStrong.copyWith(color: cs.onSurface, height: 1.25),
                  ),
                  const SizedBox(height: MirSpace.s4),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l.unit.name} · ${rupiah(l.unit.price)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(rupiah(l.subtotal), style: MirType.price.copyWith(color: cs.onSurface)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: MirSpace.s8),
                      _MiniStepper(line: l),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// − jumlah + dalam satu pil (tombol bulat 44dp). Di jumlah 1 tombol kiri jadi hapus (merah).
class _MiniStepper extends StatelessWidget {
  const _MiniStepper({required this.line});
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;
    final last = line.qty <= 1;
    Widget btn(IconData icon, String tip, Color bg, Color fg, VoidCallback onTap) => Tooltip(
      message: tip,
      child: MirPressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        color: bg,
        shape: const CircleBorder(),
        semanticLabel: tip,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: fg, size: 22)),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const ShapeDecoration(color: MirPalette.canvas, shape: StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(
            last ? Icons.delete_outline_rounded : Icons.remove_rounded,
            last ? 'Hapus ${line.product.name}' : 'Kurangi ${line.product.name}',
            last ? MirPalette.dangerBg : MirPalette.white,
            last ? MirPalette.dangerText : cs.onSurface,
            () => cart.setQty(line, line.qty - 1),
          ),
          // Ketuk angka → ketik jumlah.
          MirPressable(
            onTap: () async {
              final v = await showMirQtyInput(
                context,
                title: '${line.product.name} (${line.unit.name})',
                unit: line.unit.name,
                value: line.qty,
                allowDecimal: line.unit.decimal,
              );
              if (v != null && context.mounted) showCartProblem(context, cart.setQty(line, v));
            },
            semanticLabel: 'Jumlah ${line.product.name} ${qty(line.qty)}, ketuk untuk mengetik',
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
              child: Center(
                child: MirSwap(
                  id: line.qty,
                  child: Text(
                    qty(line.qty),
                    textAlign: TextAlign.center,
                    style: MirType.bodyStrong.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          ),
          btn(
            Icons.add_rounded,
            'Tambah ${line.product.name}',
            cs.primary,
            cs.onPrimary,
            () => showCartProblem(context, cart.setQty(line, line.qty + 1)),
          ),
        ],
      ),
    );
  }
}

class _BannerView extends StatelessWidget {
  const _BannerView({super.key, required this.banner});
  final _Banner banner;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (banner.tone) {
      _Tone.ok => (MirPalette.okBg, MirPalette.okText, Icons.check_circle_rounded),
      _Tone.warn => (MirPalette.warnBg, MirPalette.warnText, Icons.warning_amber_rounded),
      _Tone.error => (MirPalette.dangerBg, MirPalette.dangerText, Icons.error_outline_rounded),
      _Tone.busy => (MirPalette.card, MirPalette.ink600, Icons.hourglass_top_rounded),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(width: MirSpace.s8),
            Expanded(
              child: Text(
                banner.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MirType.caption.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  // Lingkaran 40 terlihat, area sentuh tetap 48 (Padding 4 ikut bisa diketuk).
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(4), child: _glass()),
    ),
  );

  Widget _glass() => MirPressable(
    onTap: onTap,
    color: const Color(0x66000000),
    shape: const CircleBorder(),
    semanticLabel: tooltip,
    child: SizedBox(width: 40, height: 40, child: Icon(icon, color: Colors.white, size: 22)),
  );
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: MirPalette.ink900,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(MirSpace.s24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: MirType.body.copyWith(color: Colors.white),
        ),
      ),
    ),
  );
}
