import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_shell.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../core/printing/escpos.dart';
import '../../../core/printing/printer.dart';
import '../../../core/printing/printer_ui.dart';
import '../../../core/utils/ean13.dart';
import '../../../data/catalog/catalog_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/sales/sales.dart';
import '../../../data/update/app_update.dart';
import '../../widgets/app_update_card.dart';
import '../../widgets/training_mode.dart';
import '../../../data/warehouse/warehouse_cubit.dart';

/// Akun + printer thermal (POS-01, POS-07).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _reloading = false;

  /// Halaman uji: teks + barcode contoh, untuk memastikan printer tersambung dan barcode terbaca.
  List<int> _testPage() => labelBytes(
    title: 'Tes printer MIR Kasir',
    unitLine: 'Scan barcode ini dengan HP: harus terbaca',
    barcode: storeBarcodeFor(1),
  );

  /// Muat ulang katalog, data barang, dan nota hari ini dari server.
  Future<void> _reload() async {
    if (_reloading) return;
    setState(() => _reloading = true);
    final catalog = context.read<CatalogCubit>();
    final warehouse = context.read<WarehouseCubit>();
    final sales = context.read<SalesCubit>();
    await Future.wait([catalog.load(), warehouse.load(), sales.load()]);
    if (!mounted) return;
    setState(() => _reloading = false);
    final failed = catalog.state.status == CatalogStatus.failure || warehouse.state.status == WhStatus.failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed
              ? (catalog.state.error?.message ?? warehouse.state.error?.message ?? 'Sebagian data gagal dimuat.')
              : 'Data terbaru sudah dimuat',
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 32),
        title: const Text('Keluar dari akun?'),
        content: Text(
          CartController.instance.held.isEmpty
              ? 'Nota yang belum disimpan akan hilang.'
              : 'Nota yang belum disimpan dan ${CartController.instance.held.length} nota ditahan akan hilang.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            // Teks putih di atas merah; warna bawaan tombol tidak terbaca di latar merah.
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      CartController.instance.clearAll();
      // Penjualan staf sebelumnya tidak boleh terlihat oleh akun berikutnya.
      context.read<SalesCubit>().reset();
      await context.read<SessionCubit>().logout();
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final user = context.watch<SessionCubit>().state.user;
    final modes = allowedModes.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.xl),
        children: [
          // Akun
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: cs.primaryContainer,
                    child: Text(user?.initials ?? '?', style: t.titleLarge?.copyWith(color: cs.onPrimaryContainer)),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? 'Staf', style: t.titleLarge),
                        Text(
                          [user?.username, user?.email].whereType<String>().join(' · '),
                          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (modes.contains(MirAppMode.kasir)) const ToneChip('Kasir', tone: Tone.success),
                            if (modes.contains(MirAppMode.gudang)) const ToneChip('Gudang', tone: Tone.info),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          // Mode latihan: hanya owner/admin (tes dan demo).
          if (canUseTraining(user)) ...[
            const SectionHeader('Latihan'),
            const TrainingSwitchCard(),
            const SizedBox(height: Space.lg),
          ],
          const SectionHeader('Printer'),
          // Printer thermal Bluetooth 80 mm. Sekarang untuk label barcode; struk menyusul (POS-07).
          BlocBuilder<PrinterCubit, PrinterState>(
            builder: (context, printer) => Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconTile(
                          printer.device == null ? Icons.print_disabled_outlined : Icons.print_rounded,
                          tone: printer.device == null ? Tone.neutral : Tone.success,
                          size: 52,
                        ),
                        const SizedBox(width: Space.md - 2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(printer.device?.name ?? 'Belum dipilih', style: t.titleMedium),
                              Text(
                                printer.device == null
                                    ? 'Printer thermal Bluetooth 80 mm, untuk label barcode.'
                                    : 'Bluetooth · ${printer.device!.address}',
                                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: printer.busy ? null : () => showPrinterPicker(context),
                            child: Text(printer.device == null ? 'Pilih printer' : 'Ganti'),
                          ),
                        ),
                        if (printer.device != null) ...[
                          const SizedBox(width: Space.sm),
                          Expanded(
                            child: FilledButton(
                              onPressed: printer.busy
                                  ? null
                                  : () => printOrPick(context, _testPage(), done: 'Halaman uji dikirim'),
                              child: Text(printer.busy ? 'Mencetak…' : 'Cetak uji'),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: Space.sm),
                    Text(
                      'Cetak struk penjualan menyusul setelah nota tersimpan ke server.',
                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          const SectionHeader('Aplikasi'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                BlocBuilder<UpdateCubit, UpdateState>(
                  builder: (context, u) => ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('Versi aplikasi'),
                    subtitle: u.available == null ? null : Text('Versi ${u.available!.version} tersedia'),
                    trailing: Text(u.current ?? '-'),
                    onTap: u.available == null ? null : () => showAppUpdateSheet(context, u.available!),
                  ),
                ),
                const Divider(indent: Space.md, endIndent: Space.md),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Muat ulang data produk'),
                  subtitle: const Text('Ambil harga dan stok terbaru'),
                  onTap: _reload,
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
          OutlinedButton.icon(
            onPressed: _logout,
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.error,
              side: BorderSide(color: cs.error, width: 1.5),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar dari akun'),
          ),
        ],
      ),
    );
  }
}
