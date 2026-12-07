import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';

/// Versi aplikasi terpasang dan pembuka link, lewat saluran Android "mir/app" (MainActivity.kt).
abstract interface class AppPlatform {
  /// Null bila tidak diketahui (mis. bukan Android).
  Future<String?> version();
  Future<bool> openUrl(String url);
}

class ChannelAppPlatform implements AppPlatform {
  const ChannelAppPlatform();
  static const _ch = MethodChannel('mir/app');

  @override
  Future<String?> version() async {
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('info');
      final v = m?['version'];
      return v is String && v.isNotEmpty ? v : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> openUrl(String url) async {
    try {
      return await _ch.invokeMethod<bool>('openUrl', {'url': url}) ?? false;
    } on Object {
      return false;
    }
  }
}

/// Satu file APK di rilis.
class ReleaseFile {
  const ReleaseFile(this.url, this.sizeBytes);
  final String url;
  final int sizeBytes;

  String get sizeLabel => '${(sizeBytes / 1000000).toStringAsFixed(1).replaceAll('.', ',')} MB';

  static ReleaseFile? fromJson(Object? j) {
    if (j is! Map || j['url'] is! String) return null;
    return ReleaseFile(j['url'] as String, (j['size'] as num?)?.toInt() ?? 0);
  }
}

/// Rilis terbaru dari `GET /app/kasir/latest` (dashboard, sumbernya GitHub Release).
class AppRelease {
  const AppRelease({required this.version, required this.notes, this.publishedAt, this.arm64, this.legacy});
  final String version;

  /// Catatan perubahan untuk staf (dari CHANGELOG.md, format Markdown sederhana).
  final String notes;
  final DateTime? publishedAt;
  final ReleaseFile? arm64;
  final ReleaseFile? legacy;

  static AppRelease? fromJson(Map<String, dynamic> j) {
    final v = j['version'];
    if (v is! String || parseVersion(v) == null) return null;
    final d = j['downloads'];
    return AppRelease(
      version: v,
      notes: (j['notes'] as String?)?.trim() ?? '',
      publishedAt: DateTime.tryParse((j['published_at'] as String?) ?? '')?.toLocal(),
      arm64: d is Map ? ReleaseFile.fromJson(d['arm64']) : null,
      legacy: d is Map ? ReleaseFile.fromJson(d['legacy']) : null,
    );
  }
}

/// "1.10.2" → [1, 10, 2]. Null bila bukan angka-titik-angka.
List<int>? parseVersion(String v) {
  final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(v.trim());
  if (m == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
}

/// Benar bila [candidate] lebih baru dari [current] (bandingkan per angka, bukan per huruf).
bool isNewerVersion(String candidate, String current) {
  final a = parseVersion(candidate), b = parseVersion(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// Teks catatan tanpa tanda Markdown (`**tebal**`, `- `, `` `kode` ``) untuk ditampilkan apa adanya.
String plainNotes(String md) => md
    .split('\n')
    .map(
      (l) => l
          .replaceAll('**', '')
          .replaceAll('`', '')
          .replaceFirst(RegExp(r'^\s*[-*]\s+'), '• ')
          .replaceFirst(RegExp(r'^#+\s*'), ''),
    )
    .join('\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

abstract interface class UpdateService {
  /// Null bila server belum punya data rilis (atau endpoint belum ada).
  Future<AppRelease?> latest();
}

class ApiUpdateService implements UpdateService {
  ApiUpdateService(this._api);
  final MirApi _api;

  @override
  Future<AppRelease?> latest() async {
    try {
      final json = await _api.getJson('/app/kasir/latest');
      final data = json['data'];
      return data is Map<String, dynamic> ? AppRelease.fromJson(data) : null;
    } on ApiException catch (e) {
      // 404: dashboard belum dipasang fitur ini / belum ada rilis. Diam saja.
      if (e.status == 404) return null;
      rethrow;
    }
  }
}

class NoUpdateService implements UpdateService {
  const NoUpdateService();
  @override
  Future<AppRelease?> latest() async => null;
}

class UpdateState extends Equatable {
  const UpdateState({this.current, this.available, this.checked = false});

  /// Versi terpasang (null = tidak diketahui).
  final String? current;

  /// Rilis lebih baru dari yang terpasang; null = sudah terbaru / belum dicek.
  final AppRelease? available;
  final bool checked;

  @override
  List<Object?> get props => [current, available?.version, checked];
}

/// Cek versi baru sekali per aplikasi dibuka (setelah login). Gagal = diam, tidak mengganggu kerja.
class UpdateCubit extends Cubit<UpdateState> {
  UpdateCubit(this._service, this.platform) : super(const UpdateState());
  final UpdateService _service;
  final AppPlatform platform;
  bool _running = false;

  Future<void> check() async {
    if (_running || state.checked) return;
    _running = true;
    try {
      final current = await platform.version();
      final AppRelease? latest;
      try {
        latest = await _service.latest();
      } on Object {
        // Tanpa sinyal / server gagal: belum dianggap dicek, dicoba lagi saat Beranda dibuka lagi.
        emit(UpdateState(current: current));
        return;
      }
      final newer = latest != null && current != null && isNewerVersion(latest.version, current);
      emit(UpdateState(current: current, available: newer ? latest : null, checked: true));
    } finally {
      _running = false;
    }
  }
}
