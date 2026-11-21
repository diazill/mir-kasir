import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/auth/session_cubit.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Sesi tersimpan → Beranda; belum masuk → layar masuk.
  /// Logo tampil minimal sebentar agar tidak berkedip.
  Future<void> _start() async {
    final session = context.read<SessionCubit>();
    await Future.wait([session.restore(), Future<void>.delayed(const Duration(milliseconds: 700))]);
    if (!mounted) return;
    context.go(session.state.status == SessionStatus.signedIn ? '/home' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              const Spacer(),
              const MirLogoMark(size: 112),
              const SizedBox(height: MirSpace.s20),
              Text('MirKasir', style: MirType.screenTitle.copyWith(color: MirPalette.ink900)),
              const SizedBox(height: MirSpace.s4),
              Text('MIR Pakan Ternak & Petshop', style: MirType.body.copyWith(color: MirPalette.ink600)),
              const Spacer(),
              SizedBox(
                width: 160,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: const LinearProgressIndicator(
                    minHeight: 6,
                    color: MirPalette.green600,
                    backgroundColor: MirPalette.green100,
                    semanticsLabel: 'Memuat',
                  ),
                ),
              ),
              const SizedBox(height: MirSpace.s32 + 16),
            ],
          ),
        ),
      ),
    );
  }
}
