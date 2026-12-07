import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/sales/sales.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../widgets/app_update_card.dart';

/// Beranda gaya Soft UI (docs/design/soft-ui.html). Satu layar untuk dua mode:
/// komponen sama, isi berbeda.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _today() {
    try {
      return DateFormat('EEEE, d MMM', 'id_ID').format(DateTime.now());
    } catch (_) {
      return DateFormat('d/M').format(DateTime.now());
    }
  }

  Future<void> _switchMode(BuildContext context, MirAppMode current) async {
    final picked = await showMirModeSheet(
      context,
      current: current,
      note: CartController.instance.isEmpty ? null : 'Nota berjalan tetap tersimpan.',
    );
    if (picked != null) appMode.value = picked;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MirAppMode>(
      valueListenable: appMode,
      builder: (context, mode, _) {
        final user = context.watch<SessionCubit>().state.user;
        final kasir = mode == MirAppMode.kasir;
        final canSwitch = allowedModes.value.length > 1;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              // Layar lebar: isi di tengah, lebar maksimum MirLayout.maxContent.
              padding: MirLayout.hPadding(
                MediaQuery.sizeOf(context).width,
              ).copyWith(top: MirSpace.s8, bottom: MirSpace.s24),
              children: [
                MirGreetingHeader(
                  caption: '${_today()} · ${mode.label}',
                  title: 'Halo, ${user?.name.split(' ').first ?? 'Staf'}',
                  trailing: [
                    MirModeSwitch(mode: mode, onTap: canSwitch ? () => _switchMode(context, mode) : null),
                    MirSoftAvatar(initials: user?.initials ?? '?', onTap: () => context.push('/settings')),
                  ],
                ),
                const SizedBox(height: MirSpace.s12),
                const AppUpdateCard(),
                // Pindah mode: isi beranda berganti dengan pudar-silang.
                AnimatedSize(
                  duration: MirMotion.of(context, MirMotion.sheet),
                  curve: MirMotion.curve,
                  alignment: Alignment.topCenter,
                  child: MirSwap(
                    id: mode,
                    offsetY: 0.04,
                    alignment: Alignment.topCenter,
                    duration: MirMotion.sheet,
                    child: kasir ? const _KasirBody() : const _GudangBody(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KasirBody extends StatefulWidget {
  const _KasirBody();

  @override
  State<_KasirBody> createState() => _KasirBodyState();
}

class _KasirBodyState extends State<_KasirBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SalesCubit>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;
    final sales = context.watch<SalesCubit>().state;

    // Nota hari ini dari server (GET /pos/transactions). Nota batal tidak dihitung.
    final valid = sales.valid;
    final total = sales.total;
    final cash = sales.totalOf('tunai');
    final nonCash = total - cash;
    final (cashV, cashU) = rupiahShort(cash);
    final (nonCashV, nonCashU) = rupiahShort(nonCash);
    final loading = sales.status == SalesStatus.initial || sales.status == SalesStatus.loading;
    final failed = sales.status == SalesStatus.failure && sales.rows.isEmpty;

    // Grafik kumulatif per jam, 08.00–17.00 (usulan di luar PRD).
    final sorted = [...valid]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    double x(DateTime t) => ((t.hour + t.minute / 60) - 8) / 9;
    var run = 0;
    final points = <Offset>[const Offset(0, 0)];
    for (final s in sorted) {
      run += s.total;
      points.add(Offset(x(s.occurredAt).clamp(0, 1), total == 0 ? 0 : run / total * 0.92));
    }

    // HP: bertumpuk. Tablet/lebar: kiri aksi + grafik, kanan nota berjalan + ringkasan.
    return MirTwoPane(
      startFlex: 3,
      endFlex: 2,
      start: [
        MirActionCard(
          icon: Icons.shopping_cart_outlined,
          title: 'Siap melayani pembeli',
          subtitle: 'Scan atau cari barang',
          actionLabel: 'Mulai jual',
          onAction: () => context.go('/sell'),
        ),
        MirSoftCard(
          onTap: () => context.go('/history'),
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, MirSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(child: MirTag('Penjualan hari ini', icon: Icons.trending_up_rounded)),
                  const Spacer(),
                  if (!loading)
                    IconButton(
                      tooltip: 'Muat ulang',
                      onPressed: () => context.read<SalesCubit>().load(),
                      icon: Icon(Icons.refresh_rounded, color: cs.onSurfaceVariant),
                    ),
                ],
              ),
              const SizedBox(height: MirSpace.s8),
              if (loading)
                const MirShimmer(child: MirSkeletonBox(width: 200, height: 40))
              else if (failed)
                Text(
                  sales.error?.message ?? 'Penjualan gagal dimuat.',
                  style: MirType.body.copyWith(color: MirPalette.dangerText),
                )
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MirSwap(
                    id: total,
                    child: Text(rupiah(total), style: MirType.display.copyWith(color: cs.onSurface)),
                  ),
                ),
              const SizedBox(height: MirSpace.s8),
              Row(
                children: [
                  Text('Per jam', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
                  const SizedBox(width: MirSpace.s8),
                  Expanded(
                    child: Text(
                      loading ? '' : (valid.isEmpty ? 'Belum ada nota hari ini' : '${valid.length} nota hari ini'),
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              MirLineChart(
                points: points,
                lastLabel: sorted.isEmpty ? null : jam(sorted.last.occurredAt),
                xLabels: const ['08.00', '11.00', '14.00', '17.00'],
              ),
            ],
          ),
        ),
      ],
      end: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Nota berjalan muncul/hilang dengan halus.
            ListenableBuilder(
              listenable: cart,
              builder: (context, _) => AnimatedSize(
                duration: MirMotion.of(context, MirMotion.base),
                curve: MirMotion.curve,
                alignment: Alignment.topCenter,
                child: cart.isEmpty
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: MirSpace.gap),
                        child: MirRunningCard(
                          leading: MirPhotoStack(
                            images: [
                              for (final l in cart.lines)
                                l.product.imageAsset == null ? null : AssetImage(l.product.imageAsset!),
                            ],
                          ),
                          caption: 'Nota berjalan · ${cart.itemCount} barang',
                          title: rupiah(cart.previewTotal),
                          actionLabel: 'Lanjut',
                          onAction: () => context.push('/cart'),
                        ),
                      ),
              ),
            ),
            MirStatsRow(
              stats: [
                MirStat(Icons.description_outlined, 'Nota', loading ? '–' : '${valid.length}'),
                MirStat(Icons.payments_outlined, 'Tunai', loading ? '–' : cashV, loading ? '' : cashU),
                MirStat(Icons.qr_code_2_rounded, 'Transfer/QRIS', loading ? '–' : nonCashV, loading ? '' : nonCashU),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _GudangBody extends StatefulWidget {
  const _GudangBody();

  @override
  State<_GudangBody> createState() => _GudangBodyState();
}

class _GudangBodyState extends State<_GudangBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WarehouseCubit>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wh = context.watch<WarehouseCubit>().state;
    final list = wh.products;
    // Muat ulang di latar (data lama masih ada): angka lama tetap tampil.
    final loading = list.isEmpty && (wh.status == WhStatus.initial || wh.status == WhStatus.loading);

    // Semua angka dari data barang asli (GET /sync/catalog).
    final total = list.length;
    final complete = list.where((p) => p.complete).length;
    final noBarcode = list.where((p) => !p.hasBarcode).length;
    final noPhoto = list.where((p) => !p.hasPhoto).length;
    final empty = list.where((p) => p.stockEmpty).length;
    final low = list.where((p) => !p.stockEmpty && p.minStock > 0 && p.currentStock <= p.minStock).length;

    Widget kv(String k, String v, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: MirType.body.copyWith(color: cs.onSurface)),
          ),
          Text(v, style: MirType.bodyStrong.copyWith(color: color ?? cs.onSurface)),
        ],
      ),
    );

    String n(int v) => loading ? '–' : '$v';

    return MirTwoPane(
      startFlex: 3,
      endFlex: 2,
      start: [
        MirActionCard(
          icon: Icons.qr_code_scanner_rounded,
          title: 'Cek barang di rak',
          subtitle: 'Scan barcode kemasan',
          actionLabel: 'Scan',
          onAction: () => context.push('/gudang/scan'),
        ),
        MirSoftCard(
          onTap: () => context.go('/stock'),
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, MirSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MirTag('Kelengkapan barang', icon: Icons.fact_check_outlined),
              const SizedBox(height: MirSpace.s16),
              if (wh.status == WhStatus.failure && list.isEmpty)
                Text(
                  wh.error?.message ?? 'Data barang gagal dimuat.',
                  style: MirType.body.copyWith(color: MirPalette.dangerText),
                )
              else
                Row(
                  children: [
                    MirRing(
                      value: total == 0 ? 0 : complete / total,
                      center: loading ? '–' : '$complete/$total',
                      caption: 'lengkap',
                      size: 140,
                    ),
                    const SizedBox(width: MirSpace.s20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Belum lengkap', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                          Text(
                            loading ? '–' : '${total - complete} barang',
                            style: MirType.numberM.copyWith(color: cs.onSurface),
                          ),
                          const SizedBox(height: MirSpace.s8),
                          kv('Tanpa barcode', n(noBarcode)),
                          kv('Tanpa foto', n(noPhoto)),
                          kv('Stok kosong', n(empty), color: empty > 0 ? MirPalette.warnText : null),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
      end: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MirMiniStat(
                  icon: Icons.remove_shopping_cart_outlined,
                  value: n(empty),
                  title: 'Stok kosong',
                  subtitle: 'perlu diisi',
                  onTap: () => context.go('/stock'),
                ),
              ),
              const SizedBox(width: MirSpace.gap),
              Expanded(
                child: MirMiniStat(
                  icon: Icons.inventory_2_outlined,
                  value: n(low),
                  title: 'Stok menipis',
                  subtitle: 'di bawah batas',
                  onTap: () => context.go('/stock'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
