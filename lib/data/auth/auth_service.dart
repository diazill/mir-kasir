import 'package:flutter/foundation.dart';

import '../api/mir_api.dart';
import 'session.dart';

/// Login staf ke Laravel (PRD POS-01). Diganti versi palsu di tes.
abstract interface class AuthService {
  /// [login] = username atau email. [deviceCode] opsional; wajib untuk fitur sinkron.
  Future<Session> login({required String login, required String password, String? deviceCode});
  Future<StaffUser> me();
  Future<void> logout();
}

class ApiAuthService implements AuthService {
  ApiAuthService(this._api);
  final MirApi _api;

  static String get _deviceName {
    final p = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
    return 'MirKasir $p';
  }

  @override
  Future<Session> login({required String login, required String password, String? deviceCode}) async {
    final id = login.trim();
    final code = deviceCode?.trim().toUpperCase();
    final json = await _api.postJson('/auth/login', {
      'login': id,
      // Server lama hanya mengenal `email`; kirim juga bila isinya memang email.
      if (id.contains('@')) 'email': id,
      'password': password,
      'device_name': _deviceName,
      if (code != null && code.isNotEmpty) 'device_code': code,
    });
    final token = json['access_token'];
    final user = json['user'];
    if (token is! String || user is! Map<String, dynamic>) {
      throw const ApiException('RESPON_TIDAK_VALID', 'Jawaban login dari server tidak bisa dibaca.');
    }
    return Session(
      token: token,
      user: StaffUser.fromJson(user),
      deviceCode: json['device_code'] as String?,
      expiresAt: json['expires_at'] is String ? DateTime.tryParse(json['expires_at'] as String) : null,
    );
  }

  @override
  Future<StaffUser> me() async {
    final json = await _api.getJson('/me');
    final user = json['user'];
    if (user is! Map<String, dynamic>) {
      throw const ApiException('RESPON_TIDAK_VALID', 'Data akun dari server tidak bisa dibaca.');
    }
    return StaffUser.fromJson(user);
  }

  @override
  Future<void> logout() async {
    await _api.postJson('/auth/logout', null);
  }
}

/// Mode demo dan tes: semua login diterima, peran dari nama ("gudang" → Gudang).
class DemoAuthService implements AuthService {
  const DemoAuthService();

  @override
  Future<Session> login({required String login, required String password, String? deviceCode}) async {
    final l = login.trim().toLowerCase();
    final role = l.contains('gudang')
        ? 'gudang'
        : l.contains('kasir')
        ? 'kasir'
        : 'owner';
    return Session(
      token: 'demo',
      user: StaffUser(id: 1, name: 'Staf Toko', role: role, username: l),
      deviceCode: deviceCode?.trim().toUpperCase(),
    );
  }

  @override
  Future<StaffUser> me() async => const StaffUser(id: 1, name: 'Staf Toko', role: 'owner');

  @override
  Future<void> logout() async {}
}
