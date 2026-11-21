import 'package:flutter/widgets.dart';

/// Gerak. Sumber: docs/design/design-system.md §5
abstract final class MirMotion {
  /// Umpan balik tekan.
  static const fast = Duration(milliseconds: 120);

  /// Pergantian status, pudar-silang angka.
  static const base = Duration(milliseconds: 200);

  /// Lembar naik, pindah mode.
  static const sheet = Duration(milliseconds: 250);

  /// Kurva "emphasized" Material 3.
  static const Curve curve = Cubic(0.2, 0, 0, 1);

  static const double pressedScale = 0.97;

  /// Durasi yang menghormati pengaturan "kurangi animasi".
  static Duration of(BuildContext context, Duration d) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}
