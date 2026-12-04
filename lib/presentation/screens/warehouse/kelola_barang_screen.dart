import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_mode.dart';
import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/auth/session_cubit.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import 'warehouse_widgets.dart';

/// Kelola barang (Mode Gudang, tab Barang): melengkapi barcode, foto, dan stok.
/// Rancangan: docs/design/kelola-barang.html · UX: docs/06-ux-kelola-barang.md
class KelolaBarangScreen extends StatefulWidget {
  const KelolaBarangScreen({super.key});

  @override
  State<KelolaBarangScreen> createState() => _KelolaBarangScreenState();
}

class _KelolaBarangScreenState extends State<KelolaBarangScreen> {
  final _search = TextEditingController();
  String _query = '';
  WhFilter _filter = WhFilter.incomplete;

  @override
  void initState() {
    super.initState();
    context.read<WarehouseCubit>().ensureLoaded();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<WhProduct> _visible(WarehouseState s) {
    final q = _query.trim().toLowerCase();
    final list = s.products.where((p) {
      if (!_filter.test(p)) return false;
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          (p.brand?.toLowerCase().contains(q) ?? false) ||
          (p.sku?.toLowerCase().contains(q) ?? false) ||
          p.units.any((u) => u.barcode?.contains(q) ?? false);
    }).toList();
    // Belum lengkap di atas, yang paling banyak kurangnya dulu.
    list.sort((a, b) {
      final m = b.missingCount.compareTo(a.missingCount);
      return m != 0 ? m : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  Future<void> _switchMode(MirAppMode current) async {
    final picked = await showMirModeSheet(context, current: current);
    if (picked != null) appMode.value = picked;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<WarehouseCubit>().state;
    final user = context.watch<SessionCubit>().state.user;
    final items = _visible(s);
    final bottom = MirDockNav.reservedHeight(context);
    // Layar lebar: isi di tengah, barang 2–3 kolom.
    final screenW = MediaQuery.sizeOf(context).width;
    final pad = MirLayout.hPadding(screenW);
    final cols = MirLayout.columns(screenW - pad.horizontal);
    final rows = MirLayout.chunk(items, cols);

    Widget body;
    if (!s.hasData && s.status == WhStatus.failure) {
      body = _LoadError(state: s);
    } else if (!s.hasData && s.status != WhStatus.ready) {
      body = MirSkeletonList(
        label: 'Memuat daftar barang',
        padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, MirSpace.s24),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () => context.read<WarehouseCubit>().load(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: pad,
              sliver: SliverToBoxAdapter(
                child: _Summary(
                  state: s,
                  filter: _filter,
                  onFilter: (f) => setState(() => _filter = f),
                  // Urutan sama dengan daftar yang terlihat (saringan + pencarian aktif).
                  todo: [
                    for (final p in items)
                      if (!p.complete) p.id,
                  ],
                  onStart: (ids) => context.push('/barang/lengkapi', extra: ids),
                ),
              ),
            ),
            SliverToBoxAdapter(child: _searchRow(context, pad)),
            SliverToBoxAdapter(child: _chips(s, pad)),
            if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottom),
                  child: _query.isNotEmpty
                      ? MirEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'Barang tidak ketemu',
                          message: 'Coba kata lain, atau scan barcode di kemasan.',
                          actionLabel: 'Scan barcode',
                          onAction: () => context.push('/gudang/scan'),
                        )
                      : MirEmptyState(
                          icon: Icons.task_alt_rounded,
                          title: _filter == WhFilter.incomplete
                              ? 'Semua barang sudah lengkap'
                              : _filter == WhFilter.inactive
                              ? 'Tidak ada barang nonaktif'
                              : 'Tidak ada barang',
                          message: _filter == WhFilter.incomplete
                              ? 'Barcode, foto, dan stok semua barang sudah terisi.'
                              : 'Tidak ada barang di saringan "${_filter.label}".',
                          actionLabel: 'Lihat semua',
                          onAction: () => setState(() => _filter = WhFilter.all),
                        ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, bottom),
                sliver: SliverList.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: MirSpace.s12),
                  itemBuilder: (_, i) => MirTileRow(
                    columns: cols,
                    children: [for (final p in rows[i]) _BarangRow(key: ValueKey(p.id), product: p)],
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return BlocListener<WarehouseCubit, WarehouseState>(
      // Muat ulang gagal, data lama tetap tampil: cukup diberi tahu.
      listenWhen: (a, b) => b.status == WhStatus.failure && b.hasData && a.status != b.status,
      listener: (context, st) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(st.error?.message ?? 'Gagal memuat ulang.'))),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s8, pad.right, MirSpace.s12),
                child: ValueListenableBuilder<MirAppMode>(
                  valueListenable: appMode,
                  builder: (context, mode, _) => MirGreetingHeader(
                    caption: s.hasData ? 'Mode Gudang · ${s.products.length} barang' : 'Mode Gudang',
                    title: 'Kelola barang',
                    trailing: [
                      MirModeSwitch(mode: mode, onTap: allowedModes.value.length > 1 ? () => _switchMode(mode) : null),
                      MirSoftAvatar(initials: user?.initials ?? '?', onTap: () => context.push('/settings')),
                    ],
                  ),
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchRow(BuildContext context, EdgeInsets pad) {
    return Padding(
      padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s12, pad.right, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama barang',
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: MirPalette.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
            ),
          ),
          const SizedBox(width: MirSpace.s8),
          Tooltip(
            message: 'Scan barcode',
            child: MirPressable(
              onTap: () => context.push('/gudang/scan'),
              color: context.mir.action,
              shape: RoundedRectangleBorder(borderRadius: MirRadius.mediaAll),
              semanticLabel: 'Scan barcode',
              child: SizedBox(
                width: 52,
                height: 52,
                child: Icon(Icons.qr_code_scanner_rounded, color: context.mir.onAction),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips(WarehouseState s, EdgeInsets pad) {
    const filters = WhFilter.values;
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: pad,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: MirSpace.s8),
        itemBuilder: (_, i) {
          final f = filters[i];
          return Center(
            child: FilterChip(
              label: Text(f == WhFilter.all ? f.label : '${f.label} · ${s.count(f)}'),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
            ),
          );
        },
      ),
    );
  }
}

/// Kartu ringkasan: berapa yang lengkap + jalan pintas saringan.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.state,
    required this.filter,
    required this.onFilter,
    required this.todo,
    required this.onStart,
  });
  final WarehouseState state;
  final WhFilter filter;
  final ValueChanged<WhFilter> onFilter;

