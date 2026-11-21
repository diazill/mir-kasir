import 'package:flutter/material.dart';

import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import '../theme/mir_colors.dart';
import 'mir_buttons.dart';
import 'mir_motion_widgets.dart';

/// Dua mode kerja dalam satu aplikasi. Warna sama; yang berbeda label,
/// isi beranda, dan tujuan navigasi.
enum MirAppMode {
  kasir('Kasir', Icons.shopping_cart_outlined, 'Jual, pesanan, riwayat'),
  gudang('Gudang', Icons.inventory_2_outlined, 'Scan, terima barang, opname');

  const MirAppMode(this.label, this.icon, this.description);
  final String label;
  final IconData icon;
  final String description;
}

/// Pil mode. Selalu menampilkan nama mode aktif.
/// `onTap` kosong (izin hanya satu mode) → tampil sebagai label saja.
class MirModeSwitch extends StatelessWidget {
  const MirModeSwitch({super.key, required this.mode, this.onTap, this.compact = false});
  final MirAppMode mode;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: EdgeInsets.fromLTRB(MirSpace.s12, 0, MirSpace.s16, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(onTap == null ? mode.icon : Icons.swap_horiz_rounded, size: 20, color: MirPalette.ink900),
          const SizedBox(width: MirSpace.s8),
          Text(mode.label, style: MirType.bodyStrong.copyWith(color: MirPalette.ink900)),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 38 : 44),
      child: MirPressable(
        onTap: onTap,
        color: MirPalette.card,
        shape: const StadiumBorder(side: BorderSide(color: MirPalette.line)),
        semanticLabel: onTap == null ? 'Mode ${mode.label}' : 'Mode ${mode.label}, ketuk untuk pindah mode',
        child: SizedBox(height: compact ? 38 : 44, child: content),
      ),
    );
  }
}

/// Lembar "Pindah mode". Mengembalikan mode yang dipilih, atau null bila ditutup.
Future<MirAppMode?> showMirModeSheet(BuildContext context, {required MirAppMode current, String? note}) {
  return showModalBottomSheet<MirAppMode>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final mir = ctx.mir;
      return Padding(
        padding: const EdgeInsets.fromLTRB(MirSpace.s16, 0, MirSpace.s16, MirSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MirSpace.s4),
              child: Text('Pindah mode', style: MirType.title.copyWith(color: cs.onSurface)),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(MirSpace.s4, MirSpace.s4, MirSpace.s4, 0),
                child: Text(note, style: MirType.body.copyWith(color: cs.onSurfaceVariant)),
              ),
            const SizedBox(height: 14),
            for (final m in MirAppMode.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  selected: m == current,
                  child: MirPressable(
                    onTap: () => Navigator.pop(ctx, m),
                    color: m == current ? mir.selectedBg : MirPalette.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: MirRadius.cardAll,
                      side: BorderSide(color: m == current ? cs.primary : MirPalette.line, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: m == current ? cs.primary : mir.actionSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(m.icon, color: m == current ? cs.onPrimary : mir.onActionSoft),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.label, style: MirType.section.copyWith(color: cs.onSurface)),
                                Text(m.description, style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          if (m == current) Icon(Icons.check_circle_outline_rounded, color: cs.primary, size: 28),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Kepala hijau beranda: menu, pemilih mode, avatar, judul kecil,
/// angka besar, chip, dan satu tombol utama.
class MirHeroHeader extends StatelessWidget {
  const MirHeroHeader({
    super.key,
    required this.modeSwitch,
    required this.caption,
    required this.headline,
    this.chips = const [],
    this.action,
    this.leading,
    this.trailing,
  });

  final Widget modeSwitch;
  final String caption;
  final String headline;
  final List<Widget> chips;
  final Widget? action;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: cs.primary, borderRadius: MirRadius.headBottom),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(MirSpace.s16, MirSpace.s8, MirSpace.s16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  leading ?? const SizedBox(width: 48),
                  Expanded(child: Center(child: modeSwitch)),
                  trailing ?? const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: MirSpace.s20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: MirSpace.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MirSwap(
                      id: caption,
                      offsetY: 0,
                      child: Text(
                        caption,
                        style: MirType.caption.copyWith(color: const Color(0xFFE3F4E8), fontWeight: FontWeight.w600),
                      ),
                    ),
                    MirSwap(
                      id: headline,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(headline, style: MirType.display.copyWith(color: cs.onPrimary, height: 1.15)),
                      ),
                    ),
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: MirSpace.s12),
                      Wrap(spacing: MirSpace.s8, runSpacing: MirSpace.s8, children: chips),
                    ],
                  ],
                ),
              ),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar inisial untuk kepala hijau.
class MirAvatarButton extends StatelessWidget {
  const MirAvatarButton({super.key, required this.initials, required this.onTap, this.tooltip = 'Akun dan pengaturan'});
  final String initials;
  final VoidCallback? onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MirPressable(
        onTap: onTap,
        shape: const CircleBorder(side: BorderSide(color: Color(0x4DFFFFFF), width: 1.5)),
        semanticLabel: tooltip,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Text(
              initials,
              style: MirType.caption.copyWith(color: MirPalette.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}
