import 'package:flutter/material.dart';

import '../theme/mir_colors.dart';
import '../tokens/mir_palette.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';

/// Lencana status: ikon + teks, tidak warna saja.
class MirStatusBadge extends StatelessWidget {
  const MirStatusBadge(this.label, {super.key, this.status = MirStatus.neutral, this.icon});
  final String label;
  final MirStatus status;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: status.bg, borderRadius: BorderRadius.circular(14)),
      child: Text.rich(
        TextSpan(
          children: [
            if (icon != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(icon, size: 16, color: status.fg),
                ),
              ),
            TextSpan(text: label),
          ],
        ),
        style: MirType.caption.copyWith(color: status.fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}

sealed class MirSyncState {
  const MirSyncState();
}

class MirSynced extends MirSyncState {
  const MirSynced(this.time);

  /// Jam sinkron terakhir, mis. "08.02".
  final String time;
}

class MirSyncPending extends MirSyncState {
  const MirSyncPending(this.count);

  /// Jumlah nota yang belum terkirim.
  final int count;
}

class MirSyncOffline extends MirSyncState {
  const MirSyncOffline();
}

/// Status sinkron. `onDark` untuk dipakai di kepala hijau.
class MirSyncChip extends StatelessWidget {
  const MirSyncChip({super.key, required this.state, this.onDark = false, this.onTap});
  final MirSyncState state;
  final bool onDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (label, dot) = switch (state) {
      MirSynced(:final time) => ('Tersinkron $time', const Color(0xFF8FE3A8)),
      MirSyncPending(:final count) => ('$count nota belum terkirim', MirPalette.gold500),
      MirSyncOffline() => ('Tanpa sinyal', MirPalette.ink300),
    };
    final fg = onDark ? MirPalette.white : MirPalette.ink900;
    final bg = onDark ? const Color(0x24FFFFFF) : MirPalette.white;

    return Semantics(
      button: onTap != null,
      label: 'Status sinkron: $label',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: MirType.caption.copyWith(color: fg, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip kecil di kepala hijau, mis. "5 nota".
class MirHeadChip extends StatelessWidget {
  const MirHeadChip(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: 6),
      decoration: const ShapeDecoration(color: Color(0x24FFFFFF), shape: StadiumBorder()),
      child: Text(
        label,
        style: MirType.caption.copyWith(color: MirPalette.white, fontWeight: FontWeight.w600),
      ),
    );
  }
}
