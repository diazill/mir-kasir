# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

- **Kasir** di toko MIR Pakan Ternak (Salatiga). Melayani pembeli sambil banyak bergerak di antara rak, HP dipegang satu tangan. Sebagian staf berusia lanjut: teks harus besar dan kontras.
- **Staf gudang**: scan barang, terima barang dari pemasok, koreksi dan opname stok.
- **Owner / Admin**: boleh memakai kedua mode sesuai izin.

Peran dan izin berasal dari Laravel; akunnya sama dengan panel admin Filament.

## Product Purpose

MirKasir menggantikan pencatatan manual di toko. Satu aplikasi, dua mode kerja:

- **Mode Kasir**: jual, pelanggan, pembayaran, struk, riwayat, pesanan online, cek stok (POS-01 s/d POS-10).
- **Mode Gudang**: scan dan cek barang, terima barang, koreksi stok, stok opname, daftarkan barcode (GDG-01 s/d GDG-05).

Berhasil berarti: penjualan selesai dengan sesedikit mungkin ketukan, stok di aplikasi sama dengan di panel admin, dan tidak ada transaksi ganda.

## Positioning

Bagian dari satu sistem MIR: toko online (Next.js), panel admin (Filament), dan aplikasi ini memakai API Laravel dan data yang sama. Laravel adalah sumber kebenaran harga, total, dan stok; aplikasi hanya menampilkan pratinjau.

## Operating Context

- Dipakai di dalam toko: cahaya ruangan terang, tidak kena matahari langsung.
- Mobilitas tinggi: staf berkeliling rak sambil memegang HP.
- Perangkat: HP Android biasa (target utama) dan tablet Android di meja kasir. Windows hanya untuk pengembangan.
- Perangkat keras: kamera HP untuk scan barcode, printer thermal Bluetooth untuk struk.
- Barang: pakan curah dijual per kg atau per karung (1 karung = N kg), kemasan pabrik dijual per bungkus/pcs. Toko juga menjual pakan kucing, burung, dan aksesori (petshop).
- Pembayaran: tunai, transfer, QRIS manual, bayar sebagian, bon/piutang.

## Capabilities and Constraints

- Semua data lewat API Laravel. Tidak ada koneksi langsung ke database atau Supabase.
- Aplikasi mengirim ID produk, satuan, jumlah, pelanggan, dan pembayaran; bukan harga.
- Harga beli dan laba tidak pernah sampai ke aplikasi.
- Transaksi memakai `Idempotency-Key`; kirim ulang tidak membuat nota ganda.
- Format error backend: `{code, message, details|errors}`; kode `STOK_TIDAK_CUKUP` (422).
- Stok disimpan desimal dalam satuan dasar produk; `allow_decimal_qty` menentukan boleh tidaknya jumlah pecahan.
- Bahasa antarmuka: Indonesia.
- Selalu tema terang (keputusan pemilik: staf lanjut usia).
- Di awal buka toko aplikasi wajib online untuk menyinkronkan semua data (keputusan pemilik, 15 Nov 2026).
- Setelah sinkron pagi, transaksi boleh offline; nota dikirim saat pengguna menekan tombol Sinkron (keputusan pemilik, 15 Nov 2026).

**Belum diputuskan**

- State management (Bloc atau Riverpod): ditunda sampai API siap.
- Printer thermal (58 atau 80 mm, model), batas ubah harga kasir, siapa yang boleh memberi bon, ganti akun cepat.

## Brand Commitments

- Nama toko: **MIR Pakan Ternak** (logo: "MIR — Pakan Ternak & Petshop", mahkota emas di atas hijau).
- Identitas visual mengikuti toko online MIR (keputusan pemilik, 15 Nov 2026): hijau merek, aksen terakota, merah marun spanduk toko, permukaan krem hangat. Aplikasi memakai warna logo (hijau `#087b3a`, emas `#eba73a`) dan huruf Figtree (dipilih pemilik, 18 Nov 2026).
- Nama aplikasi: MirKasir.
- Referensi yang disukai pemilik sebagai patokan kerapian (bukan untuk ditiru): beranda Majoo Lite; "Point of sale app" karya UI Raihan (Dribbble); "Mobile Inventory UX for Barcode Scanning & Transfers" karya UITOP (Dribbble). Rincian di `docs/design/art-direction.md`.

## Evidence on Hand

- Token warna dan huruf toko online: `Z:\Project\Website\mirshop_app\src\app\globals.css`.
- Logo: `Z:\Project\Website\mirshop_app\public\images\reference\mir-logo.webp`.
- Foto depan toko: `Z:\Project\Website\mirshop_app\public\images\reference\storefront.webp`.
- Foto produk asli (5): `Z:\Project\Website\mirshop_app\public\images\products\`.
- PRD: `docs/03-prd-kasir-mobile-flutter.md`. Status: `PRD-IMPLEMENTATION-CHECKLIST.md`.
- Belum ada: foto produk untuk seluruh katalog, data penjualan asli. Data di aplikasi saat ini adalah contoh dan tidak boleh ditampilkan sebagai data asli.

## Product Principles

1. Transaksi dulu: aksi jual selalu paling mudah dijangkau jempol.
2. Angka adalah isi: harga, jumlah, total, dan stok harus terbaca sekilas sambil berjalan.
3. Aplikasi tidak pernah mengaku tahu lebih dari server: pratinjau diberi label, status "menunggu konfirmasi" ditampilkan apa adanya.
4. Satu sistem untuk dua mode: komponen sama, penekanan berbeda.
5. Tidak ada fitur bisnis karangan: yang di luar PRD ditandai sebagai usulan.

## Accessibility & Inclusion

- Teks isi minimal 16, kontras teks utama mengarah ke 7:1.
- Target sentuh minimal 48dp; nyaman satu tangan.
- Tahan teks sistem diperbesar 130% tanpa terpotong.
- Menghormati pengaturan "kurangi animasi".