  /// Barang belum lengkap di daftar yang terlihat.
  final List<int> todo;
  final ValueChanged<List<int>> onStart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = state.products.length;
    final done = state.completeCount;
    return MirSoftCard(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, 14, MirSpace.s16, MirSpace.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MirTag('Kelengkapan data', icon: Icons.task_alt_rounded),
          const SizedBox(height: MirSpace.s12),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '$done ', style: MirType.numberM),
                TextSpan(
                  text: 'dari $total barang lengkap',
                  style: MirType.bodyStrong.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
            style: TextStyle(color: cs.onSurface),
          ),
          const SizedBox(height: MirSpace.s8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 10,
              color: cs.primary,
              backgroundColor: MirPalette.green50,
              semanticsLabel: 'Kelengkapan data',
              semanticsValue: '${total == 0 ? 0 : (done * 100 / total).round()}%',
            ),
          ),
          const SizedBox(height: MirSpace.s12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (f, icon, label) in [
                  (WhFilter.noBarcode, Icons.qr_code_2_rounded, 'tanpa barcode'),
                  (WhFilter.noPhoto, Icons.photo_camera_outlined, 'tanpa foto'),
                  (WhFilter.noStock, Icons.inventory_2_outlined, 'stok kosong'),
                ]) ...[
                  if (f != WhFilter.noBarcode) const SizedBox(width: MirSpace.s8),
                  Expanded(
                    child: _MissTile(
                      count: state.count(f),
                      icon: icon,
                      label: label,
                      selected: filter == f,
                      onTap: () => onFilter(filter == f ? WhFilter.incomplete : f),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (state.count(WhFilter.inactive) > 0) ...[
            const SizedBox(height: MirSpace.s12),
            // Barang baru masuk nonaktif dengan harga perkiraan: dicek gudang, diaktifkan owner.
            MirPressable(
              onTap: () => onFilter(filter == WhFilter.inactive ? WhFilter.incomplete : WhFilter.inactive),
              color: filter == WhFilter.inactive ? MirStatus.warning.bg : const Color(0xFFFFF8EC),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: MirStatus.warning.fg.withValues(alpha: 0.35)),
              ),
              semanticLabel: '${state.count(WhFilter.inactive)} barang nonaktif perlu dicek. Ketuk untuk menyaring.',
              child: Padding(
                padding: const EdgeInsets.all(MirSpace.s12),
                child: Row(
                  children: [
                    Icon(Icons.fact_check_outlined, color: MirStatus.warning.fg),
                    const SizedBox(width: MirSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.count(WhFilter.inactive)} barang nonaktif perlu dicek',
                            style: MirType.bodyStrong.copyWith(color: MirStatus.warning.fg),
                          ),
                          Text(
                            'Periksa nama dan harga perkiraannya. Owner yang mengaktifkan.',
                            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: MirStatus.warning.fg),
                  ],
                ),
              ),
            ),
          ],
          if (todo.isNotEmpty) ...[
            const SizedBox(height: MirSpace.s12),
            // Satu per satu, otomatis lanjut: jauh lebih cepat untuk persiapan awal.
            MirPrimaryButton(
              label: 'Mulai lengkapi (${todo.length})',
              icon: Icons.playlist_play_rounded,
              onPressed: () => onStart(todo),
            ),
          ],
        ],
      ),
    );
  }
}

