import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirkasir/core/design/theme/mir_theme.dart';
import 'package:mirkasir/data/update/app_update.dart';
import 'package:mirkasir/presentation/widgets/app_update_card.dart';

class _Platform implements AppPlatform {
  _Platform(this.v);
  final String? v;
  final opened = <String>[];

  @override
  Future<String?> version() async => v;

  @override
  Future<bool> openUrl(String url) async {
    opened.add(url);
    return true;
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

    await tester.tap(find.text('Unduh (29,2 MB)'));
    await tester.pump();
    expect(platform.opened.single, endsWith('mir-kasir-1.2.0-arm64.apk'));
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
