import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../design/widgets/mir_widgets.dart';
import 'printer.dart';

/// Lembar pilih printer dari daftar perangkat Bluetooth yang sudah dipasangkan di HP.
Future<PrinterDevice?> showPrinterPicker(BuildContext context) {
  final cubit = context.read<PrinterCubit>();
  return showModalBottomSheet<PrinterDevice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: MirPalette.card,
    builder: (_) => BlocProvider.value(value: cubit, child: const _PickerSheet()),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet();

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  List<PrinterDevice>? _devices;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _devices = null;
      _error = null;
    });
    try {
      final list = await context.read<PrinterCubit>().pairedPrinters();
      if (mounted) setState(() => _devices = list);
    } on PrinterException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Daftar Bluetooth tidak bisa dibaca di perangkat ini.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selected = context.watch<PrinterCubit>().state.device;
    final devices = _devices;
    return Padding(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, 0, MirSpace.s16, MirSpace.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Pilih printer', style: MirType.title.copyWith(color: cs.onSurface)),
          Text(
            'Printer harus dipasangkan dulu di Pengaturan HP → Bluetooth (PIN biasanya 0000 atau 1234).',
            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: MirSpace.s12),
          if (_error != null)
            _Note(text: _error!, danger: true)
          else if (devices == null)
            const Padding(
              padding: EdgeInsets.all(MirSpace.s24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (devices.isEmpty)
            const _Note(
              text:
                  'Belum ada perangkat Bluetooth yang dipasangkan. Nyalakan printer, pasangkan di Pengaturan HP → '
                  'Bluetooth, lalu tekan Muat ulang.',
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final d in devices)
                    Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        leading: Icon(Icons.print_rounded, color: cs.primary),
                        title: Text(d.name.isEmpty ? 'Tanpa nama' : d.name),
                        subtitle: Text(d.address),
                        trailing: d == selected ? Icon(Icons.check_circle_rounded, color: cs.primary) : null,
                        onTap: () async {
                          await context.read<PrinterCubit>().select(d);
                          if (context.mounted) Navigator.pop(context, d);
                        },
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: MirSpace.s8),
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Muat ulang'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.danger = false});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final s = danger ? MirStatus.danger : MirStatus.info;
    return Container(
      padding: const EdgeInsets.all(MirSpace.s12),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(14)),
      child: Text(text, style: MirType.body.copyWith(color: s.fg)),
    );
  }
}

/// Cetak [bytes] ke printer pilihan; belum memilih → lembar pilih printer dulu.
/// Gagal → dialog dengan pesan jelas dan pilihan ganti printer. True bila terkirim.
Future<bool> printOrPick(BuildContext context, List<int> bytes, {String done = 'Terkirim ke printer'}) async {
  final cubit = context.read<PrinterCubit>();
  if (cubit.state.device == null) {
    final d = await showPrinterPicker(context);
    if (d == null || !context.mounted) return false;
  }
  try {
    await cubit.printBytes(bytes);
    if (!context.mounted) return true;
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    return true;
  } on PrinterException catch (e) {
    if (!context.mounted) return false;
    HapticFeedback.heavyImpact();
    final change = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.print_disabled_outlined, size: 32),
        title: const Text('Belum tercetak'),
        content: Text(e.message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ganti printer')),
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Mengerti')),
        ],
      ),
    );
    if (change == true && context.mounted) await showPrinterPicker(context);
    return false;
  }
}