class _MissTile extends StatelessWidget {
  const _MissTile({
    required this.count,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int count;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$count $label. Ketuk untuk menyaring.',
      excludeSemantics: true,
      child: MirPressable(
        onTap: onTap,
        color: selected ? MirPalette.green50 : const Color(0xFFF2F6F1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? cs.primary : MirPalette.line, width: selected ? 2 : 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$count', style: MirType.numberM.copyWith(color: cs.onSurface)),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: cs.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(label, style: MirType.caption.copyWith(color: cs.onSurfaceVariant, height: 1.2)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarangRow extends StatelessWidget {
  const _BarangRow({super.key, required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = product;
    return Semantics(
      button: true,
      label:
          '${p.title}${p.isActive ? '' : ', nonaktif'}. '
          'Barcode ${p.hasBarcode ? 'ada' : 'belum ada'}, foto ${p.hasPhoto ? 'ada' : 'belum ada'}, '
          'stok ${qtyUnit(p.currentStock, p.baseUnitName)}.',
      excludeSemantics: true,
      child: MirSoftCard(
        onTap: () => context.push('/barang/${p.id}'),
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(width: 62, height: 62, child: MirProductImage(image: whImage(p), showLabel: false)),
            const SizedBox(width: MirSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MirType.item.copyWith(color: cs.onSurface, fontWeight: FontWeight.w700, height: 1.2),
                  ),
                  const SizedBox(height: 6),
                  if (!p.isActive) ...[
                    const WhPill(label: 'Nonaktif', status: MirStatus.warning),
                    const SizedBox(height: 4),
                  ],
                  WhStatusRow(product: p),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Gagal memuat tanpa data: jelaskan sebabnya dan beri jalan keluar.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.state});
  final WarehouseState state;

  @override
  Widget build(BuildContext context) {
    final code = state.error?.code;
    // Daftar barang (GET /sync/catalog) hanya untuk perangkat terdaftar.
    if (code == 'PERANGKAT_TIDAK_DIKENAL' || code == 'PERANGKAT_NONAKTIF' || code == 'PERANGKAT_TIDAK_COCOK') {
      return MirEmptyState(
        icon: Icons.phone_android_rounded,
        title: code == 'PERANGKAT_NONAKTIF' ? 'Perangkat dinonaktifkan' : 'Perangkat belum terdaftar',
        message: '${state.error!.message}\nMasuk ulang dan isi Kode perangkat dari admin → Perangkat (mis. K01).',
        actionLabel: 'Masuk ulang',
        onAction: () async {
          await context.read<SessionCubit>().logout();
          if (context.mounted) context.go('/login');
        },
      );
    }
    if (code == 'AKSES_DITOLAK') {
      return const MirEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Tidak punya akses',
        message: 'Kelola barang hanya untuk akun gudang, admin, atau owner.',
      );
    }
    return MirErrorState(
      title: 'Daftar barang belum bisa dimuat',
      message: state.error?.message ?? 'Coba lagi.',
      code: code,
      onRetry: () => context.read<WarehouseCubit>().load(),
    );
  }
}
