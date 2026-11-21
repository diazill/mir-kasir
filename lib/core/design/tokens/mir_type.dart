import 'package:flutter/painting.dart';

/// Skala tipografi. Sumber: docs/design/design-system.md §3
/// Warna tidak diisi di sini; tema yang memberi warna.
///
/// Tangga ukuran: (11 lencana) · 13 · 14 · 16 · 17 · 18 · 20 · 22 · 24 · 26 · 28 · 36 · 40.
/// Lebih besar dari skala aplikasi umum (12/14/16/20/24/32) karena pengguna
/// termasuk staf lanjut usia: tidak ada teks isi di bawah 14.
/// Aturan: layar dan widget TIDAK menulis `fontSize:` sendiri; pakai token
/// di sini (`copyWith` hanya untuk warna, ketebalan, atau jarak huruf).
abstract final class MirType {
  static const String family = 'Figtree';
  static const List<String> fallback = ['Roboto'];

  /// Digit sama lebar supaya angka tidak bergeser saat berubah.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const _base = TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontFeatures: tabular);

  /// Total besar, stok di lembar scan.
  static final numberXL = _base.copyWith(fontSize: 40, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -0.8);

  /// Angka paling menonjol di layar: total penjualan, cincin opname, logo.
  static final display = _base.copyWith(fontSize: 36, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -0.6);

  /// Angka di ubin, total nota.
  static final numberL = _base.copyWith(fontSize: 28, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -0.3);

  /// Angka sedang: total di bilah Bayar, nilai di kartu statistik.
  static final numberM = _base.copyWith(fontSize: 24, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -0.2);

  /// Judul besar di kepala layar ("Halo, Staf Toko", "Jual", "Buka toko").
  static final screenTitle = _base.copyWith(fontSize: 26, fontWeight: FontWeight.w800, height: 1.15);

  /// Judul penting yang bukan angka ("Transaksi tersimpan").
  static final headline = _base.copyWith(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2);

  /// Judul layar, judul lembar.
  static final title = _base.copyWith(fontSize: 22, fontWeight: FontWeight.w800, height: 1.2);

  /// Judul bagian.
  static final section = _base.copyWith(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2);

  /// Nama barang, judul baris.
  static final item = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3);

  /// Harga.
  static final price = _base.copyWith(fontSize: 18, fontWeight: FontWeight.w800, height: 1.2);

  /// Isi.
  static final body = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w400, height: 1.45);
  static final bodyStrong = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700, height: 1.45);

  /// Keterangan. Ukuran terkecil untuk teks isi.
  static final caption = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w500, height: 1.4);

  /// Angka di lencana merah (mis. "2" di ikon Pesanan). Satu-satunya di bawah 13,
  /// karena hanya berisi 1–2 digit di bulatan berwarna kontras.
  static final badge = _base.copyWith(fontSize: 11, fontWeight: FontWeight.w800, height: 1);

  /// Label navigasi bawah saja.
  static final nav = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);

  /// Tombol.
  static final button = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w800);
  static final buttonXL = _base.copyWith(fontSize: 20, fontWeight: FontWeight.w800);
}
