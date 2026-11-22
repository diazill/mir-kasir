import 'package:flutter/material.dart';

import '../tokens/mir_palette.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import 'mir_buttons.dart';

/// Keadaan kosong: ikon, judul, satu kalimat, satu tombol.
class MirEmptyState extends StatelessWidget {
  const MirEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(MirSpace.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(color: MirPalette.white, shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: MirSpace.s20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: MirType.title.copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: MirSpace.s8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: MirType.body.copyWith(color: cs.onSurfaceVariant),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: MirSpace.s24),
              MirSecondaryButton(label: actionLabel!, onPressed: onAction, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}

/// Keadaan gagal: pesan dari server apa adanya + "Coba lagi".
class MirErrorState extends StatelessWidget {
  const MirErrorState({super.key, required this.title, required this.message, required this.onRetry, this.code});
  final String title;
  final String message;
  final VoidCallback? onRetry;

  /// Kode dari backend, mis. `STOK_TIDAK_CUKUP`. Tampil kecil untuk dilaporkan.
  final String? code;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(MirSpace.s32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(color: MirPalette.dangerBg, shape: BoxShape.circle),
                child: const Icon(Icons.wifi_off_rounded, size: 40, color: MirPalette.dangerText),
              ),
              const SizedBox(height: MirSpace.s20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: MirType.title.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: MirSpace.s8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: MirType.body.copyWith(color: cs.onSurfaceVariant),
              ),
              if (code != null) ...[
                const SizedBox(height: MirSpace.s8),
                Text('Kode: $code', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
              ],
              const SizedBox(height: MirSpace.s24),
              MirSecondaryButton(label: 'Coba lagi', icon: Icons.refresh_rounded, onPressed: onRetry, expand: false),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog konfirmasi. Mengembalikan true bila aksi dipilih.
Future<bool> showMirConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
  bool destructive = false,
  IconData? icon,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null ? null : Icon(icon, size: 32, color: destructive ? MirPalette.dangerText : null),
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(MirSpace.s16, 0, MirSpace.s16, MirSpace.s16),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: MirPalette.dangerText, foregroundColor: MirPalette.white)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}
