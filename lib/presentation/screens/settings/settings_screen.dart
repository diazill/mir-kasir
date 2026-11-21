import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_shell.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../data/mock/cart_controller.dart';

/// Akun + printer thermal (POS-01, POS-07).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _paper = '58';
  bool _autoPrint = true;
  bool _connecting = false;
  String? _printer;

  Future<void> _connect() async {
    // TODO(POS-07): cari printer Bluetooth (paket ESC/POS menunggu model printer).
    setState(() => _connecting = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _printer = 'RPP02N (contoh)';
    });
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 32),
        title: const Text('Keluar dari akun?'),
        content: const Text('Keranjang yang belum disimpan akan hilang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      CartController.instance.clear();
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
          const SectionHeader('Printer struk'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconTile(Icons.print_rounded, tone: _printer == null ? Tone.neutral : Tone.success, size: 52),
                      const SizedBox(width: Space.md - 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_printer ?? 'Belum terhubung', style: t.titleMedium),
                            Text(
                              _printer == null ? 'Printer thermal Bluetooth' : 'Terhubung lewat Bluetooth',
                              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.md),
                  Text('Ukuran kertas', style: t.titleSmall),
                  const SizedBox(height: Space.sm),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: '58', label: Text('58 mm')),
                      ButtonSegment(value: '80', label: Text('80 mm')),
                    ],
                    selected: {_paper},
                    onSelectionChanged: (s) => setState(() => _paper = s.first),
                  ),
                  const SizedBox(height: Space.md),
                  if (_printer == null)
                    FilledButton.icon(
                      onPressed: _connecting ? null : _connect,
                      icon: _connecting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                          : const Icon(Icons.bluetooth_searching_rounded),
                      label: Text(_connecting ? 'Mencari printer…' : 'Cari printer'),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _printer = null),
                            child: const Text('Putuskan'),
                          ),
                        ),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(const SnackBar(content: Text('Mencetak halaman uji…'))),
                            child: const Text('Cetak uji'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.sm),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              value: _autoPrint,
              onChanged: (v) => setState(() => _autoPrint = v),
              contentPadding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.xs),
              title: const Text('Cetak otomatis'),
              subtitle: const Text('Struk langsung dicetak setelah transaksi tersimpan'),
            ),
          ),
          const SizedBox(height: Space.lg),
          const SectionHeader('Aplikasi'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('Versi aplikasi'),
                  trailing: Text('1.0.0'),
                ),
                const Divider(indent: Space.md, endIndent: Space.md),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Muat ulang data produk'),
                  subtitle: const Text('Ambil harga dan stok terbaru'),
                  onTap: () => ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Data produk diperbarui'))),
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
