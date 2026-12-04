import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_mode.dart';
import '../../core/design/widgets/mir_widgets.dart';
import '../../data/warehouse/warehouse_cubit.dart';

/// Kerangka utama dengan navigasi pil melayang (Soft UI). Tujuan mengikuti mode:
/// Kasir: Beranda, Pesanan, [Jual], Riwayat, Stok
/// Gudang: Beranda, Terima, [Scan], Lengkapi, Barang
/// Tombol tengah lebih besar: aksi utama tiap mode.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  // Cabang di router: 0 home, 1 sell, 2 orders, 3 history, 4 stock.
  static const _stockBranch = 4;

  /// Urutan cabang di bilah Mode Kasir (kiri ke kanan); dipakai juga untuk geser.
  static const kasirOrder = [0, 2, 1, 3, 4];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MirAppMode>(
      valueListenable: appMode,
      builder: (context, mode, _) {
        final kasir = mode == MirAppMode.kasir;
        // Pesanan online belum tersambung ke server (POS-09): belum ada angka untuk lencana.
        const newOrders = 0;

        final items = kasir
            ? [
                const MirDockItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Beranda'),
                MirDockItem(
                  icon: Icons.local_shipping_outlined,
                  activeIcon: Icons.local_shipping_rounded,
                  label: 'Pesanan',
                  badge: newOrders,
                ),
                const MirDockItem(
                  icon: Icons.add_rounded,
                  activeIcon: Icons.shopping_cart_rounded,
                  label: 'Jual',
                  center: true,
                ),
                const MirDockItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Riwayat',
                ),
                const MirDockItem(
                  icon: Icons.inventory_2_outlined,
                  activeIcon: Icons.inventory_2_rounded,
                  label: 'Stok',
                ),
              ]
            : const [
                MirDockItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Beranda'),
                // GDG-02 belum tersambung: tanpa lencana jumlah sampai ada data dari server.
                MirDockItem(icon: Icons.move_to_inbox_outlined, label: 'Terima'),
                MirDockItem(icon: Icons.qr_code_scanner_rounded, label: 'Scan', center: true),
                // Lengkapi barcode, foto, dan stok barang satu per satu.
                MirDockItem(icon: Icons.fact_check_outlined, label: 'Lengkapi'),
                // Kelola barang: barcode, foto, dan stok (docs/06-ux-kelola-barang.md).
                MirDockItem(icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, label: 'Barang'),
              ];

        // Posisi tab aktif di bilah. Mode Gudang: hanya Beranda dan Stok berupa tab.
        final selected = kasir ? kasirOrder.indexOf(shell.currentIndex) : (shell.currentIndex == _stockBranch ? 4 : 0);

        void onSelect(int i) {
          if (kasir) {
            final b = kasirOrder[i];
            shell.goBranch(b, initialLocation: b == shell.currentIndex);
            return;
          }
          switch (i) {
            case 0:
              shell.goBranch(0, initialLocation: shell.currentIndex == 0);
            case 1:
              context.push('/stock/receive');
            case 2:
              context.push('/gudang/scan');
            case 3:
              final todo = [
                for (final p in context.read<WarehouseCubit>().state.products)
                  if (!p.complete) p.id,
              ];
              // Data barang belum dimuat atau semua sudah lengkap: buka daftar barang.
              if (todo.isEmpty) {
                shell.goBranch(_stockBranch);
              } else {
                context.push('/barang/lengkapi', extra: todo);
              }
            case 4:
              shell.goBranch(_stockBranch, initialLocation: shell.currentIndex == _stockBranch);
          }
        }

        // Tab yang menampilkan angka stok: Stok, dan Beranda Mode Gudang.
        final showsStock = shell.currentIndex == _stockBranch || (!kasir && shell.currentIndex == 0);

        return _StockFreshness(
          active: showsStock,
          child: Scaffold(
            body: shell,
            // Pindah mode: tujuan navigasi berganti dengan pudar-silang.
            bottomNavigationBar: MirSwap(
              id: mode,
              offsetY: 0,
              alignment: Alignment.bottomCenter,
              child: MirDockNav(items: items, currentIndex: selected, onTap: onSelect),
            ),
          ),
        );
      },
    );
  }
}

