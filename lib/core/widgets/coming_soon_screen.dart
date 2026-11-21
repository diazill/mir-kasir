import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Layar sementara untuk fitur yang belum dibuat.
/// Menyebut ID fitur PRD supaya jelas apa yang akan muncul di sini.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.description,
    required this.prdRef,
  });

  final String title;
  final IconData icon;
  final String description;
  final String prdRef;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(Space.lg),
                    decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
                    child: Icon(icon, size: 40, color: cs.onPrimaryContainer),
                  ),
                  const SizedBox(height: Space.lg),
                  Text('Belum tersedia', style: text.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: Space.sm),
                  Text(
                    description,
                    style: text.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: Space.md),
                  Chip(label: Text(prdRef), visualDensity: VisualDensity.compact),
                  const SizedBox(height: Space.xl),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Kembali'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
