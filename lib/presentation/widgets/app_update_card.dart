import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/design/widgets/mir_widgets.dart';
import '../../data/update/app_update.dart';

/// Kartu "Versi baru tersedia" di Beranda. Kosong bila sudah versi terbaru.
class AppUpdateCard extends StatefulWidget {
  const AppUpdateCard({super.key});

  @override
  State<AppUpdateCard> createState() => _AppUpdateCardState();
}

class _AppUpdateCardState extends State<AppUpdateCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<UpdateCubit>().check();
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = context.watch<UpdateCubit>().state.available;
    if (r == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: MirSpace.s12),
      child: MirActionCard(
        icon: Icons.system_update_rounded,
        title: 'Versi ${r.version} tersedia',
        subtitle: 'Lihat yang baru, lalu unduh',
        actionLabel: 'Lihat',
        onAction: () => showAppUpdateSheet(context, r),
      ),
    );
  }
}

String _date(DateTime d) {
  try {
    return DateFormat('d MMM yyyy', 'id_ID').format(d);
  } catch (_) {
    return DateFormat('d/M/yyyy').format(d);
  }
}

Future<void> showAppUpdateSheet(BuildContext context, AppRelease r) {
  final platform = context.read<UpdateCubit>().platform;
  final current = context.read<UpdateCubit>().state.current;

  Future<void> open(BuildContext ctx, ReleaseFile f) async {
    final ok = await platform.openUrl(f.url);
    if (!ok && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Browser tidak bisa dibuka di HP ini.')));
    }
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MirPalette.card,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final date = r.publishedAt == null ? null : _date(r.publishedAt!);
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(
            MirSpace.s16,
            MirSpace.s8,
            MirSpace.s16,
            MirSpace.s16 + MediaQuery.paddingOf(ctx).bottom,
          ),
          children: [
            Text('MIR Kasir ${r.version}', style: MirType.title.copyWith(color: cs.onSurface)),
            Text(
              [if (date != null) 'Terbit $date', if (current != null) 'Terpasang: $current'].join(' · '),
              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: MirSpace.s16),
            Text(plainNotes(r.notes), style: MirType.body.copyWith(color: cs.onSurface)),
            const SizedBox(height: MirSpace.s16),
            if (r.arm64 != null)
              MirPrimaryButton(
                label: 'Unduh (${r.arm64!.sizeLabel})',
                icon: Icons.download_rounded,
                onPressed: () => open(ctx, r.arm64!),
              ),
            if (r.legacy != null) ...[
              const SizedBox(height: MirSpace.s8),
              TextButton(
                onPressed: () => open(ctx, r.legacy!),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: Text('HP menolak memasang? Unduh versi HP lama (${r.legacy!.sizeLabel})'),
              ),
            ],
            const SizedBox(height: MirSpace.s8),
            Text(
              'Setelah unduhan selesai, buka file-nya lalu pilih Pasang. Data login tetap tersimpan.',
              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    },
  );
}
