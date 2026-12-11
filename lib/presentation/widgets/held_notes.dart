import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/widgets/mir_widgets.dart';
import '../../core/utils/format.dart';
import '../../data/mock/cart_controller.dart';

/// Jarak tambahan pesan singkat dari bawah, untuk layar yang punya bilah melayang di atas dok
/// (layar Jual: bilah total + Tahan + Bayar). Pesan tidak boleh menutupi tombol itu.
class CartToastLift extends InheritedWidget {
  const CartToastLift({super.key, required this.lift, required super.child});
  final double lift;

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CartToastLift>()?.lift ?? 0;

  @override
  bool updateShouldNotify(CartToastLift old) => old.lift != lift;
}

SnackBar _snack(BuildContext context, String text) {
  // Bilah total hanya tampil bila nota berisi.
  final lift = CartController.instance.isEmpty ? 0.0 : CartToastLift.of(context);
  return SnackBar(
    content: Text(text),
    margin: lift == 0 ? null : EdgeInsets.fromLTRB(MirSpace.s16, 0, MirSpace.s16, lift),
  );
}

/// Pesan singkat saat jumlah ditolak (mis. stok tidak cukup). [problem] null = tidak ada apa-apa.
void showCartProblem(BuildContext context, String? problem) {
  if (problem == null) return;
  HapticFeedback.heavyImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(_snack(context, problem));
}

void _toast(BuildContext context, String text) {
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(_snack(context, text));
}

/// Tahan nota berjalan: pelanggan masih memilih, kasir melayani pelanggan berikutnya.
/// Minta nama/ciri pelanggan (boleh kosong). True bila nota ditahan.
Future<bool> holdCurrentNote(BuildContext context) async {
  final cart = CartController.instance;
  if (cart.isEmpty) return false;
  final suggestion = cart.activeLabel ?? cart.nextLabel();
  final label = await showDialog<String>(
    context: context,
    builder: (_) => _HoldDialog(suggestion: suggestion),
  );
  if (label == null || !context.mounted) return false;
  final name = cart.hold(label: label);
  if (name == null) return false;
  _toast(context, 'Nota $name ditahan. Silakan layani pelanggan berikutnya.');
  return true;
}

/// Lanjutkan nota yang ditahan. Nota berjalan yang belum kosong otomatis ikut ditahan.
void resumeHeldNote(BuildContext context, HeldNote note) {
  final parked = CartController.instance.resume(note);
  _toast(
    context,
    parked == null
        ? 'Nota ${note.label} dilanjutkan.'
        : 'Nota ${note.label} dilanjutkan. Nota tadi ditahan sebagai $parked.',
  );
}

Future<void> _discard(BuildContext context, HeldNote note) async {
  final ok = await showMirConfirm(
    context,
    icon: Icons.delete_outline_rounded,
    title: 'Hapus nota ${note.label}?',
    message: '${note.itemCount} barang di nota ini akan dihapus. Pakai ini bila pelanggan batal membeli.',
    confirmLabel: 'Hapus nota',
    destructive: true,
  );
  if (ok && context.mounted) {
    CartController.instance.discardHeld(note);
    _toast(context, 'Nota ${note.label} dihapus.');
  }
}

class _HoldDialog extends StatefulWidget {
  const _HoldDialog({required this.suggestion});
  final String suggestion;

  @override
  State<_HoldDialog> createState() => _HoldDialogState();
}

class _HoldDialogState extends State<_HoldDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void done() => Navigator.pop(context, _ctrl.text.trim());
    return AlertDialog(
      icon: const Icon(Icons.pause_circle_outline_rounded, size: 32),
      title: const Text('Tahan nota ini?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Barang tetap tersimpan. Lanjutkan nota ini kapan saja dari layar Jual.'),
          const SizedBox(height: MirSpace.s16),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => done(),
            decoration: InputDecoration(
              labelText: 'Nama atau ciri pelanggan',
              hintText: widget.suggestion,
              helperText: 'Boleh kosong, mis. "Pak Budi" atau "baju merah"',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: done, child: const Text('Tahan nota')),
      ],
    );
  }
}

/// Deretan nota yang ditahan (layar Jual). Ketuk untuk melanjutkan; ✕ untuk menghapus.
class HeldNotesStrip extends StatelessWidget {
  const HeldNotesStrip({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        if (cart.held.isEmpty) return const SizedBox.shrink();
        final cs = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(top: MirSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(left: padding.left, right: padding.right),
                child: Text(
                  '${cart.held.length} nota ditahan · ketuk untuk melanjutkan',
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: MirSpace.s8),
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.only(left: padding.left, right: padding.right),
                  itemCount: cart.held.length,
                  separatorBuilder: (_, _) => const SizedBox(width: MirSpace.s8),
                  itemBuilder: (_, i) => _HeldChip(note: cart.held[i]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeldChip extends StatelessWidget {
  const _HeldChip({required this.note});
  final HeldNote note;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (n, suffix) = rupiahShort(note.previewTotal);
    return Material(
      color: MirPalette.gold100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: MirPalette.gold500),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => resumeHeldNote(context, note),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(MirSpace.s12, 0, 0, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.pause_circle_filled_rounded, color: MirPalette.gold800),
              const SizedBox(width: MirSpace.s8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MirType.bodyStrong.copyWith(color: cs.onSurface),
                    ),
                    Text(
                      '${note.itemCount} barang · Rp $n$suffix · ${jam(note.heldAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MirType.caption.copyWith(color: MirPalette.gold900),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus nota ${note.label}',
                onPressed: () => _discard(context, note),
                icon: const Icon(Icons.close_rounded, color: MirPalette.gold900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
