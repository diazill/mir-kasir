import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Akun staf dari `user` di jawaban login / `GET /me`.
class StaffUser {
  const StaffUser({required this.id, required this.name, required this.role, this.username, this.email});

  final int id;
  final String name;
  final String role; // owner | admin | kasir | gudang
  final String? username;
  final String? email;

  /// "Rina Nur" → "RN".
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  static StaffUser fromJson(Map<String, dynamic> j) => StaffUser(
    id: (j['id'] as num).toInt(),
    name: (j['name'] as String?)?.trim().isNotEmpty == true ? j['name'] as String : 'Staf',
    role: (j['role'] as String?) ?? 'kasir',
    username: j['username'] as String?,
    email: j['email'] as String?,
  );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'role': role, 'username': username, 'email': email};
}

/// Sesi login yang tersimpan di HP.
class Session {
  const Session({required this.token, required this.user, this.deviceCode, this.expiresAt});
  final String token;
  final StaffUser user;
  final String? deviceCode;
  final DateTime? expiresAt;

  bool get expired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  Session copyWith({StaffUser? user}) =>
      Session(token: token, user: user ?? this.user, deviceCode: deviceCode, expiresAt: expiresAt);

  static Session fromJson(Map<String, dynamic> j) => Session(
    token: j['token'] as String,
    user: StaffUser.fromJson(j['user'] as Map<String, dynamic>),
    deviceCode: j['device_code'] as String?,
    expiresAt: j['expires_at'] == null ? null : DateTime.tryParse(j['expires_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'token': token,
    'user': user.toJson(),
    'device_code': deviceCode,
    'expires_at': expiresAt?.toIso8601String(),
  };
}

/// Tempat menyimpan sesi. Token TIDAK disimpan di file biasa (aturan PRD).
abstract interface class SessionStore {
  Future<Session?> read();
  Future<void> write(Session s);
  Future<void> clear();

  /// Diingat walau keluar, supaya staf tidak mengetik ulang.
  Future<String?> lastLogin();
  Future<String?> lastDeviceCode();
  Future<void> remember({String? login, String? deviceCode});
}

/// Keystore Android / Keychain lewat flutter_secure_storage.
class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  static const _kSession = 'mir.session';
  static const _kLogin = 'mir.last_login';
  static const _kDevice = 'mir.device_code';

  @override
  Future<Session?> read() async {
    try {
      final raw = await _s.read(key: _kSession);
      if (raw == null) return null;
      return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Data rusak atau kunci keystore berganti: anggap belum masuk.
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(Session s) => _s.write(key: _kSession, value: jsonEncode(s.toJson()));

  @override
  Future<void> clear() => _s.delete(key: _kSession);

  @override
  Future<String?> lastLogin() => _s.read(key: _kLogin);

  @override
  Future<String?> lastDeviceCode() => _s.read(key: _kDevice);

  @override
  Future<void> remember({String? login, String? deviceCode}) async {
    if (login != null) await _s.write(key: _kLogin, value: login);
    if (deviceCode != null) await _s.write(key: _kDevice, value: deviceCode);
  }
}

/// Di memori saja: tes dan mode demo.
class MemorySessionStore implements SessionStore {
  MemorySessionStore({Session? session}) : _session = session;
  Session? _session;
  String? _login;
  String? _device;

  @override
  Future<Session?> read() async => _session;
  @override
  Future<void> write(Session s) async => _session = s;
  @override
  Future<void> clear() async => _session = null;
  @override
  Future<String?> lastLogin() async => _login;
  @override
  Future<String?> lastDeviceCode() async => _device;
  @override
  Future<void> remember({String? login, String? deviceCode}) async {
    _login = login ?? _login;
    _device = deviceCode ?? _device;
  }
}
