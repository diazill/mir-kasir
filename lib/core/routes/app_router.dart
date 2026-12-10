import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/coming_soon_screen.dart';
import '../design/gallery_screen.dart';
import '../../presentation/shell/app_shell.dart';

import '../../presentation/screens/auth/splash_screen.dart';
import '../../presentation/screens/auth/login_screen.dart';
import '../../presentation/screens/home/home_screen.dart';
import '../../presentation/screens/sell/sell_screen.dart';
import '../../presentation/screens/orders/orders_screen.dart';
import '../../presentation/screens/history/history_screen.dart';
import '../../presentation/screens/history/sale_detail_screen.dart';
import '../../presentation/screens/stock/stock_screen.dart';
import '../../presentation/screens/sell/kasir_scan_screen.dart';
import '../../presentation/screens/transaction/cart_screen.dart';
import '../../presentation/screens/checkout/cash_payment_screen.dart';
import '../../presentation/screens/checkout/success_receipt_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/warehouse/barang_detail_screen.dart';
import '../../presentation/screens/warehouse/barcode_flow.dart';
import '../../presentation/screens/warehouse/edit_barang_screen.dart';
import '../../presentation/screens/warehouse/kelola_barang_screen.dart';
import '../../presentation/screens/warehouse/lengkapi_screen.dart';
import '../app_mode.dart';
import '../design/widgets/mir_shell.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();

/// Struktur navigasi:
/// - /splash, /login
/// - Kerangka dengan navigasi bawah: /home, /sell, /orders, /history, /stock
/// - Layar penuh di atas kerangka: /scanner, /cart, /checkout/*, /receipt,
///   /stock/receive, /settings, /gudang/scan, /barang/*
class AppRouter {
  AppRouter._();

  static final GoRouter router = create(navigatorKey: _rootKey);

  /// Membuat router baru (test memakai satu router per test).
  static GoRouter create({GlobalKey<NavigatorState>? navigatorKey}) => GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      // Galeri komponen design system (pengembangan).
      GoRoute(path: '/design', builder: (_, _) => const GalleryScreen()),

      // Tab berjajar seperti lembaran: bisa digeser dengan jari atau diketuk (meniru myKamusPersonal).
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) => ShellPager(shell: shell, children: children),
        branches: [
          StatefulShellBranch(
            // Disiapkan sejak awal agar halaman di sebelah sudah terlihat saat digeser.
            preload: true,
            routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            // Disiapkan sejak awal agar halaman di sebelah sudah terlihat saat digeser.
            preload: true,
            routes: [GoRoute(path: '/sell', builder: (_, _) => const SellScreen())],
          ),
          StatefulShellBranch(
            // Disiapkan sejak awal agar halaman di sebelah sudah terlihat saat digeser.
            preload: true,
            routes: [GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen())],
          ),
          StatefulShellBranch(
            // Disiapkan sejak awal agar halaman di sebelah sudah terlihat saat digeser.
            preload: true,
            routes: [GoRoute(path: '/history', builder: (_, _) => const HistoryScreen())],
          ),
          StatefulShellBranch(
            // Disiapkan sejak awal agar halaman di sebelah sudah terlihat saat digeser.
            preload: true,
            routes: [
              GoRoute(
                path: '/stock',
                // Mode Gudang: Kelola barang. Mode Kasir: cek stok.
                builder: (_, state) => ValueListenableBuilder<MirAppMode>(
                  valueListenable: appMode,
                  builder: (_, mode, _) => mode == MirAppMode.gudang
                      ? const KelolaBarangScreen()
                      : StockScreen(initialFilter: state.uri.queryParameters['filter']),
                ),
              ),
            ],
          ),
        ],
      ),

      // Scan kasir: kamera di atas, barang ter-scan langsung masuk daftar di bawah.
      GoRoute(path: '/scanner', builder: (_, _) => const KasirScanScreen()),
      // Kelola barang (Mode Gudang).
      GoRoute(
        path: '/gudang/scan',
        builder: (_, state) =>
            WarehouseScanScreen(target: state.extra is ScanTarget ? state.extra as ScanTarget : null),
      ),
      // Harus sebelum /barang/:id.
      GoRoute(
        path: '/barang/lengkapi',
        builder: (_, state) => LengkapiScreen(ids: state.extra is List<int> ? state.extra as List<int> : const []),
      ),
      // Ubah data barang dan harga per satuan (online).
      GoRoute(
        path: '/barang/:id/ubah',
        builder: (_, state) => EditBarangScreen(productId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1),
      ),
      GoRoute(
        path: '/barang/:id',
        builder: (_, state) => BarangDetailScreen(productId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1),
      ),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      // Keputusan pemilik (7 Des 2026): sementara hanya tunai. QRIS menyusul sebagai QR yang dibuat
      // aplikasi per nota; transfer tidak dipakai. Tombol "Bayar" langsung ke layar tunai.
      GoRoute(path: '/checkout', redirect: (_, _) => '/checkout/cash'),
      GoRoute(path: '/checkout/cash', builder: (_, _) => const CashPaymentScreen()),
      GoRoute(path: '/receipt', builder: (_, _) => const SuccessReceiptScreen()),
      // Detail nota dari Riwayat + cetak ulang (tidak membuat transaksi baru).
      GoRoute(
        path: '/nota/:id',
        builder: (_, state) => SaleDetailScreen(saleId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/stock/receive',
        builder: (_, _) => const ComingSoonScreen(
          title: 'Terima barang',
          icon: Icons.move_to_inbox_rounded,
          description: 'Pilih pembelian dari pemasok, lalu konfirmasi jumlah yang diterima. Stok bertambah otomatis.',
          prdRef: 'GDG-02',
        ),
      ),
    ],
  );
}
