import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import 'barang_detail_screen.dart';
import 'warehouse_widgets.dart';

/// Lengkapi beruntun: membuka barang yang belum lengkap satu per satu.
/// Begitu barcode, foto, dan stok terisi, otomatis lanjut ke barang berikutnya.
class LengkapiScreen extends StatefulWidget {
  const LengkapiScreen({super.key, required this.ids});

  /// Urutan barang yang dikerjakan (diambil dari daftar saat tombol ditekan).
  final List<int> ids;

  @override
  State<LengkapiScreen> createState() => _LengkapiScreenState();
}

class _LengkapiScreenState extends State<LengkapiScreen> {
  late List<int> _ids = List.of(widget.ids);
  int _i = 0;
  bool _finished = false;
  Timer? _auto;

  /// Status lengkap barang yang sedang dibuka, sebelum perubahan terakhir.
  bool? _wasComplete;

  /// Jeda singkat sebelum lanjut otomatis, supaya staf sempat melihat tanda lengkap.
  static const _autoDelay = Duration(milliseconds: 900);

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _next() {
    _auto?.cancel();
    _wasComplete = null;
    setState(() {
      if (_i + 1 < _ids.length) {
        _i++;
      } else {
        _finished = true;
      }
    });
  }

  void _restart(List<int> ids) {
    _auto?.cancel();
    _wasComplete = null;
    setState(() {
      _ids = ids;
      _i = 0;
      _finished = ids.isEmpty;
    });
  }

