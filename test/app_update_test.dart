import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/presentation/widgets/app_update_card.dart';

class _Platform implements AppPlatform {
  _Platform(this.v, {this.dir, this.arm64 = true, this.allowed = true});
  final String? v;
  final String? dir;
  final bool arm64;
  bool allowed;
  final opened = <String>[];
  final installed = <String>[];
  int settingsOpened = 0;

  @override
  Future<String?> updateDir() async => dir;
  @override
  Future<bool> isArm64() async => arm64;
  @override
  Future<bool> canInstall() async => allowed;
  @override
  Future<void> openInstallSettings() async => settingsOpened++;
  @override
  Future<bool> installApk(String path) async {
    installed.add(path);
    return true;
  }

  @override
  Future<String?> version() async => v;

  @override
  Future<bool> openUrl(String url) async {
    opened.add(url);
    return true;
  }
}

/// Unduhan palsu: menulis [bytes] byte ke file dan melaporkan progres.
class _Downloader implements ApkDownloader {
  _Downloader(this.bytes);
  int bytes;
  final urls = <String>[];
  final progress = <double>[];

  @override
  Future<void> download(String url, String path, {void Function(double)? onProgress, CancelToken? cancel}) async {
    urls.add(url);
    onProgress?.call(0.5);
    progress.add(0.5);
    await File(path).writeAsBytes(List.filled(bytes, 7));
    onProgress?.call(1);
  }
}

class _Service implements UpdateService {
  _Service(this.release, {this.fail = false});
  final AppRelease? release;
  final bool fail;
  int calls = 0;

  @override
  Future<AppRelease?> latest() async {
    calls++;
    if (fail) throw Exception('offline');
    return release;
  }
}

final _json = {
  'version': '1.2.0',
  'notes': '**Mode Kasir**\n- Bayar tunai lebih cepat\n- Struk bisa dicetak',
  'published_at': '2026-12-20T03:00:00Z',
  'downloads': {
    'arm64': {'url': 'https://github.com/x/releases/download/v1.2.0/mir-kasir-1.2.0-arm64.apk', 'size': 29200000},
    'legacy': {'url': 'https://github.com/x/releases/download/v1.2.0/mir-kasir-1.2.0-hp-lama.apk', 'size': 24600000},
  },
};

