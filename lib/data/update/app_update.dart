import 'dart:io';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';

/// Versi aplikasi terpasang dan pembuka link, lewat saluran Android "mir/app" (MainActivity.kt).
abstract interface class AppPlatform {
  /// Null bila tidak diketahui (mis. bukan Android).
  Future<String?> version();
  Future<bool> openUrl(String url);

  /// Folder unduhan pembaruan (null = tidak bisa memasang dari aplikasi, mis. bukan Android).
  Future<String?> updateDir();

  /// HP 64-bit (arm64): pakai APK arm64; selain itu APK "HP lama".
  Future<bool> isArm64();

  /// Android 8+: aplikasi ini sudah diizinkan memasang aplikasi.
  Future<bool> canInstall();

  /// Buka Pengaturan "Pasang aplikasi tidak dikenal" untuk aplikasi ini.
  Future<void> openInstallSettings();

  /// Buka layar pasang Android untuk APK di [path].
  Future<bool> installApk(String path);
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

  Future<T?> _call<T>(String m, [Map<String, Object?>? args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } on Object {
      return null;
    }
  }

  @override
  Future<String?> updateDir() => _call<String>('updateDir');
  @override
  Future<bool> isArm64() async => await _call<bool>('isArm64') ?? true;
  @override
  Future<bool> canInstall() async => await _call<bool>('canInstall') ?? false;
  @override
  Future<void> openInstallSettings() => _call<bool>('openInstallSettings');
  @override
  Future<bool> installApk(String path) async => await _call<bool>('installApk', {'path': path}) ?? false;
}

/// Mengunduh APK ke [path]. [onProgress] 0..1.
abstract interface class ApkDownloader {
  Future<void> download(String url, String path, {void Function(double)? onProgress, CancelToken? cancel});
}

class DioApkDownloader implements ApkDownloader {
  DioApkDownloader([Dio? dio])
    : _dio =
          dio ??
          Dio(BaseOptions(connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 60)));
  final Dio _dio;

  @override
  Future<void> download(String url, String path, {void Function(double)? onProgress, CancelToken? cancel}) =>
      _dio.download(
        url,
        path,
        cancelToken: cancel,
        onReceiveProgress: (got, total) {
          if (total > 0) onProgress?.call(got / total);
        },
      );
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

/// Tahap pembaruan di dalam aplikasi.
enum InstallStep { idle, downloading, needsPermission, ready, failed }

class UpdateState extends Equatable {
  const UpdateState({
    this.current,
    this.available,
    this.checked = false,
    this.step = InstallStep.idle,
    this.progress = 0,
    this.error,
  });

  /// Versi terpasang (null = tidak diketahui).
  final String? current;

  /// Rilis lebih baru dari yang terpasang; null = sudah terbaru / belum dicek.
  final AppRelease? available;
  final bool checked;

  final InstallStep step;

  /// Unduhan 0..1.
  final double progress;

  /// Pesan untuk staf bila [step] = failed.
  final String? error;

  UpdateState copyWith({InstallStep? step, double? progress, String? error}) => UpdateState(
    current: current,
    available: available,
    checked: checked,
    step: step ?? this.step,
    progress: progress ?? this.progress,
    error: error,
  );

  @override
  List<Object?> get props => [current, available?.version, checked, step, progress, error];
}

/// Cek versi baru sekali per aplikasi dibuka (setelah login). Gagal = diam, tidak mengganggu kerja.
class UpdateCubit extends Cubit<UpdateState> {
  UpdateCubit(this._service, this.platform, {ApkDownloader? downloader})
    : _downloader = downloader ?? DioApkDownloader(),
      super(const UpdateState());
  final UpdateService _service;
  final AppPlatform platform;
  final ApkDownloader _downloader;
  bool _running = false;
  CancelToken? _cancel;
  String? _apkPath;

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

  /// APK yang cocok dengan HP ini: arm64 untuk HP 64-bit, selain itu versi HP lama.
  Future<ReleaseFile?> _pick(AppRelease r) async {
    final arm = await platform.isArm64();
    return arm ? (r.arm64 ?? r.legacy) : (r.legacy ?? r.arm64);
  }

  /// Perbarui dari dalam aplikasi: unduh APK (dengan progres) → izin pasang bila perlu → layar pasang Android.
  /// Dipanggil lagi setelah izin diberikan: unduhan yang sudah selesai tidak diulang.
  Future<void> install() async {
    final r = state.available;
    if (r == null || state.step == InstallStep.downloading) return;
    final file = await _pick(r);
    final dir = await platform.updateDir();
    if (file == null || dir == null || !file.url.startsWith('https://')) {
      emit(
        state.copyWith(
          step: InstallStep.failed,
          error: 'Pembaruan tidak bisa dipasang dari aplikasi di perangkat ini.',
        ),
      );
      return;
    }
    final path = '$dir/mir-kasir-${r.version}.apk';
    var have = _apkPath == path && await _complete(path, file.sizeBytes);
    if (!have) {
      emit(state.copyWith(step: InstallStep.downloading, progress: 0));
      final part = '$path.part';
      _cancel = CancelToken();
      try {
        await _downloader.download(
          file.url,
          part,
          cancel: _cancel,
          onProgress: (p) {
            if (!isClosed) emit(state.copyWith(step: InstallStep.downloading, progress: p));
          },
        );
        if (!await _complete(part, file.sizeBytes)) {
          throw const FileSystemException('ukuran tidak cocok');
        }
        await File(part).rename(path);
        _apkPath = path;
        have = true;
      } on DioException catch (e) {
        if (isClosed) return;
        emit(
          state.copyWith(
            step: e.type == DioExceptionType.cancel ? InstallStep.idle : InstallStep.failed,
            error: e.type == DioExceptionType.cancel ? null : 'Unduhan terputus. Periksa internet lalu coba lagi.',
          ),
        );
        return;
      } on Object {
        if (isClosed) return;
        emit(state.copyWith(step: InstallStep.failed, error: 'File pembaruan rusak atau tidak lengkap. Coba lagi.'));
        return;
      } finally {
        _cancel = null;
      }
    }
    await _openInstaller(path);
  }

  Future<void> _openInstaller(String path) async {
    if (!await platform.canInstall()) {
      emit(state.copyWith(step: InstallStep.needsPermission));
      return;
    }
    final ok = await platform.installApk(path);
    emit(
      ok
          ? state.copyWith(step: InstallStep.ready)
          : state.copyWith(step: InstallStep.failed, error: 'Layar pasang tidak bisa dibuka. Coba lagi.'),
    );
  }

  Future<bool> _complete(String path, int size) async {
    final f = File(path);
    if (!await f.exists()) return false;
    return size <= 0 || await f.length() == size;
  }

  void cancelDownload() => _cancel?.cancel();

  @override
  Future<void> close() {
    _cancel?.cancel();
    return super.close();
  }
}
