import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/design/widgets/mir_widgets.dart';
import '../../../data/api/mir_api.dart';
import '../../../data/warehouse/warehouse_cubit.dart';
import '../../../data/warehouse/warehouse_models.dart';
import 'warehouse_widgets.dart';

/// Pemilih foto; diganti di tes.
typedef PhotoPicker = Future<XFile?> Function(ImageSource source);

Future<XFile?> _defaultPicker(ImageSource source) =>
    // Diperkecil di HP: ±1200 px, kualitas 82 → umumnya 150–300 KB, hemat kuota.
    ImagePicker().pickImage(source: source, maxWidth: 1200, maxHeight: 1200, imageQuality: 82);

PhotoPicker photoPicker = _defaultPicker;

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<XFile?> _pick(BuildContext context, ImageSource source) async {
  try {
    return await photoPicker(source);
  } on PlatformException {
    if (context.mounted) {
      _say(
        context,
        source == ImageSource.camera
            ? 'Kamera tidak bisa dibuka. Izinkan akses kamera untuk MirKasir di Pengaturan HP.'
            : 'Galeri tidak bisa dibuka. Izinkan akses foto di Pengaturan HP.',
      );
    }
    return null;
  }
}

/// Ambil foto → pratinjau → unggah. Foto pertama otomatis jadi foto utama (server).
Future<void> startPhotoFlow(BuildContext context, WhProduct product, ImageSource source) async {
  final file = await _pick(context, source);
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return;
  final cubit = context.read<WarehouseCubit>();
  final done = await Navigator.of(context).push<UploadedImage>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: PhotoPreviewScreen(
          product: product,
          bytes: bytes,
          filename: file.name.isEmpty ? 'foto.jpg' : file.name,
          source: source,
        ),
      ),
    ),
  );
  if (done != null && context.mounted) {
    HapticFeedback.mediumImpact();
    _say(context, 'Foto tersimpan · tampil juga di toko online');
  }
}

/// Pratinjau sebelum dikirim, dengan progres unggah.
class PhotoPreviewScreen extends StatefulWidget {
  const PhotoPreviewScreen({
    super.key,
    required this.product,
    required this.bytes,
    required this.filename,
    required this.source,
  });
  final WhProduct product;
  final Uint8List bytes;
  final String filename;
  final ImageSource source;

  @override
  State<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends State<PhotoPreviewScreen> {
  late Uint8List _bytes = widget.bytes;
  late String _name = widget.filename;
  double? _progress; // null = belum mengunggah
  String? _error;

  bool get _busy => _progress != null;

  Future<void> _retake() async {
    final f = await _pick(context, widget.source);
    if (f == null) return;
    final b = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = b;
      _name = f.name.isEmpty ? 'foto.jpg' : f.name;
      _error = null;
    });
  }

  Future<void> _upload() async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    final cubit = context.read<WarehouseCubit>();
    try {
      final r = await cubit.service.uploadImage(
        productId: widget.product.id,
        bytes: _bytes,
        filename: _name,
        onProgress: (v) {
          if (mounted) setState(() => _progress = v);
        },
      );
      cubit.applyPhoto(widget.product.id, r);
      if (mounted) Navigator.pop(context, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _progress = null;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = ((_progress ?? 0) * 100).round();
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(MirSpace.screen, MirSpace.s8, MirSpace.screen, MirSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    MirCircleButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Batal',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                    ),
                    const SizedBox(width: MirSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Foto barang', style: MirType.caption.copyWith(color: cs.onSurfaceVariant)),
                          Text(
                            widget.product.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: MirType.title.copyWith(color: cs.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: MirSpace.s16),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: MirPalette.ink900,
                          child: Image.memory(
                            _bytes,
                            fit: BoxFit.contain,
                            semanticLabel: 'Pratinjau foto ${widget.product.title}',
                          ),
                        ),
                        if (_busy)
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.all(MirSpace.s12),
                              decoration: BoxDecoration(
                                color: MirPalette.card.withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          pct >= 100 ? 'Menyimpan…' : 'Mengunggah foto…',
                                          style: MirType.bodyStrong.copyWith(color: cs.onSurface),
                                        ),
                                      ),
                                      Text('$pct%', style: MirType.bodyStrong.copyWith(color: cs.onSurface)),
                                    ],
                                  ),
                                  const SizedBox(height: MirSpace.s8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: pct >= 100 ? null : _progress,
                                      minHeight: 8,
                                      backgroundColor: MirPalette.green50,
                                      semanticsLabel: 'Mengunggah foto',
                                      semanticsValue: '$pct%',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[const SizedBox(height: MirSpace.s12), WhInlineMessage(text: _error!)],
                const SizedBox(height: MirSpace.s12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _retake,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(widget.source == ImageSource.camera ? 'Ulangi' : 'Pilih lain'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                      ),
                    ),
                    const SizedBox(width: MirSpace.s8),
                    Expanded(
                      flex: 3,
                      child: MirPrimaryButton(
                        label: _error != null ? 'Coba lagi' : 'Pakai foto ini',
                        loading: _busy,
                        onPressed: _upload,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: MirSpace.s8),
                Text(
                  'Foto diperkecil otomatis supaya hemat kuota.',
                  textAlign: TextAlign.center,
                  style: MirType.caption.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lembar pilihan sumber foto (Kamera / Galeri). Di perangkat tanpa kamera langsung galeri.
Future<void> choosePhotoSource(BuildContext context, WhProduct product) async {
  if (!kHasCamera) return startPhotoFlow(context, product, ImageSource.gallery);
  final src = await showModalBottomSheet<ImageSource>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: MirPalette.card,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(MirSpace.s16, 0, MirSpace.s16, MirSpace.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ambil foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pilih dari galeri'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (src != null && context.mounted) await startPhotoFlow(context, product, src);
}