void main() {
  test('bandingkan versi per angka (1.10.0 lebih baru dari 1.9.0)', () {
    expect(isNewerVersion('1.10.0', '1.9.0'), isTrue);
    expect(isNewerVersion('v1.2.0', '1.1.0'), isTrue);
    expect(isNewerVersion('1.1.0', '1.1.0'), isFalse);
    expect(isNewerVersion('1.0.9', '1.1.0'), isFalse);
    expect(isNewerVersion('rusak', '1.1.0'), isFalse);
  });

  test('catatan tampil tanpa tanda Markdown', () {
    expect(plainNotes(_json['notes']! as String), 'Mode Kasir\n• Bayar tunai lebih cepat\n• Struk bisa dicetak');
  });

  test('versi baru hanya ditawarkan bila lebih baru; gagal jaringan dicoba lagi nanti', () async {
    final r = AppRelease.fromJson(_json)!;
    final same = UpdateCubit(_Service(r), _Platform('1.2.0'));
    await same.check();
    expect(same.state.available, isNull);

    final s = _Service(r, fail: true);
    final c = UpdateCubit(s, _Platform('1.1.0'));
    await c.check();
    expect(c.state.available, isNull);
    expect(c.state.checked, isFalse);
    await c.check();
    expect(s.calls, 2);

    final ok = UpdateCubit(_Service(r), _Platform('1.1.0'));
    await ok.check();
    expect(ok.state.available?.version, '1.2.0');
    await ok.check(); // sekali saja per aplikasi dibuka
  });

  testWidgets('kartu versi baru → catatan → Unduh membuka link arm64', (tester) async {
    final platform = _Platform('1.1.0');
    final cubit = UpdateCubit(_Service(AppRelease.fromJson(_json)), platform);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: MirTheme.light,
          home: const Scaffold(body: Column(children: [AppUpdateCard()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Versi 1.2.0 tersedia'), findsOneWidget);

    await tester.tap(find.text('Lihat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('• Bayar tunai lebih cepat'), findsOneWidget);
    expect(find.textContaining('Terpasang: 1.1.0'), findsOneWidget);

    expect(find.text('Perbarui sekarang (29,2 MB)'), findsOneWidget);
    // Cadangan: unduh lewat browser.
    await tester.ensureVisible(find.text('Unduh lewat browser (29,2 MB)'));
    await tester.tap(find.text('Unduh lewat browser (29,2 MB)'));
    await tester.pump();
    expect(platform.opened.single, endsWith('mir-kasir-1.2.0-arm64.apk'));
  });

  group('perbarui dari dalam aplikasi', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('mir_update'));
    tearDown(() => dir.deleteSync(recursive: true));

    Map<String, Object> small() => {
      ..._json,
      'downloads': {
        'arm64': {'url': 'https://x.test/arm64.apk', 'size': 100},
        'legacy': {'url': 'https://x.test/lama.apk', 'size': 80},
      },
    };

    test('unduh APK arm64 (progres) → layar pasang Android', () async {
      final p = _Platform('1.1.0', dir: dir.path);
      final d = _Downloader(100);
      final c = UpdateCubit(_Service(AppRelease.fromJson(small())), p, downloader: d);
      await c.check();
      final steps = <InstallStep>[];
      final sub = c.stream.listen((s) => steps.add(s.step));
      await c.install();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(d.urls.single, 'https://x.test/arm64.apk');
      expect(steps, containsAllInOrder([InstallStep.downloading, InstallStep.ready]));
      expect(p.installed.single, endsWith('mir-kasir-1.2.0.apk'));
      expect(File(p.installed.single).lengthSync(), 100);
    });

    test('HP lama (bukan arm64) → APK versi HP lama', () async {
      final p = _Platform('1.1.0', dir: dir.path, arm64: false);
      final d = _Downloader(80);
      final c = UpdateCubit(_Service(AppRelease.fromJson(small())), p, downloader: d);
      await c.check();
      await c.install();
      expect(d.urls.single, 'https://x.test/lama.apk');
      expect(c.state.step, InstallStep.ready);
    });

    test('belum diizinkan memasang → minta izin; setelah diizinkan tidak mengunduh ulang', () async {
      final p = _Platform('1.1.0', dir: dir.path, allowed: false);
      final d = _Downloader(100);
      final c = UpdateCubit(_Service(AppRelease.fromJson(small())), p, downloader: d);
      await c.check();
      await c.install();
      expect(c.state.step, InstallStep.needsPermission);
      expect(p.installed, isEmpty);

      p.allowed = true;
      await c.install();
      expect(c.state.step, InstallStep.ready);
      expect(d.urls, hasLength(1));
      expect(p.installed, hasLength(1));
    });

    test('ukuran file tidak cocok (unduhan terpotong) → gagal, tidak dipasang', () async {
      final p = _Platform('1.1.0', dir: dir.path);
      final c = UpdateCubit(_Service(AppRelease.fromJson(small())), p, downloader: _Downloader(42));
      await c.check();
      await c.install();
      expect(c.state.step, InstallStep.failed);
      expect(c.state.error, contains('rusak'));
      expect(p.installed, isEmpty);
    });

    test('bukan Android (tanpa folder unduhan) → pesan, tanpa unduhan', () async {
      final d = _Downloader(100);
      final c = UpdateCubit(_Service(AppRelease.fromJson(small())), _Platform('1.1.0'), downloader: d);
      await c.check();
      await c.install();
      expect(c.state.step, InstallStep.failed);
      expect(d.urls, isEmpty);
    });
  });

  testWidgets('sudah versi terbaru → tidak ada kartu', (tester) async {
    final cubit = UpdateCubit(_Service(AppRelease.fromJson(_json)), _Platform('1.2.0'));
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: Scaffold(body: AppUpdateCard())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('tersedia'), findsNothing);
  });
}