  /// Barang yang sedang dibuka baru saja lengkap → beri tanda, lalu lanjut sendiri.
  void _onChange(WarehouseState now) {
    if (_finished || _ids.isEmpty) return;
    final p = now.byId(_ids[_i]);
    if (p == null) return;
    final was = _wasComplete;
    _wasComplete = p.complete;
    if (was != false || !p.complete) return;
    HapticFeedback.mediumImpact();
    _auto?.cancel();
    final at = _i;
    _auto = Timer(MediaQuery.disableAnimationsOf(context) ? Duration.zero : _autoDelay, () {
      if (mounted && _i == at && !_finished) _next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<WarehouseCubit>().state;
    final width = MediaQuery.sizeOf(context).width;
    final pad = MirLayout.hPadding(width, max: 960);

    if (!_finished && _ids.isNotEmpty) _wasComplete ??= s.byId(_ids[_i])?.complete;

    return BlocListener<WarehouseCubit, WarehouseState>(
      listener: (_, now) => _onChange(now),
      child: Scaffold(
        body: SafeArea(
          bottom: _finished || _ids.isEmpty,
          child: _finished || _ids.isEmpty ? _done(context, s, pad) : _step(context, s, pad),
        ),
        // Di bottomNavigationBar (bukan di isi) agar notifikasi muncul di atasnya, tidak menutupi tombol.
        bottomNavigationBar: _finished || _ids.isEmpty ? null : _bar(context, s, pad),
      ),
    );
  }

  Widget _step(BuildContext context, WarehouseState s, EdgeInsets pad) {
    final cs = Theme.of(context).colorScheme;
    final p = s.byId(_ids[_i]);
    final n = _ids.length;
    final complete = p?.complete ?? false;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s8, pad.right, MirSpace.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  MirCircleButton(icon: Icons.close_rounded, tooltip: 'Berhenti', onPressed: () => context.pop()),
                  const SizedBox(width: MirSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Lengkapi beruntun · ${_i + 1} dari $n',
                            style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                        Text(
                          p?.title ?? 'Barang tidak ditemukan',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MirType.title.copyWith(color: cs.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: MirSpace.s12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (_i + (complete ? 1 : 0)) / n),
                  duration: MirMotion.of(context, MirMotion.base),
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    backgroundColor: MirPalette.green50,
                    semanticsLabel: 'Progres lengkapi',
                    semanticsValue: '${(v * 100).round()}%',
                  ),
                ),
              ),
              const SizedBox(height: MirSpace.s12),
              if (p != null)
                MirSwap(
                  id: complete,
                  alignment: Alignment.centerLeft,
                  child: complete
                      ? const WhInlineMessage(text: 'Lengkap! Lanjut ke barang berikutnya…', danger: false)
                      : Row(
                          children: [
                            Text('Yang kurang: ', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
                            Expanded(child: _Missing(product: p)),
                          ],
                        ),
                ),
            ],
          ),
        ),
        Expanded(
          child: p == null
              ? MirEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Barang tidak ditemukan',
                  message: 'Mungkin sudah dihapus di admin. Lewati saja.',
                  actionLabel: 'Lewati',
                  onAction: _next,
                )
              : ListView(
                  // Kunci per barang: gulir kembali ke atas saat ganti barang.
                  key: ValueKey(p.id),
                  padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s4, pad.right, MirSpace.s16),
                  children: [BarangSections(product: p, missingFirst: true)],
                ),
        ),
      ],
    );
  }

  /// Bilah bawah: Lewati / Berikutnya.
  Widget _bar(BuildContext context, WarehouseState s, EdgeInsets pad) {
    final last = _i + 1 >= _ids.length;
    final complete = s.byId(_ids[_i])?.complete ?? false;
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s12, pad.right, MirSpace.s12),
        decoration: const BoxDecoration(
          color: MirPalette.card,
          border: Border(top: BorderSide(color: MirPalette.line)),
        ),
        child: MirCentered(
          maxWidth: 640,
          // Belum lengkap: satu tombol Lewati (garis). Lengkap: Berikutnya (emas, utama).
          // Dua tombol dengan aksi sama hanya membingungkan.
          child: complete
              ? MirPrimaryButton(
                  label: last ? 'Selesai' : 'Berikutnya',
                  icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                  onPressed: _next,
                )
              : OutlinedButton.icon(
                  onPressed: _next,
                  icon: Icon(last ? Icons.flag_outlined : Icons.skip_next_rounded),
                  label: Text(last ? 'Selesai' : 'Lewati'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                ),
        ),
      ),
    );
  }

  Widget _done(BuildContext context, WarehouseState s, EdgeInsets pad) {
    final cs = Theme.of(context).colorScheme;
    final list = [for (final id in _ids) s.byId(id)].whereType<WhProduct>().toList();
    final left = [
      for (final p in list)
        if (!p.complete) p.id,
    ];
    final doneCount = list.length - left.length;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s32, pad.right, MirSpace.s24),
      child: MirCentered(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: MirPop(
                id: true,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(color: MirPalette.green50, shape: BoxShape.circle),
                  child: Icon(left.isEmpty ? Icons.task_alt_rounded : Icons.flag_rounded, size: 48, color: cs.primary),
                ),
              ),
            ),
            const SizedBox(height: MirSpace.s16),
            Text(
              left.isEmpty ? 'Semua sudah lengkap' : 'Putaran selesai',
              textAlign: TextAlign.center,
              style: MirType.screenTitle.copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: MirSpace.s8),
            Text(
              left.isEmpty
                  ? '$doneCount barang sudah punya barcode, foto, dan stok.'
                  : '$doneCount lengkap, ${left.length} masih kurang (dilewati atau belum selesai).',
              textAlign: TextAlign.center,
              style: MirType.body.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: MirSpace.s24),
            if (left.isNotEmpty) ...[
              MirPrimaryButton(label: 'Lanjutkan yang kurang (${left.length})', onPressed: () => _restart(left)),
              const SizedBox(height: MirSpace.s8),
            ],
            OutlinedButton(
              onPressed: () => context.pop(),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              child: const Text('Kembali ke daftar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Penanda yang belum ada saja (barcode / foto / stok).
class _Missing extends StatelessWidget {
  const _Missing({required this.product});
  final WhProduct product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (!p.hasBarcode) const WhPill(label: 'Barcode', status: MirStatus.danger),
        if (!p.hasPhoto) const WhPill(label: 'Foto', status: MirStatus.danger),
        if (p.stockEmpty) const WhPill(label: 'Stok', status: MirStatus.warning),
      ],
    );
  }
}
