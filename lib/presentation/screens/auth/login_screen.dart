import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/auth/session_cubit.dart';

/// Login akun staf (PRD POS-01), gaya Soft UI. Akun sama dengan panel admin.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _deviceCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // Isi ulang username dan kode perangkat terakhir agar staf tidak mengetik ulang.
    final session = context.read<SessionCubit>();
    session.lastLogin().then((v) {
      if (mounted && v != null && _userCtrl.text.isEmpty) _userCtrl.text = v;
    });
    session.lastDeviceCode().then((v) {
      if (mounted && v != null && _deviceCtrl.text.isEmpty) _deviceCtrl.text = v;
    });
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _deviceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = context.read<SessionCubit>();
    if (session.state.loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    final ok = await session.login(login: _userCtrl.text, password: _passCtrl.text, deviceCode: _deviceCtrl.text);
    if (!mounted) return;
    if (ok) {
      TextInput.finishAutofillContext();
      HapticFeedback.mediumImpact();
      context.go('/home');
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = context.watch<SessionCubit>().state;
    final loading = state.loading;

    return Scaffold(
      body: Stack(
        children: [
          // Latar: semburat hijau lembut di belakang logo.
          const Positioned(
            top: -160,
            left: -80,
            right: -80,
            height: 420,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(colors: [MirPalette.green50, Color(0x00EAF0E8)], stops: [0, 1]),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: MirSpace.screen),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: MirSpace.s24),
                          const MirRiseIn(visible: true, child: Center(child: MirLogoLockup())),
                          const SizedBox(height: MirSpace.s32),
                          MirSoftCard(
                            padding: const EdgeInsets.fromLTRB(MirSpace.s20, MirSpace.s24, MirSpace.s20, MirSpace.s20),
                            child: AutofillGroup(
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text('Masuk', style: MirType.title.copyWith(color: cs.onSurface)),
                                    const SizedBox(height: MirSpace.s4),
                                    Text(
                                      'Pakai akun yang sama dengan panel admin toko.',
                                      style: MirType.body.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: MirSpace.s20),
                                    TextFormField(
                                      controller: _userCtrl,
                                      enabled: !loading,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autocorrect: false,
                                      style: MirType.body.copyWith(color: cs.onSurface),
                                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                                      decoration: const InputDecoration(
                                        labelText: 'Username atau email',
                                        prefixIcon: Icon(Icons.person_outline_rounded),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty) ? 'Isi username atau email.' : null,
                                    ),
                                    const SizedBox(height: MirSpace.s12),
                                    TextFormField(
                                      controller: _passCtrl,
                                      enabled: !loading,
                                      obscureText: _obscure,
                                      textInputAction: TextInputAction.done,
                                      style: MirType.body.copyWith(color: cs.onSurface),
                                      autofillHints: const [AutofillHints.password],
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: InputDecoration(
                                        labelText: 'Kata sandi',
                                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                                        suffixIcon: IconButton(
                                          tooltip: _obscure ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                                          icon: Icon(
                                            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                          ),
                                          onPressed: () => setState(() => _obscure = !_obscure),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.isEmpty) ? 'Isi kata sandi.' : null,
                                    ),
                                    const SizedBox(height: MirSpace.s12),
                                    // Kode perangkat dari admin → Perangkat. Diperlukan untuk sinkron
                                    // dan Kelola barang; diingat setelah masuk.
                                    TextFormField(
                                      controller: _deviceCtrl,
                                      enabled: !loading,
                                      textCapitalization: TextCapitalization.characters,
                                      textInputAction: TextInputAction.done,
                                      autocorrect: false,
                                      maxLength: 10,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                                        TextInputFormatter.withFunction(
                                          (_, v) => v.copyWith(text: v.text.toUpperCase()),
                                        ),
                                      ],
                                      onFieldSubmitted: (_) => _submit(),
                                      style: MirType.body.copyWith(color: cs.onSurface),
                                      decoration: const InputDecoration(
                                        labelText: 'Kode perangkat',
                                        hintText: 'mis. K01',
                                        helperText: 'Dari admin → Perangkat. Wajib untuk sinkron dan Kelola barang.',
                                        helperMaxLines: 2,
                                        counterText: '',
                                        prefixIcon: Icon(Icons.phone_android_rounded),
                                      ),
                                    ),
                                    if (state.error != null || state.notice != null) ...[
                                      const SizedBox(height: MirSpace.s16),
                                      _LoginMessage(
                                        text: state.error?.message ?? state.notice!,
                                        danger: state.error != null,
                                      ),
                                    ],
                                    const SizedBox(height: MirSpace.s20),
                                    MirPrimaryButton(label: 'Masuk', loading: loading, onPressed: _submit),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: MirSpace.s16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.help_outline_rounded, size: 20, color: cs.onSurfaceVariant),
                              const SizedBox(width: MirSpace.s8),
                              Flexible(
                                child: Text(
                                  'Lupa kata sandi? Minta admin mengatur ulang dari panel admin.',
                                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
                          // Hanya di build debug: pintu ke galeri design system.
                          if (kDebugMode)
                            Padding(
                              padding: const EdgeInsets.only(top: MirSpace.s8),
                              child: TextButton(
                                onPressed: () => context.push('/design'),
                                child: const Text('Lihat komponen (dev)'),
                              ),
                            ),
                          const SizedBox(height: MirSpace.s24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pesan di atas tombol Masuk: kesalahan login (merah) atau info sesi berakhir.
class _LoginMessage extends StatelessWidget {
  const _LoginMessage({required this.text, required this.danger});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? MirPalette.dangerText : MirPalette.infoText;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(MirSpace.s12),
        decoration: BoxDecoration(
          color: danger ? MirPalette.dangerBg : MirPalette.infoBg,
          borderRadius: MirRadius.mediaAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(danger ? Icons.error_outline_rounded : Icons.info_outline_rounded, color: fg, size: 22),
            const SizedBox(width: MirSpace.s8),
            Expanded(
              child: Text(
                text,
                style: MirType.caption.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
