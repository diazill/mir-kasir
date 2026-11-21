import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_widgets.dart';
import '../../../core/utils/format.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';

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

class _KasirBody extends StatelessWidget {
  const _KasirBody();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;

    // TODO(POS-08): dari GET /pos/transactions. Sekarang data contoh.
    final total = sales.fold<int>(0, (s, e) => s + e.total);
    final cash = sales.where((s) => s.method == 'Tunai').fold<int>(0, (s, e) => s + e.total);
    final debt = sales.fold<int>(0, (s, e) => s + e.unpaid);
    final (cashV, cashU) = rupiahShort(cash);
    final (debtV, debtU) = rupiahShort(debt);

    // Grafik kumulatif per jam, 08.00–17.00 (usulan di luar PRD).
    final sorted = [...sales]..sort((a, b) => a.time.compareTo(b.time));
    double x(DateTime t) => ((t.hour + t.minute / 60) - 8) / 9;
    var run = 0;
    final points = <Offset>[const Offset(0, 0)];
    for (final s in sorted) {
      run += s.total;
      points.add(Offset(x(s.time).clamp(0, 1), total == 0 ? 0 : run / total * 0.92));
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
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, MirSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(child: MirTag('Penjualan hari ini', icon: Icons.trending_up_rounded)),
                  const SizedBox(width: MirSpace.s8),
                  Text('Contoh data', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: MirSpace.s12),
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
                      '${sales.length} nota sejak 08.00',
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
                lastLabel: sorted.isEmpty ? null : jam(sorted.last.time),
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
                          caption:
                              'Nota berjalan · ${cart.itemCount} barang · ${cart.customer.id == walkIn.id ? 'Umum' : cart.customer.name}',
                          title: rupiah(cart.previewTotal),
                          actionLabel: 'Lanjut',
                          onAction: () => context.push('/cart'),
                        ),
                      ),
              ),
            ),
            MirStatsRow(
              stats: [
                MirStat(Icons.description_outlined, 'Nota', '${sales.length}'),
                MirStat(Icons.payments_outlined, 'Tunai', cashV, cashU),
                MirStat(Icons.receipt_long_outlined, 'Bon', debtV, debtU),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _GudangBody extends StatelessWidget {
  const _GudangBody();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lowStock = products.where((p) => p.level != StockLevel.ok).length;

    // TODO(GDG-04): progres opname dari penyimpanan lokal / API. Sekarang contoh.
    const counted = 5, total = 8, match = 4, diff = 1;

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
          onTap: () => context.push('/stock/opname'),
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, MirSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(child: MirTag('Stok opname', icon: Icons.fact_check_outlined)),
                  const SizedBox(width: MirSpace.s8),
                  Text('Contoh data', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: MirSpace.s16),
              Row(
                children: [
                  const MirRing(value: counted / total, center: '$counted/$total', caption: 'dihitung', size: 140),
                  const SizedBox(width: MirSpace.s20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sisa dihitung', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                        Text('${total - counted} barang', style: MirType.numberM.copyWith(color: cs.onSurface)),
                        const SizedBox(height: MirSpace.s8),
                        kv('Sesuai', '$match'),
                        kv('Selisih', '$diff', color: MirPalette.warnText),
                        kv('Belum', '${total - counted}'),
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
                // TODO(GDG-02): jumlah dari API.
                child: MirMiniStat(
                  icon: Icons.move_to_inbox_outlined,
                  value: '3',
                  title: 'Terima barang',
                  subtitle: 'dari pemasok',
                  onTap: () => context.push('/stock/receive'),
                ),
              ),
              const SizedBox(width: MirSpace.gap),
              Expanded(
                child: MirMiniStat(
                  icon: Icons.inventory_2_outlined,
                  value: '$lowStock',
                  title: 'Stok menipis',
                  subtitle: 'perlu dipesan',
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
