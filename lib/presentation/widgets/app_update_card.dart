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
        subtitle: 'Lihat yang baru, lalu perbarui',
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
  final cubit = context.read<UpdateCubit>();
  final platform = cubit.platform;
  final current = cubit.state.current;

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
            BlocProvider.value(value: cubit, child: const _InstallPanel()),
            const SizedBox(height: MirSpace.s16),
            // Cadangan: unduh lewat browser lalu pasang manual.
            Text(
              'Tidak bisa? Unduh lewat browser, buka file-nya, lalu pilih Pasang.',
              style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
            ),
            if (r.arm64 != null)
              TextButton(
                onPressed: () => open(ctx, r.arm64!),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: Text('Unduh lewat browser (${r.arm64!.sizeLabel})'),
              ),
            if (r.legacy != null)
              TextButton(
                onPressed: () => open(ctx, r.legacy!),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: Text('HP menolak memasang? Versi HP lama (${r.legacy!.sizeLabel})'),
              ),
          ],
        ),
      );
    },
  );
}

/// Tombol pembaruan di dalam aplikasi sesuai tahapnya: perbarui → unduh (progres, batal) → izin → pasang.
class _InstallPanel extends StatelessWidget {
  const _InstallPanel();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<UpdateCubit>();
    final s = context.watch<UpdateCubit>().state;
    final note = MirType.caption.copyWith(color: cs.onSurfaceVariant);

    switch (s.step) {
      case InstallStep.downloading:
        final pct = (s.progress * 100).clamp(0, 100).round();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mengunduh… $pct%', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
            const SizedBox(height: MirSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: s.progress > 0 ? s.progress : null, minHeight: 10),
            ),
            const SizedBox(height: MirSpace.s4),
            Text('Aplikasi tetap bisa dipakai. Jangan tutup lembar ini sampai selesai.', style: note),
            TextButton(
              onPressed: cubit.cancelDownload,
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('Batal'),
            ),
          ],
        );
      case InstallStep.needsPermission:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sekali saja: izinkan MIR Kasir memasang pembaruan. Di layar berikutnya, nyalakan '
              '"Izinkan dari sumber ini", lalu kembali ke sini dan tekan Pasang.',
              style: MirType.body.copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: MirSpace.s12),
            OutlinedButton.icon(
              onPressed: cubit.platform.openInstallSettings,
              icon: const Icon(Icons.settings_rounded),
              label: const Text('Buka pengaturan izin'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: MirSpace.s8),
            MirPrimaryButton(label: 'Pasang', icon: Icons.install_mobile_rounded, onPressed: cubit.install),
          ],
        );
      case InstallStep.ready:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Di layar Android, pilih Pasang. Aplikasi akan tertutup sebentar lalu bisa dibuka lagi. '
              'Data login dan nota tetap tersimpan.',
              style: MirType.body.copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: MirSpace.s12),
            MirPrimaryButton(
              label: 'Buka layar pasang lagi',
              icon: Icons.install_mobile_rounded,
              onPressed: cubit.install,
            ),
          ],
        );
      case InstallStep.failed:
      case InstallStep.idle:
        final size = context.read<UpdateCubit>().state.available?.arm64?.sizeLabel;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s.step == InstallStep.failed && s.error != null) ...[
              Text(
                s.error!,
                style: MirType.body.copyWith(color: cs.error, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: MirSpace.s8),
            ],
            MirPrimaryButton(
              label: s.step == InstallStep.failed
                  ? 'Coba lagi'
                  : (size == null ? 'Perbarui sekarang' : 'Perbarui sekarang ($size)'),
              icon: Icons.system_update_rounded,
              onPressed: cubit.install,
            ),
            const SizedBox(height: MirSpace.s4),
            Text('Diunduh dan dipasang dari dalam aplikasi. Data login dan nota tetap tersimpan.', style: note),
          ],
        );
    }
  }
}
