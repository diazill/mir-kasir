import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/printing/escpos.dart';
import '../../../core/printing/printer.dart';
import '../../../core/printing/printer_ui.dart';
import '../../../core/utils/ean13.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import '../../../data/warehouse/warehouse_service.dart';
import 'barcode_flow.dart';
import 'warehouse_widgets.dart';

/// Gambar barcode EAN-13 (garis + angka di bawah). Putih di belakang agar bisa discan dari layar.
class Ean13View extends StatelessWidget {
  const Ean13View({super.key, required this.code, this.height = 90});
  final String code;
  final double height;

  @override
  Widget build(BuildContext context) {
    // Barcode pabrik bukan EAN-13 (UPC, Code 128, dll.): tampilkan angkanya saja, tanpa gambar garis.
    if (!isValidEan13(code)) {
      return Semantics(
        label: 'Barcode $code',
        excludeSemantics: true,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          alignment: Alignment.center,
          child: Column(
            children: [
              Text(
                code,
                textAlign: TextAlign.center,
                style: MirType.numberM.copyWith(letterSpacing: 2, color: Colors.black),
              ),
              Text('Garis barcode muncul saat dicetak', style: MirType.caption.copyWith(color: Colors.black54)),
            ],
          ),
        ),
      );
    }
    return Semantics(
      label: 'Barcode $code',
      excludeSemantics: true,
      child: Container(
        color: Colors.white,
        // Tepi putih kiri-kanan ("quiet zone" ±11 modul) wajib agar pemindai bisa membaca.
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: height,
              width: double.infinity,
              child: CustomPaint(painter: _Ean13Painter(ean13Modules(code))),
            ),
            const SizedBox(height: 4),
            Text(
              '${code[0]}  ${code.substring(1, 7)}  ${code.substring(7)}',
              style: MirType.bodyStrong.copyWith(letterSpacing: 2, color: Colors.black),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ean13Painter extends CustomPainter {
  _Ean13Painter(this.modules);
  final List<bool> modules;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / modules.length;
    final p = Paint()..color = Colors.black;
    for (var i = 0; i < modules.length; i++) {
      if (modules[i]) canvas.drawRect(Rect.fromLTWH(i * w, 0, w + 0.3, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _Ean13Painter old) => old.modules != modules;
}

/// Buat barcode toko untuk satu kemasan, lalu tampilkan labelnya.
Future<void> createStoreBarcode(BuildContext context, WhProduct p, WhUnit u) async {
  final code = storeBarcodeFor(u.id);
  final ok = await showMirConfirm(
    context,
    title: 'Buat barcode toko?',
    message:
        'Untuk ${p.title} (${u.name}), kode $code.\n\n'
        'Pakai ini bila kemasan tidak punya barcode pabrik. Label ditempel di kemasan atau rak.',
    confirmLabel: 'Buat kode',
  );
  if (!ok || !context.mounted) return;

  final cubit = context.read<WarehouseCubit>();
  try {
    await cubit.service.setBarcode(u.id, code);
    cubit.applyBarcode(p.id, u.id, code);
    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    final updated = cubit.state.byId(p.id) ?? p;
    await showLabelPreview(context, updated, updated.units.firstWhere((x) => x.id == u.id));
  } on BarcodeTakenException catch (e) {
    if (context.mounted) await showBarcodeTakenDialog(context, code, e.owner);
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

/// Jumlah label + printer pilihan + tombol cetak (printer thermal Bluetooth 80 mm).
class _PrintLabelPanel extends StatefulWidget {
  const _PrintLabelPanel({required this.product, required this.unit});
  final WhProduct product;
  final WhUnit unit;

  @override
  State<_PrintLabelPanel> createState() => _PrintLabelPanelState();
}

class _PrintLabelPanelState extends State<_PrintLabelPanel> {
  int _copies = 1;

  Future<void> _print() {
    final p = widget.product;
    final u = widget.unit;
    return printOrPick(
      context,
      labelBytes(
        title: p.title,
        unitLine: u.isBase ? u.name : '${u.name} - isi ${qtyUnit(u.conversionQty, p.baseUnitName)}',
        barcode: u.barcode!,
        copies: _copies,
      ),
      done: _copies == 1 ? 'Label dikirim ke printer' : '$_copies label dikirim ke printer',
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final printer = context.watch<PrinterCubit>().state;
    Widget step(IconData icon, String tip, VoidCallback? onTap) => IconButton.filledTonal(
      tooltip: tip,
      onPressed: printer.busy ? null : onTap,
      icon: Icon(icon),
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Jumlah label', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
            ),
            step(Icons.remove_rounded, 'Kurangi', _copies > 1 ? () => setState(() => _copies--) : null),
            SizedBox(
              width: 48,
              child: Text(
                '$_copies',
                textAlign: TextAlign.center,
                style: MirType.price.copyWith(color: cs.onSurface),
              ),
            ),
            step(Icons.add_rounded, 'Tambah', _copies < 50 ? () => setState(() => _copies++) : null),
          ],
        ),
        const SizedBox(height: MirSpace.s8),
        Row(
          children: [
            Icon(Icons.print_outlined, size: 20, color: cs.onSurfaceVariant),
            const SizedBox(width: MirSpace.s8),
            Expanded(
              child: Text(
                printer.device == null ? 'Printer belum dipilih' : printer.device!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            TextButton(
              onPressed: printer.busy ? null : () => showPrinterPicker(context),
              style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
              child: Text(printer.device == null ? 'Pilih' : 'Ganti'),
            ),
          ],
        ),
        const SizedBox(height: MirSpace.s8),
        MirPrimaryButton(
          label: _copies == 1 ? 'Cetak label' : 'Cetak $_copies label',
          icon: Icons.print_rounded,
          loading: printer.busy,
          onPressed: _print,
        ),
        const SizedBox(height: MirSpace.s8),
        Text(
          'Kertas struk biasa bisa digunting lalu ditempel; lebih rapi pakai kertas stiker thermal 80 mm. '
          'Kasir juga bisa scan langsung dari layar ini.',
          style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Pratinjau label: nama barang, kemasan, barcode, lalu cetak ke printer thermal.
Future<void> showLabelPreview(BuildContext context, WhProduct p, WhUnit u) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: MirPalette.card,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(MirSpace.s16, 10, MirSpace.s8, MirSpace.s16 + MediaQuery.paddingOf(ctx).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WhSheetHeader(
              title: 'Label barcode',
              subtitle: isStoreBarcode(u.barcode) ? 'Barcode toko' : 'Barcode pabrik',
              onClose: () => Navigator.pop(ctx),
            ),
            const SizedBox(height: MirSpace.s12),
            Padding(
              padding: const EdgeInsets.only(right: MirSpace.s8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  // Bentuk label stiker: nama, kemasan, barcode.
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: MirPalette.ink300, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: MirType.item.copyWith(fontWeight: FontWeight.w800, color: Colors.black),
                              ),
                              Text(
                                u.isBase ? u.name : '${u.name} · ${qtyUnit(u.conversionQty, p.baseUnitName)}',
                                style: MirType.caption.copyWith(color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        Ean13View(code: u.barcode!),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: MirSpace.s16),
            Padding(
              padding: const EdgeInsets.only(right: MirSpace.s8),
              child: _PrintLabelPanel(product: p, unit: u),
            ),
            const SizedBox(height: MirSpace.s8),
            Padding(
              padding: const EdgeInsets.only(right: MirSpace.s8),
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: u.barcode!));
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Kode disalin')));
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text('Salin kode ${u.barcode}', style: TextStyle(color: cs.onSurface)),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
            ),
          ],
        ),
      );
    },
  );
}
