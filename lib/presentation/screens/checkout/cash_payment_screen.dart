import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';
import 'checkout_common.dart';

/// Bayar tunai: masukkan uang diterima, aplikasi menghitung kembalian (POS-06).
class CashPaymentScreen extends StatefulWidget {
  const CashPaymentScreen({super.key});

  @override
  State<CashPaymentScreen> createState() => _CashPaymentScreenState();
}

class _CashPaymentScreenState extends State<CashPaymentScreen> {
  String _input = '';

  int get _received => int.tryParse(_input) ?? 0;

  void _press(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_input.isNotEmpty) _input = _input.substring(0, _input.length - 1);
      } else if (_input.length < 10) {
        _input = (_input + k).replaceFirst(RegExp(r'^0+'), '');
      }
    });
  }

  void _set(int v) {
    HapticFeedback.selectionClick();
    setState(() => _input = v.toString());
  }

  /// Usulan nominal: uang pas, lalu pembulatan ke 50rb dan 100rb berikutnya.
  List<int> _suggestions(int total) {
    int up(int step) => ((total + step - 1) ~/ step) * step;
    return {total, up(50000), up(100000), up(100000) + 100000}.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final total = cart.previewTotal;
    final diff = _received - total;
    final enough = diff >= 0;
    final canPartial = !enough && _received > 0 && cart.customer.id != walkIn.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Bayar tunai')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
        children: [
          TotalHeader(total: total),
          const SizedBox(height: Space.md),
          // Uang diterima + kembalian
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Uang diterima', style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                  Semantics(
                    liveRegion: true,
                    child: Text(rupiah(_received), style: t.headlineMedium?.copyWith(fontFeatures: kTabularFigures)),
                  ),
                  const SizedBox(height: Space.sm),
                  if (_received == 0)
                    const ToneChip('Ketik nominal atau pilih di bawah', tone: Tone.neutral)
                  else if (enough)
                    ToneChip('Kembalian ${rupiah(diff)}', tone: Tone.success, icon: Icons.check_circle_rounded)
                  else
                    ToneChip('Kurang ${rupiah(-diff)}', tone: Tone.warning, icon: Icons.warning_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.md - 4),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final (i, v) in _suggestions(total).indexed)
                ActionChip(
                  label: Text(i == 0 ? 'Uang pas' : rupiah(v)),
                  avatar: i == 0 ? const Icon(Icons.done_all_rounded) : null,
                  onPressed: () => _set(v),
                ),
            ],
          ),
          const SizedBox(height: Space.md),
          _Numpad(onKey: _press),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canPartial) ...[
              Text(
                'Sisa ${rupiah(-diff)} dicatat sebagai bon ${cart.customer.name}.',
                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.sm),
            ],
            FilledButton(
              onPressed: enough || canPartial ? () => saveTransaction(context, paid: _received) : null,
              child: Text(
                CartController.instance.training
                    ? 'Selesaikan (latihan)'
                    : (canPartial ? 'Simpan · bayar sebagian' : 'Simpan transaksi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Numpad extends StatelessWidget {
  const _Numpad({required this.onKey});
  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '000', '0', '⌫'];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: Space.sm,
      crossAxisSpacing: Space.sm,
      childAspectRatio: 2.0,
      children: [
        for (final k in keys)
          Material(
            color: k == '⌫' ? cs.surfaceContainerHigh : cs.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md + 4),
              side: BorderSide(color: cs.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onKey(k),
              child: Center(
                child: k == '⌫'
                    ? Icon(Icons.backspace_outlined, semanticLabel: 'Hapus angka', color: cs.onSurface)
                    : Text(k, style: Theme.of(context).textTheme.headlineSmall),
              ),
            ),
          ),
      ],
    );
  }
}
