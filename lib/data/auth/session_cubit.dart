import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_mode.dart';
import '../../core/design/widgets/mir_shell.dart';
import '../api/mir_api.dart';
import 'auth_service.dart';
import 'session.dart';

enum SessionStatus { unknown, signedOut, signedIn }

class SessionState extends Equatable {
  const SessionState({
    this.status = SessionStatus.unknown,
    this.session,
    this.loading = false,
    this.error,
    this.notice,
  });

  final SessionStatus status;
  final Session? session;

  /// Sedang mengirim login.
  final bool loading;
  final ApiException? error;

  /// Pesan sekali tampil di layar masuk, mis. "Sesi berakhir, silakan masuk lagi."
  final String? notice;

  StaffUser? get user => session?.user;

  @override
  List<Object?> get props => [
    status,
    session?.token,
    session?.user.role,
    session?.user.name,
    loading,
    error?.code,
    notice,
  ];
}

/// Status masuk/keluar. Satu-satunya yang mengisi token ke [MirApi].
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({required AuthService auth, required SessionStore store, required MirApi api})
    : _auth = auth,
      _store = store,
      _api = api,
      super(const SessionState()) {
    _api.onUnauthorized = () {
      if (state.status == SessionStatus.signedIn) {
        unawaited(_signOutLocally(notice: 'Sesi berakhir. Silakan masuk lagi.'));
      }
    };
  }

  final AuthService _auth;
  final SessionStore _store;
  final MirApi _api;

  /// Dipanggil sekali saat aplikasi dibuka (splash).
  Future<void> restore() async {
    final s = await _store.read();
    if (s == null || s.expired) {
      if (s != null) await _store.clear();
      emit(const SessionState(status: SessionStatus.signedOut));
      return;
    }
    _apply(s);
    emit(SessionState(status: SessionStatus.signedIn, session: s));

    // Perbarui nama/peran di latar. Tanpa sinyal: tetap masuk dengan data tersimpan (offline-first).
    try {
      final user = await _auth.me().timeout(const Duration(seconds: 8));
      final updated = s.copyWith(user: user);
      await _store.write(updated);
      _apply(updated);
      if (!isClosed && state.status == SessionStatus.signedIn) {
        emit(SessionState(status: SessionStatus.signedIn, session: updated));
      }
    } catch (_) {
      // 401 sudah ditangani onUnauthorized; selain itu abaikan.
    }
  }

  Future<bool> login({required String login, required String password, String? deviceCode}) async {
    if (state.loading) return false;
    emit(SessionState(status: SessionStatus.signedOut, loading: true));
    try {
      final s = await _auth.login(login: login, password: password, deviceCode: deviceCode);
      await _store.write(s);
      await _store.remember(login: login.trim(), deviceCode: deviceCode?.trim().toUpperCase() ?? '');
      _apply(s);
      emit(SessionState(status: SessionStatus.signedIn, session: s));
      return true;
    } on ApiException catch (e) {
      emit(SessionState(status: SessionStatus.signedOut, error: e));
      return false;
    } catch (_) {
      emit(
        const SessionState(
          status: SessionStatus.signedOut,
          error: ApiException('GAGAL_MASUK', 'Gagal masuk. Coba lagi.'),
        ),
      );
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _auth.logout().timeout(const Duration(seconds: 6));
    } catch (_) {
      // Tetap keluar di HP walau server tidak terjangkau.
    }
    await _signOutLocally();
  }

  Future<String?> lastLogin() => _store.lastLogin();
  Future<String?> lastDeviceCode() => _store.lastDeviceCode();

  Future<void> _signOutLocally({String? notice}) async {
    await _store.clear();
    _api.token = null;
    if (!isClosed) emit(SessionState(status: SessionStatus.signedOut, notice: notice));
  }

  void _apply(Session s) {
    _api.token = s.token;
    _api.deviceCode = s.deviceCode;
    applyRoleModes(s.user.role);
  }
}

/// Peran → mode yang boleh dipakai (PRD: Kasir dan Gudang dalam satu aplikasi).
void applyRoleModes(String role) {
  final modes = switch (role) {
    'kasir' => {MirAppMode.kasir},
    'gudang' => {MirAppMode.gudang},
    _ => {MirAppMode.kasir, MirAppMode.gudang}, // owner, admin
  };
  allowedModes.value = modes;
  if (!modes.contains(appMode.value)) appMode.value = modes.first;
}
