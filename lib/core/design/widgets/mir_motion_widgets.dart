import 'package:flutter/material.dart';

import '../tokens/mir_motion.dart';

/// Ganti isi dengan pudar-silang dan geser kecil ke atas.
/// Dipakai untuk angka (total, jumlah) dan isi yang berganti karena mode.
/// `id` menentukan kapan dianggap "berganti"; biasanya teks yang ditampilkan.
/// "Kurangi animasi" → hanya pudar singkat, tanpa geser.
class MirSwap extends StatelessWidget {
  const MirSwap({
    super.key,
    required this.id,
    required this.child,
    this.alignment = Alignment.centerLeft,
    this.offsetY = 0.35,
    this.duration = MirMotion.base,
  });

  final Object id;
  final Widget child;
  final AlignmentGeometry alignment;

  /// Jarak geser sebagai pecahan tinggi anak. 0 = hanya pudar.
  final double offsetY;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduce ? MirMotion.fast : duration,
      // Keluar lebih cepat dari masuk.
      reverseDuration: reduce ? MirMotion.fast : duration * 0.6,
      switchInCurve: MirMotion.curve,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, anim) {
        final fade = FadeTransition(opacity: anim, child: child);
        if (reduce || offsetY == 0) return fade;
        // Yang masuk naik dari bawah; yang keluar ikut naik (anim berjalan mundur).
        final incoming = child.key == ValueKey(id);
        final slide = Tween<Offset>(begin: Offset(0, incoming ? offsetY : -offsetY), end: Offset.zero).animate(anim);
        return SlideTransition(position: slide, child: fade);
      },
      child: KeyedSubtree(key: ValueKey(id), child: child),
    );
  }
}

/// Muncul dan hilang dengan skala + pudar, mis. lencana jumlah di kartu produk.
/// `child` null → hilang.
class MirPop extends StatelessWidget {
  const MirPop({super.key, required this.child, this.id, this.alignment = Alignment.center});
  final Widget? child;

  /// Ganti `id` untuk memicu "pop" ulang saat isinya berubah (mis. 2 kg → 3 kg).
  final Object? id;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduce ? MirMotion.fast : MirMotion.sheet,
      reverseDuration: MirMotion.fast,
      switchInCurve: MirMotion.curve,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (c, anim) => FadeTransition(
        opacity: anim,
        child: reduce ? c : ScaleTransition(scale: Tween<double>(begin: 0.6, end: 1).animate(anim), child: c),
      ),
      child: child == null ? const SizedBox.shrink() : KeyedSubtree(key: ValueKey(id ?? 'on'), child: child!),
    );
  }
}

/// Muncul dari bawah (bilah mengambang). `visible` false → turun dan hilang.
class MirRiseIn extends StatelessWidget {
  const MirRiseIn({super.key, required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final d = reduce ? MirMotion.fast : MirMotion.sheet;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible || reduce ? Offset.zero : const Offset(0, 1.4),
        duration: d,
        curve: visible ? MirMotion.curve : Curves.easeIn,
        child: AnimatedOpacity(opacity: visible ? 1 : 0, duration: visible ? d : MirMotion.fast, child: child),
      ),
    );
  }
}
