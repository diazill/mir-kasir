import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/bento.dart';
import '../../../core/widgets/customer_picker.dart';
import '../../../data/mock/cart_controller.dart';
import '../../../data/mock/mock_data.dart';
import 'checkout_common.dart';

/// Pilih pelanggan dan cara bayar (POS-05, POS-06).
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
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.request_quote_outlined, size: 32),
            title: const Text('Catat sebagai bon?'),
            content: Text('${rupiah(cart.previewTotal)} akan dicatat sebagai piutang ${cart.customer.name}.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, catat bon')),
            ],
          ),
        );
        if (ok == true && context.mounted) await saveTransaction(context, paid: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final t = Theme.of(context).textTheme;
        final isWalkIn = cart.customer.id == walkIn.id;

        return Scaffold(
          appBar: AppBar(title: const Text('Pembayaran')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.lg),
            children: [
              TotalHeader(total: cart.previewTotal, caption: 'Perkiraan total · ${cart.itemCount} barang'),
              const SizedBox(height: Space.lg),
              const SectionHeader('Pelanggan'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.xs),
                  leading: CircleAvatar(
                    backgroundColor: cs.secondaryContainer,
                    child: Icon(Icons.person_rounded, color: cs.onSecondaryContainer),
                  ),
                  title: Text(cart.customer.name),
                  subtitle: cart.customer.debt > 0
                      ? Text('Bon belum lunas: ${rupiah(cart.customer.debt)}')
                      : Text(isWalkIn ? 'Tanpa data pelanggan' : 'Pelanggan langganan'),
                  trailing: Text('Ganti', style: t.labelLarge?.copyWith(color: cs.primary)),
                  onTap: () => showCustomerPicker(context),
                ),
              ),
              const SizedBox(height: Space.lg),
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
                _MethodCard(
                  m: PayMethod.bon,
                  icon: Icons.request_quote_outlined,
                  hint: isWalkIn ? 'Pilih pelanggan dulu' : 'Bayar nanti',
                  enabled: !isWalkIn,
                ),
              ),
              if (cart.method == PayMethod.bon) ...[
                const SizedBox(height: Space.md),
                const ToneChip(
                  'Bon hanya untuk pelanggan terdaftar',
                  tone: Tone.info,
                  icon: Icons.info_outline_rounded,
                ),
              ],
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
  const _MethodCard({required this.m, required this.icon, required this.hint, this.enabled = true});
  final PayMethod m;
  final IconData icon;
  final String hint;
  final bool enabled;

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
