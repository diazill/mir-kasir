import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/bento.dart';
import '../../../data/mock/cart_controller.dart';
import 'checkout_common.dart';

/// Pilih cara bayar: tunai, QRIS, transfer. Bon ditunda pemilik.
class PaymentScreen extends StatelessWidget {
  const PaymentScreen({super.key});

  Future<void> _next(BuildContext context) async {
    final cart = CartController.instance;
    switch (cart.method) {
      case PayMethod.tunai:
        context.push('/checkout/cash');
      case PayMethod.transfer:
      case PayMethod.qris:
        context.push('/checkout/transfer');
      case PayMethod.bon:
        // Bon ditunda pemilik; pilihan ini tidak ditampilkan.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Pembayaran')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
            children: [
              TotalHeader(total: cart.previewTotal, caption: 'Perkiraan total · ${cart.itemCount} barang'),
              const SizedBox(height: Space.lg),
              // Pelanggan dan bon ditunda pemilik: nota dicatat sebagai pembeli umum.
              const SectionHeader('Cara bayar'),
              // Dua baris x dua kartu; tinggi mengikuti isi (aman saat teks diperbesar).
              _MethodRow(
                const _MethodCard(m: PayMethod.tunai, icon: Icons.payments_outlined, hint: 'Hitung kembalian'),
                const _MethodCard(m: PayMethod.qris, icon: Icons.qr_code_2_rounded, hint: 'Scan QRIS toko'),
              ),
              const SizedBox(height: Space.md - 4),
              _MethodRow(
                const _MethodCard(
                  m: PayMethod.transfer,
                  icon: Icons.account_balance_outlined,
                  hint: 'Ke rekening toko',
                ),
                const SizedBox(),
              ),
            ],
          ),
          bottomNavigationBar: BottomActionBar(
            child: FilledButton(
              onPressed: () => _next(context),
              child: Text(cart.method == PayMethod.bon ? 'Simpan sebagai bon' : 'Lanjut · ${cart.method.label}'),
            ),
          ),
        );
      },
    );
  }
}

class _MethodRow extends StatelessWidget {
  const _MethodRow(this.a, this.b);
  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: Space.md - 4),
          Expanded(child: b),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({required this.m, required this.icon, required this.hint});
  final PayMethod m;
  final IconData icon;
  final String hint;
  bool get enabled => true;

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final selected = cart.method == m;
    final color = switch (m) {
      PayMethod.tunai => Bento.teal,
      PayMethod.qris => Bento.blue,
      PayMethod.transfer => Bento.lavender,
      PayMethod.bon => Bento.amber,
    };
    final fg = !enabled
        ? cs.onSurfaceVariant
        : selected
        ? color.fg
        : cs.onSurface;

    return Semantics(
      selected: selected,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: PressScale(
          onTap: enabled ? () => cart.setMethod(m) : null,
          semanticLabel: '${m.label}, $hint',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: kEmphasized,
            padding: const EdgeInsets.all(Space.md),
            decoration: BoxDecoration(
              gradient: selected ? color.gradient : null,
              color: selected ? null : cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(Radii.lg),
              border: Border.all(color: selected ? color.accent : Colors.transparent, width: 2.5),
              boxShadow: kSoftShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BentoIcon(icon, color: color, size: 48),
                    const Spacer(),
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: selected ? color.accent : cs.outline,
                      size: 28,
                    ),
                  ],
                ),
                const SizedBox(height: Space.md),
                Text(m.label, style: t.titleMedium?.copyWith(color: fg)),
                Text(hint, style: t.bodySmall?.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
