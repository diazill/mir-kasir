import 'package:flutter/foundation.dart';

import 'design/widgets/mir_shell.dart';

// SEMENTARA: mode aktif disimpan di memori.
// TODO(POS-01): mode yang tersedia ditentukan izin dari GET /me.
// State management final menunggu keputusan (lihat PRD-IMPLEMENTATION-CHECKLIST.md).

/// Mode kerja yang sedang aktif.
final ValueNotifier<MirAppMode> appMode = ValueNotifier(MirAppMode.kasir);

/// Mode yang boleh dipakai akun ini. Satu mode → pemilih mode tidak bisa ditekan.
final ValueNotifier<Set<MirAppMode>> allowedModes = ValueNotifier({MirAppMode.kasir, MirAppMode.gudang});