/// Stok di server berubah terus (penjualan HP lain, pesanan toko online, koreksi di admin).
/// Saat tab yang menampilkan stok dibuka, atau aplikasi kembali dari latar belakang,
/// daftar dimuat ulang bila sudah lebih dari 1 menit. Data lama tetap tampil selama memuat.
class _StockFreshness extends StatefulWidget {
  const _StockFreshness({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_StockFreshness> createState() => _StockFreshnessState();
}

class _StockFreshnessState extends State<_StockFreshness> {
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: _refresh);

  void _refresh() {
    if (!mounted || !widget.active) return;
    context.read<WarehouseCubit>().refreshIfStale();
  }

  @override
  void initState() {
    super.initState();
    _life;
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void didUpdateWidget(covariant _StockFreshness old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Isi tab disusun berjajar seperti lembaran (PageView), meniru myKamusPersonal:
/// - geser jari ke kiri/kanan: halaman mengikuti jari, lalu pindah tab;
/// - ketuk tab di bilah bawah: halaman bergeser ke tab itu (lompatan jauh
///   dipotong ke tab sebelahnya dulu, agar tidak melewati semua halaman);
/// - semua tab tetap hidup (posisi gulir dan isian tidak hilang).
/// Mode Gudang hanya punya dua tab yang bisa digeser: Beranda dan Stok.
class ShellPager extends StatefulWidget {
  const ShellPager({super.key, required this.shell, required this.children});
  final StatefulNavigationShell shell;
  final List<Widget> children;

  @override
  State<ShellPager> createState() => _ShellPagerState();
}

class _ShellPagerState extends State<ShellPager> {
  static const _kasirPages = AppShell.kasirOrder;
  static const _gudangPages = [0, AppShell._stockBranch];

  late List<int> _pages = _pagesFor(appMode.value);
  late final PageController _pc = PageController(initialPage: _pageOf(widget.shell.currentIndex));

  /// Benar selama halaman bergerak karena ketukan tab (bukan geser jari).
  bool _fromTap = false;

  List<int> _pagesFor(MirAppMode m) => m == MirAppMode.kasir ? _kasirPages : _gudangPages;
  int _pageOf(int branch) => _pages.indexOf(branch).clamp(0, _pages.length - 1);

  @override
  void initState() {
    super.initState();
    appMode.addListener(_onMode);
  }

  @override
  void dispose() {
    appMode.removeListener(_onMode);
    _pc.dispose();
    super.dispose();
  }

  void _onMode() {
    setState(() => _pages = _pagesFor(appMode.value));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pc.hasClients) _pc.jumpToPage(_pageOf(widget.shell.currentIndex));
    });
  }

  @override
  void didUpdateWidget(covariant ShellPager old) {
    super.didUpdateWidget(old);
    final target = _pageOf(widget.shell.currentIndex);
    if (!_pc.hasClients) return;
    final current = _pc.page?.round() ?? target;
    if (current == target || _pages[target] != widget.shell.currentIndex) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      _pc.jumpToPage(target);
      return;
    }
    _fromTap = true;
    // Lompatan lebih dari satu tab: langsung ke sebelah tujuan, lalu geser satu halaman.
    if ((target - current).abs() > 1) {
      _pc.jumpToPage(target > current ? target - 1 : target + 1);
    }
    _pc
        .animateToPage(target, duration: const Duration(milliseconds: 300), curve: MirMotion.curve)
        .whenComplete(() => _fromTap = false);
  }

  void _onPageChanged(int page) {
    if (_fromTap) return;
    final branch = _pages[page];
    if (branch != widget.shell.currentIndex) {
      HapticFeedback.selectionClick();
      widget.shell.goBranch(branch);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView(
          controller: _pc,
          physics: const BouncingScrollPhysics(),
          onPageChanged: _onPageChanged,
          children: [
            for (final b in _pages)
              _KeepAlive(
                child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: widget.children[b]),
              ),
          ],
        ),
        // Tab yang tidak ada di mode ini tetap hidup tapi tersembunyi.
        for (final (b, child) in widget.children.indexed)
          if (!_pages.contains(b)) Offstage(child: TickerMode(enabled: false, child: child)),
      ],
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
