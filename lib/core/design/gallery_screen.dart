import 'package:flutter/material.dart';

import 'widgets/mir_widgets.dart';

/// Galeri komponen design system. Hanya untuk pengembangan (route `/design`).
/// Semua nama dan angka di sini adalah contoh.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  MirAppMode _mode = MirAppMode.kasir;
  double _qty = 2;
  bool _loading = false;

  static const _bekatul = AssetImage('assets/demo/bekatul.webp');
  static const _whiskas = AssetImage('assets/demo/whiskas.webp');
  static const _felibite = AssetImage('assets/demo/felibite.webp');

  Future<void> _switchMode() async {
    final m = await showMirModeSheet(context, current: _mode, note: 'Nota berjalan tetap tersimpan.');
    if (m != null && mounted) setState(() => _mode = m);
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) {
    final kasir = _mode == MirAppMode.kasir;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          MirHeroHeader(
            leading: MirCircleButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Kembali',
              style: MirCircleStyle.onDark,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            modeSwitch: MirModeSwitch(mode: _mode, onTap: _switchMode),
            trailing: MirAvatarButton(initials: 'RN', onTap: () => _say('Akun')),
            caption: kasir ? 'Penjualan hari ini' : 'Menunggu diterima',
            headline: kasir ? 'Rp 2.876.000' : '3 pembelian',
            chips: [
              MirHeadChip(kasir ? '5 nota' : '1 opname berjalan'),
              const MirSyncChip(state: MirSynced('08.02'), onDark: true),
            ],
            action: MirPrimaryButton(
              label: kasir ? 'Mulai jual' : 'Scan barang',
              icon: Icons.qr_code_scanner_rounded,
              xl: true,
              onPressed: () => _say(kasir ? 'Mulai jual' : 'Scan barang'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(MirSpace.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Row2(
                  MirStatTile(
                    icon: kasir ? Icons.local_shipping_outlined : Icons.move_to_inbox_outlined,
                    label: kasir ? 'Pesanan baru' : 'Terima barang',
                    count: kasir ? 2 : 3,
                    onTap: () {},
                  ),
                  MirStatTile(
                    icon: kasir ? Icons.receipt_long_outlined : Icons.fact_check_outlined,
                    label: kasir ? 'Nota hari ini' : 'Stok opname',
                    count: kasir ? 5 : null,
                    onTap: () {},
                  ),
                ),
                const SizedBox(height: MirSpace.gap),
                MirRunningCard(
                  leading: kasir
                      ? const MirPhotoStack(images: [_bekatul, _whiskas, _felibite])
                      : const MirProgressRing(value: 5 / 8),
                  caption: kasir ? '3 barang · Umum' : 'Opname berjalan',
                  title: kasir ? 'Rp 412.000' : '5 dari 8 barang',
                  actionLabel: 'Lanjut',
                  onAction: () {},
                ),

                const _Title('Tombol'),
                MirPrimaryButton(
                  label: 'Simpan transaksi',
                  loading: _loading,
                  onPressed: () async {
                    setState(() => _loading = true);
                    await Future.delayed(const Duration(seconds: 1));
                    if (mounted) setState(() => _loading = false);
                  },
                ),
                const SizedBox(height: MirSpace.s12),
                MirSecondaryButton(label: 'Sinkron sekarang', icon: Icons.sync_rounded, onPressed: () {}),
                const SizedBox(height: MirSpace.s12),
                OutlinedButton(onPressed: () {}, child: const Text('Scan barang lain')),
                const SizedBox(height: MirSpace.s12),
                const MirPrimaryButton(label: 'Nonaktif', onPressed: null),
                const SizedBox(height: MirSpace.s12),
                Row(
                  children: [
                    MirCircleButton(icon: Icons.tune_rounded, tooltip: 'Filter', onPressed: () {}),
                    const SizedBox(width: MirSpace.s12),
                    MirCircleButton(
                      icon: Icons.qr_code_scanner_rounded,
                      tooltip: 'Scan',
                      style: MirCircleStyle.primary,
                      onPressed: () {},
                    ),
                  ],
                ),

                const _Title('Bilah ganda'),
                MirDualBar(
                  secondaryLabel: 'Simpan',
                  onSecondary: () => _say('Nota disimpan'),
                  primaryLabel: 'Bayar · Rp 412.000',
                  onPrimary: () => _say('Bayar'),
                ),

                const _Title('Kartu produk'),
                _Row2(
                  MirProductCard(
                    name: 'Bekatul',
                    price: 6000,
                    caption: 'per kg · stok 220',
                    image: _bekatul,
                    qtyLabel: '2 kg',
                    onAdd: () {},
                  ),
                  MirProductCard(
                    name: 'Whiskas Junior 450 g',
                    price: 28000,
                    caption: 'bungkus · stok 14',
                    image: _whiskas,
                    onAdd: () {},
                  ),
                ),
                const SizedBox(height: MirSpace.gap),
                _Row2(
                  MirProductCard(
                    name: 'Felibite 500 g',
                    price: 24000,
                    caption: 'bungkus · sisa 3',
                    captionStatus: MirStatus.warning,
                    image: _felibite,
                    onAdd: () {},
                  ),
                  const MirProductCard(
                    name: 'Jagung giling',
                    price: 6500,
                    caption: 'per kg · habis',
                    captionStatus: MirStatus.danger,
                    soldOut: true,
                    onAdd: null,
                  ),
                ),

                const _Title('Jumlah (bisa diketik)'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: MirQtyField(
                    value: _qty,
                    unit: 'kg',
                    step: 0.5,
                    min: 0.5,
                    allowDecimal: true,
                    onChanged: (v) => setState(() => _qty = v),
                  ),
                ),

                const _Title('Status'),
                const Wrap(
                  spacing: MirSpace.s8,
                  runSpacing: MirSpace.s8,
                  children: [
                    MirStatusBadge('Tersedia', status: MirStatus.ok, icon: Icons.check_circle_outline_rounded),
                    MirStatusBadge('Sisa 3', status: MirStatus.warning, icon: Icons.warning_amber_rounded),
                    MirStatusBadge('Habis', status: MirStatus.danger, icon: Icons.block_rounded),
                    MirStatusBadge('Pesanan baru', status: MirStatus.info, icon: Icons.fiber_new_rounded),
                    MirStatusBadge('Belum terkirim', status: MirStatus.warning, icon: Icons.cloud_off_rounded),
                  ],
                ),
                const SizedBox(height: MirSpace.s12),
                const Wrap(
                  spacing: MirSpace.s8,
                  runSpacing: MirSpace.s8,
                  children: [
                    MirSyncChip(state: MirSynced('08.02')),
                    MirSyncChip(state: MirSyncPending(3)),
                    MirSyncChip(state: MirSyncOffline()),
                  ],
                ),

                const _Title('Harga dan angka'),
                MirPrice(412000, style: MirType.numberXL),
                MirPrice(28000, style: MirType.numberL),
                const MirPrice(6000),

                const _Title('Isian'),
                const TextField(decoration: InputDecoration(labelText: 'Email atau username')),
                const SizedBox(height: MirSpace.s12),
                const SearchBar(hintText: 'Cari produk', leading: Icon(Icons.search_rounded)),
                const SizedBox(height: MirSpace.s12),
                Wrap(
                  spacing: MirSpace.s8,
                  children: [
                    FilterChip(label: const Text('Semua'), selected: true, onSelected: (_) {}),
                    FilterChip(label: const Text('Kucing'), selected: false, onSelected: (_) {}),
                    FilterChip(label: const Text('Burung'), selected: false, onSelected: (_) {}),
                  ],
                ),

                const _Title('Dialog konfirmasi'),
                OutlinedButton(
                  onPressed: () => showMirConfirm(
                    context,
                    title: 'Kosongkan nota?',
                    message: 'Semua barang di nota berjalan akan dihapus.',
                    confirmLabel: 'Kosongkan',
                    destructive: true,
                  ),
                  child: const Text('Buka dialog'),
                ),

                const _Title('Kosong dan gagal'),
                SizedBox(
                  height: 340,
                  child: MirEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Produk tidak ketemu',
                    message: 'Coba kata lain, atau scan barcode di kemasan.',
                    actionLabel: 'Scan barcode',
                    onAction: () {},
                  ),
                ),
                SizedBox(
                  height: 380,
                  child: MirErrorState(
                    title: 'Sinkron gagal',
                    message: 'Tidak ada sinyal. Periksa internet, lalu coba lagi.',
                    onRetry: () {},
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(MirSpace.s4, MirSpace.s32, 0, MirSpace.s12),
      child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
    );
  }
}

/// Dua anak sama tinggi dalam satu baris.
class _Row2 extends StatelessWidget {
  const _Row2(this.a, this.b);
  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: MirSpace.gap),
          Expanded(child: b),
        ],
      ),
    );
  }
}
