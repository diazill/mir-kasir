import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/mir_colors.dart';
import '../tokens/mir_motion.dart';
import '../tokens/mir_palette.dart';
import '../tokens/mir_radius.dart';
import '../tokens/mir_space.dart';
import '../tokens/mir_type.dart';
import 'mir_motion_widgets.dart';

/// Permukaan yang bisa ditekan: riak Material, fokus keyboard, dan
/// mengecil 3% saat ditekan (dimatikan bila "kurangi animasi" aktif).
class MirPressable extends StatefulWidget {
  const MirPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.color = Colors.transparent,
    this.shape = const StadiumBorder(),
    this.semanticLabel,
    this.shadows,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final ShapeBorder shape;
  final String? semanticLabel;
  final List<BoxShadow>? shadows;

  @override
  State<MirPressable> createState() => _MirPressableState();
}

class _MirPressableState extends State<MirPressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    Widget surface = Material(
      color: widget.color,
      shape: widget.shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onHighlightChanged: (v) => setState(() => _down = v),
        child: widget.child,
      ),
    );
    if (widget.shadows != null) {
      surface = DecoratedBox(
        decoration: ShapeDecoration(shape: widget.shape, shadows: widget.shadows),
        child: surface,
      );
    }
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _down && !reduce ? MirMotion.pressedScale : 1,
        duration: MirMotion.fast,
        curve: MirMotion.curve,
        child: surface,
      ),
    );
  }
}

/// Tombol utama (emas). Satu per layar.
/// `xl`: tinggi 64 dengan lingkaran panah, untuk "Mulai jual" / "Scan barang".
class MirPrimaryButton extends StatelessWidget {
  const MirPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.xl = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool xl;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final mir = context.mir;
    final enabled = onPressed != null && !loading;

    if (xl) {
      final fg = enabled ? mir.onAction : MirPalette.ink600;
      return MirPressable(
        onTap: enabled ? onPressed : null,
        color: enabled ? mir.action : MirPalette.line,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MirSize.buttonXLH),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(MirSpace.s20, MirSpace.s8, MirSpace.s8, MirSpace.s8),
            child: Row(
              children: [
                if (icon != null) ...[Icon(icon, color: fg, size: MirSize.iconL), const SizedBox(width: MirSpace.s12)],
                Expanded(
                  child: MirSwap(
                    id: label,
                    child: Text(label, style: MirType.buttonXL.copyWith(color: fg)),
                  ),
                ),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: enabled ? Theme.of(context).colorScheme.primary : MirPalette.ink300,
                    shape: BoxShape.circle,
                  ),
                  child: loading
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: MirPalette.white),
                        )
                      : const Icon(Icons.arrow_forward_rounded, color: MirPalette.white),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final child = loading
        ? SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 3, color: mir.onAction, semanticsLabel: label),
          )
        : Text(label, textAlign: TextAlign.center);
    return SizedBox(
      width: double.infinity,
      child: icon == null || loading
          ? FilledButton(onPressed: enabled ? onPressed : null, child: child)
          : FilledButton.icon(onPressed: enabled ? onPressed : null, icon: Icon(icon), label: child),
    );
  }
}

/// Tombol sekunder (hijau, teks putih).
class MirSecondaryButton extends StatelessWidget {
  const MirSecondaryButton({super.key, required this.label, required this.onPressed, this.icon, this.expand = true});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final b = icon == null
        ? ElevatedButton(onPressed: onPressed, child: Text(label))
        : ElevatedButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label));
    return expand ? SizedBox(width: double.infinity, child: b) : b;
  }
}

enum MirCircleStyle { white, primary, onDark }

/// Tombol ikon lingkaran 48.
class MirCircleButton extends StatelessWidget {
  const MirCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.style = MirCircleStyle.white,
    this.size = MirSize.iconBtn,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final MirCircleStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg, side) = switch (style) {
      MirCircleStyle.white => (MirPalette.white, cs.onSurface, BorderSide.none),
      MirCircleStyle.primary => (cs.primary, cs.onPrimary, BorderSide.none),
      MirCircleStyle.onDark => (
        Colors.transparent,
        cs.onPrimary,
        const BorderSide(color: Color(0x4DFFFFFF), width: 1.5),
      ),
    };
    return Tooltip(
      message: tooltip,
      child: MirPressable(
        onTap: onPressed,
        color: bg,
        shape: CircleBorder(side: side),
        semanticLabel: tooltip,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: fg, size: MirSize.iconM),
        ),
      ),
    );
  }
}

/// Bilah ganda mengambang: aksi sekunder putih + aksi utama emas.
class MirDualBar extends StatelessWidget {
  const MirDualBar({
    super.key,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final String primaryLabel;
  final VoidCallback? onPrimary;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mir = context.mir;

    Widget seg(String label, VoidCallback? onTap, Color bg, Color fg, int flex) => Expanded(
      flex: flex,
      child: MirPressable(
        onTap: onTap,
        color: onTap == null ? MirPalette.line : bg,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MirSpace.s12, vertical: MirSpace.s12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: MirSwap(
                id: label,
                alignment: Alignment.center,
                child: Text(label, style: MirType.button.copyWith(color: onTap == null ? MirPalette.ink600 : fg)),
              ),
            ),
          ),
        ),
      ),
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.all(7),
      decoration: ShapeDecoration(color: cs.primary, shape: const StadiumBorder(), shadows: MirElevation.floatingBar),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            seg(secondaryLabel, onSecondary, MirPalette.white, cs.onSurface, 10),
            const SizedBox(width: 7),
            seg(primaryLabel, onPrimary, mir.action, mir.onAction, 17),
          ],
        ),
      ),
    );
  }
}
