import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/printing/printer.dart';
import 'core/routes/app_router.dart';
import 'core/design/theme/mir_theme.dart';
import 'data/api/mir_api.dart';
import 'data/auth/auth_service.dart';
import 'data/auth/session.dart';
import 'data/auth/session_cubit.dart';
import 'data/catalog/catalog_cubit.dart';
import 'data/catalog/catalog_source.dart';
import 'data/models/product_model.dart';
import 'data/models/cart_item_model.dart';
import 'data/models/transaction_model.dart';
import 'data/mock/cart_controller.dart';
import 'data/sales/pos_service.dart';
import 'data/sales/sales.dart';
import 'data/sales/store_info.dart';
import 'data/update/app_update.dart';
import 'presentation/widgets/training_mode.dart';
import 'data/warehouse/demo_warehouse_service.dart';
import 'data/warehouse/warehouse_cubit.dart';
import 'data/warehouse/warehouse_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  await Hive.initFlutter();
  Hive.registerAdapter(ProductModelAdapter());
  Hive.registerAdapter(CartItemModelAdapter());
  Hive.registerAdapter(TransactionModelAdapter());

  // Nota berjalan dan nota ditahan disimpan di HP: tidak hilang saat aplikasi ditutup.
  if (!kMirDemo) await CartController.instance.attachStore(HiveCartStore());

  // Sentry dinonaktifkan sementara (lihat docs/checklist-prd-03.md).
  runApp(MirKasirApp(storeCache: kMirDemo ? null : HiveCartStore(key: 'toko')));
}

/// `--dart-define=MIR_DEMO=true`: pakai data contoh dan login palsu, tanpa internet.
const kMirDemo = bool.fromEnvironment('MIR_DEMO');

/// Akar aplikasi. Semua layanan memakai satu [MirApi] bersama supaya token
/// login ikut terkirim ke katalog, gudang, dan kasir.
/// Parameter diisi oleh tes; kosong = API Laravel (atau demo bila MIR_DEMO).
class MirKasirApp extends StatefulWidget {
  const MirKasirApp({
    super.key,
    this.catalog,
    this.auth,
    this.sessionStore,
    this.warehouse,
    this.sales,
    this.printerPort,
    this.printerStore,
    this.storeInfo,
    this.storeCache,
  });

  final CatalogSource? catalog;
  final AuthService? auth;
  final SessionStore? sessionStore;
  final WarehouseService? warehouse;
  final SalesService? sales;
  final PrinterPort? printerPort;
  final PrinterStore? printerStore;

  /// Kepala struk (`GET /store`) dan salinannya di HP.
  final StoreInfoService? storeInfo;
  final CartStore? storeCache;

  @override
  State<MirKasirApp> createState() => _MirKasirAppState();
}

class _MirKasirAppState extends State<MirKasirApp> {
  late final MirApi _api = MirApi();
  late final CatalogSource _catalog =
      widget.catalog ?? (kMirDemo ? const MockCatalogSource() : KasirCatalogSource(_api));
  late final AuthService _auth = widget.auth ?? (kMirDemo ? const DemoAuthService() : ApiAuthService(_api));
  late final SessionStore _store = widget.sessionStore ?? (kMirDemo ? MemorySessionStore() : SecureSessionStore());
  late final WarehouseService _warehouse =
      widget.warehouse ?? (kMirDemo ? DemoWarehouseService() : ApiWarehouseService(_api));
  late final SalesService _sales = widget.sales ?? (kMirDemo ? const EmptySalesService() : ApiSalesService(_api));
  late final StoreInfoService _storeInfo =
      widget.storeInfo ?? (kMirDemo ? const DefaultStoreInfoService() : ApiStoreInfoService(_api));

  @override
  void initState() {
    super.initState();
    if (!kMirDemo) CartController.instance.pos = ApiPosService(_api);
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _api),
        RepositoryProvider<WarehouseService>.value(value: _warehouse),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => SessionCubit(auth: _auth, store: _store, api: _api),
          ),
          BlocProvider(create: (_) => CatalogCubit(_catalog)..load()),
          // Dimuat saat layar Kelola barang pertama kali dibuka.
          BlocProvider(create: (_) => WarehouseCubit(_warehouse)),
          // Nota hari ini (Beranda kasir, Riwayat).
          BlocProvider(create: (_) => SalesCubit(_sales)),
          // Cek versi baru (GET /app/kasir/latest dari dashboard), sekali per aplikasi dibuka.
          BlocProvider(
            create: (_) =>
                UpdateCubit(kMirDemo ? const NoUpdateService() : ApiUpdateService(_api), const ChannelAppPlatform()),
          ),
          // Kepala struk: salinan di HP dulu, diperbarui dari server setelah masuk.
          BlocProvider(create: (_) => StoreInfoCubit(_storeInfo, cache: widget.storeCache)..restore()),
          // Printer thermal Bluetooth (label barcode dan struk).
          BlocProvider(
            create: (_) => PrinterCubit(
              widget.printerPort ?? const BluetoothPrinterPort(),
              widget.printerStore ?? (kMirDemo ? MemoryPrinterStore() : const SecurePrinterStore()),
            )..restore(),
          ),
        ],
        child: BlocListener<SessionCubit, SessionState>(
          // Setelah masuk (atau ganti akun): daftar Jual diambil ulang dengan data login
          // (satuan, barcode, stok asli dari /sync/catalog).
          listenWhen: (a, b) => b.status == SessionStatus.signedIn && a.session?.token != b.session?.token,
          listener: (context, _) {
            // Ganti akun: mode latihan tidak boleh terbawa ke staf lain.
            CartController.instance.stopTraining();
            context.read<CatalogCubit>().load();
            context.read<StoreInfoCubit>().load();
          },
          child: BlocListener<CatalogCubit, CatalogState>(
            // Stok dan harga pratinjau di nota (juga nota ditahan) mengikuti data terbaru.
            listenWhen: (a, b) => b.status == CatalogStatus.ready && a.fetchedAt != b.fetchedAt,
            listener: (_, state) => CartController.instance.refreshProducts(state.products),
            child: MaterialApp.router(
              title: 'MirKasir',
              debugShowCheckedModeBanner: false,
              // Selalu terang: mudah dibaca di toko dan untuk pengguna lanjut usia.
              theme: MirTheme.light,
              themeMode: ThemeMode.light,
              routerConfig: AppRouter.router,
              // Pita "MODE LATIHAN" di atas semua layar selama mode latihan menyala.
              builder: (context, child) =>
                  TrainingFrame(navigatorKey: AppRouter.router.routerDelegate.navigatorKey, child: child!),
            ),
          ),
        ),
      ),
    );
  }
}
