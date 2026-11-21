import 'package:flutter/widgets.dart';

import '../tokens/mir_space.dart';

/// Tata letak adaptif (HP → tablet → jendela Windows).
///
/// - Isi layar dipusatkan dengan lebar maksimum [MirLayout.maxContent] agar baris
///   tidak memanjang di layar lebar.
/// - Daftar berpindah ke 2–3 kolom bila lebar cukup ([MirLayout.columns]).
/// - Kartu beranda/detail berpindah ke dua kolom mulai [MirLayout.twoPane].
abstract final class MirLayout {
  /// Lebar maksimum isi layar.
  static const double maxContent = 1080;

  /// Mulai lebar ini isi dibagi dua kolom (kartu kiri-kanan).
  static const double twoPane = 760;

  /// Lebar minimum satu kartu di daftar berkolom.
  static const double minTile = 360;

  /// Jumlah kolom daftar untuk lebar isi [width].
  static int columns(double width, {double minTileWidth = minTile, int max = 3}) =>
      (width / minTileWidth).floor().clamp(1, max);

  /// Tepi kiri-kanan: 16 di HP, 24 di tablet.
  static double gutter(double screenWidth) => screenWidth >= 600 ? MirSpace.s24 : MirSpace.screen;

  /// Padding kiri-kanan agar isi selebar [maxContent] berada di tengah layar.
  static EdgeInsets hPadding(double screenWidth, {double max = maxContent}) {
    final g = gutter(screenWidth);
    final side = ((screenWidth - max) / 2).clamp(g, double.infinity);
    return EdgeInsets.symmetric(horizontal: side.toDouble());
  }

  /// Membagi daftar menjadi baris berisi [n] item.
  static List<List<T>> chunk<T>(List<T> items, int n) => [
    for (var i = 0; i < items.length; i += n) items.sublist(i, (i + n).clamp(0, items.length)),
  ];
}

/// Membatasi lebar isi dan memusatkannya.
class MirCentered extends StatelessWidget {
  const MirCentered({super.key, required this.child, this.maxWidth = MirLayout.maxContent});
  final Widget child;
  final double maxWidth;

  @override
  // heightFactor 1: hanya memusatkan mendatar, tidak mengambil seluruh tinggi.
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Satu baris daftar berkolom: item sama tinggi, sisa kolom dibiarkan kosong.
class MirTileRow extends StatelessWidget {
  const MirTileRow({super.key, required this.children, required this.columns, this.gap = MirSpace.s12});
  final List<Widget> children;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (columns == 1) return children.first;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < columns; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
          ],
        ],
      ),
    );
  }
}

/// Dua panel kiri-kanan di layar lebar, bertumpuk di HP.
class MirTwoPane extends StatelessWidget {
  const MirTwoPane({
    super.key,
    required this.start,
    required this.end,
    this.gap = MirSpace.gap,
    this.startFlex = 1,
    this.endFlex = 1,
  });
  final List<Widget> start;
  final List<Widget> end;
  final double gap;
  final int startFlex;
  final int endFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        Widget col(List<Widget> w) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, x) in w.indexed) ...[if (i > 0) SizedBox(height: gap), x],
          ],
        );
        if (c.maxWidth < MirLayout.twoPane) return col([...start, ...end]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: startFlex, child: col(start)),
            SizedBox(width: gap),
            Expanded(flex: endFlex, child: col(end)),
          ],
        );
      },
    );
  }
}
