import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/design/widgets/mir_widgets.dart';
import '../../data/auth/session.dart';
import '../../data/auth/session_cubit.dart';
import '../../data/mock/cart_controller.dart';
import '../screens/checkout/receipt_view.dart' show kTrainingColor;

/// Mode latihan hanya untuk owner dan admin (tes dan demo ke owner/pegawai).
bool canUseTraining(StaffUser? u) => u != null && (u.role == 'owner' || u.role == 'admin');

Future<void> _turnOff(BuildContext context) async {
  final ok = await showMirConfirm(
    context,
    icon: Icons.school_outlined,
    title: 'Matikan mode latihan?',
    message: 'Nota latihan dibuang. Nota asli kembali seperti sebelum latihan.',
    confirmLabel: 'Matikan',
  );
  if (ok) {
    CartController.instance.stopTraining();
    HapticFeedback.mediumImpact();
  }
}

/// Bungkus seluruh aplikasi: pita oranye "MODE LATIHAN" di atas setiap layar selama mode latihan menyala,
/// supaya tidak ada yang lupa lalu melayani pembeli sungguhan tanpa tercatat.
class TrainingFrame extends StatelessWidget {
  const TrainingFrame({super.key, required this.child, required this.navigatorKey});
  final Widget child;

  /// Pita ada di atas Navigator: dialog dibuka lewat Navigator milik router.
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    // Keluar akun, sesi habis, atau akun bukan owner/admin → mode latihan mati.
    return BlocListener<SessionCubit, SessionState>(
      listenWhen: (a, b) => b.status == SessionStatus.signedOut || !canUseTraining(b.user),
      listener: (_, _) => cart.stopTraining(),
      child: _frame(cart),
    );
  }

  Widget _frame(CartController cart) {
    return ListenableBuilder(
      listenable: cart,
      child: child,
      builder: (context, child) {
        if (!cart.training) return child!;
        final mq = MediaQuery.of(context);
        return Column(
          children: [
            Material(
              color: kTrainingColor,
              child: InkWell(
                onTap: () {
                  final ctx = navigatorKey.currentContext;
                  if (ctx != null) _turnOff(ctx);
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(MirSpace.s16, mq.padding.top + 6, MirSpace.s8, 6),
                  child: Row(
                    children: [
                      const Icon(Icons.school_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: MirSpace.s8),
                      Expanded(
                        child: Text(
                          'MODE LATIHAN · transaksi tidak disimpan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MirType.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        'Matikan',
                        style: MirType.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: Colors.white,
                        ),
                      ),
                      const SizedBox(width: MirSpace.s8),
                    ],
                  ),
                ),
              ),
            ),
            // Layar di bawah pita tidak perlu jarak status bar lagi.
            Expanded(
              child: MediaQuery(
                data: mq.copyWith(padding: mq.padding.copyWith(top: 0), viewPadding: mq.viewPadding.copyWith(top: 0)),
                child: child!,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Kartu saklar di Pengaturan (hanya tampil untuk owner/admin).
class TrainingSwitchCard extends StatelessWidget {
  const TrainingSwitchCard({super.key});

  Future<void> _turnOn(BuildContext context) async {
    final ok = await showMirConfirm(
      context,
      icon: Icons.school_outlined,
      title: 'Nyalakan mode latihan?',
      message:
          'Untuk tes dan demo. Transaksi tidak dikirim ke server: stok, riwayat, dan laporan tidak berubah. '
          'Struk tetap bisa dicetak dengan tanda LATIHAN.\n\n'
          'Jangan dipakai untuk pembeli sungguhan. Mode ini mati sendiri saat aplikasi ditutup atau keluar akun.',
      confirmLabel: 'Nyalakan',
    );
    if (ok) {
      CartController.instance.startTraining();
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cart = CartController.instance;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) => Card(
        child: SwitchListTile(
          value: cart.training,
          onChanged: (on) => on ? _turnOn(context) : _turnOff(context),
          secondary: Icon(Icons.school_outlined, color: cart.training ? kTrainingColor : cs.onSurfaceVariant),
          title: const Text('Mode latihan'),
          subtitle: Text(
            cart.training
                ? 'Menyala. Transaksi tidak disimpan ke server.'
                : 'Coba jual sampai cetak struk tanpa mengubah stok dan riwayat.',
          ),
        ),
      ),
    );
  }
}
