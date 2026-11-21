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
import '../../presentation/screens/stock/stock_screen.dart';
import '../../presentation/screens/stock/stock_opname_screen.dart';
import '../../presentation/screens/sell/kasir_scan_screen.dart';
import '../../presentation/screens/transaction/cart_screen.dart';
import '../../presentation/screens/checkout/payment_screen.dart';
import '../../presentation/screens/checkout/cash_payment_screen.dart';
import '../../presentation/screens/checkout/qris_payment_screen.dart';
import '../../presentation/screens/checkout/success_receipt_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/warehouse/barang_detail_screen.dart';
import '../../presentation/screens/warehouse/barcode_flow.dart';
import '../../presentation/screens/warehouse/kelola_barang_screen.dart';
import '../../presentation/screens/warehouse/lengkapi_screen.dart';
import '../app_mode.dart';
import '../design/widgets/mir_shell.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();

/// Struktur navigasi:
/// - /splash, /login
/// - Kerangka dengan navigasi bawah: /home, /sell, /orders, /history, /stock
/// - Layar penuh di atas kerangka: /scanner, /cart, /checkout/*, /receipt,
///   /stock/opname, /stock/receive, /stock/barcode, /settings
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
      GoRoute(
        path: '/barang/:id',
        builder: (_, state) => BarangDetailScreen(productId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1),
      ),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, _) => const PaymentScreen()),
      GoRoute(path: '/checkout/cash', builder: (_, _) => const CashPaymentScreen()),
      GoRoute(path: '/checkout/transfer', builder: (_, _) => const QrisPaymentScreen()),
      GoRoute(path: '/receipt', builder: (_, _) => const SuccessReceiptScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/stock/opname', builder: (_, _) => const StockOpnameScreen()),
      GoRoute(
        path: '/stock/receive',
        builder: (_, _) => const ComingSoonScreen(
          title: 'Terima barang',
          icon: Icons.move_to_inbox_rounded,
          description: 'Pilih pembelian dari pemasok, lalu konfirmasi jumlah yang diterima. Stok bertambah otomatis.',
          prdRef: 'GDG-02',
        ),
      ),
      GoRoute(
        path: '/stock/barcode',
        builder: (_, _) => const ComingSoonScreen(
          title: 'Daftar barcode',
          icon: Icons.qr_code_2_rounded,
          description: 'Tempelkan barcode ke produk yang belum punya. Barcode langsung dikenali di kasir.',
          prdRef: 'GDG-05',
        ),
      ),
    ],
  );
}
