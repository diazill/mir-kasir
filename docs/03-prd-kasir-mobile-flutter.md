# PRD 03: Kasir Mobile dan Stok (Flutter)

**Proyek:** Sistem Mir Pakan Ternak
**Versi:** 0.1 (draf)
**Tanggal:** 3 November 2026
**Dokumen terkait:** `01-prd-admin-laravel-filament.md`, `02-prd-toko-online-nextjs.md`

---

## 1. Ringkasan

Aplikasi HP untuk staf toko. Satu aplikasi dengan dua mode sesuai peran:

- **Mode Kasir:** melayani penjualan, pembayaran, struk, dan menyiapkan pesanan online.
- **Mode Gudang:** scan barang, terima barang, koreksi dan opname stok.

**Tujuan:**

- Kasir menggantikan pencatatan manual, cepat dipakai satu tangan.
- Stok akurat karena setiap barang keluar-masuk tercatat di sistem.
- Pesanan online terlihat dan bisa diproses dari HP yang sama.

**Di luar cakupan (saat ini):** aplikasi pelanggan, akuntansi penuh, multi-cabang.

## 2. Konteks Sistem

```
Next.js (toko)  ──┐
Flutter (kasir) ──┼──► Laravel API ──► Postgres
Filament (admin) ─┘
```

Hal yang berlaku untuk aplikasi ini:

1. **Tidak ada koneksi langsung ke database atau Supabase.** Semua lewat API Laravel (lihat PRD 01).
2. **Perhitungan resmi di Laravel.** Flutter menampilkan pratinjau total agar kasir langsung melihat angka saat menambah barang, tetapi saat transaksi disimpan, Laravel menghitung ulang harga, total, dan stok. Angka di struk adalah hasil Laravel.
3. **Klien tidak menjadi sumber kebenaran harga.** Flutter mengirim ID produk, satuan, jumlah, pelanggan, dan pembayaran; bukan harga.
4. **Harga beli dan laba tidak pernah dikirim ke aplikasi ini.**

## 3. Peran

| Peran | Mode dan akses |
|---|---|
| Kasir | Mode Kasir: jual, pelanggan, pembayaran, struk, riwayat, pesanan online, cek stok. Tidak bisa ubah harga tanpa izin, tidak bisa hapus transaksi |
| Staf gudang | Mode Gudang: scan, terima barang, koreksi, opname, daftarkan barcode |
| Owner / Admin | Dapat memakai kedua mode; izin khusus (ubah harga, batal transaksi) tetap sesuai pengaturan |

Peran dan izin berasal dari Laravel; akun yang sama dengan Filament.

## 4. Fitur

### 4.1 Mode Kasir (MVP)

| ID | Fitur | Keterangan | Kriteria selesai |
|---|---|---|---|
| POS-01 | Login staf | Akun dari Laravel; menu menyesuaikan peran | Staf nonaktif tidak bisa masuk |
| POS-02 | Pencarian dan scan produk | Cari nama/merek atau scan barcode | Produk ditemukan dalam hitungan detik |
| POS-03 | Keranjang penjualan | Pilih satuan (karung/kg), atur jumlah, catatan item | Pratinjau total berubah langsung |
| POS-04 | Harga | Otomatis sesuai satuan dan pelanggan (harga langganan); ubah harga hanya dengan izin | Total final selalu dari Laravel |
| POS-05 | Pelanggan | Pilih pelanggan atau "umum"; tambah pelanggan baru cepat | Pelanggan baru tersedia juga di Filament dan toko online |
| POS-06 | Pembayaran | Tunai (hitung kembalian), transfer/QRIS manual, bayar sebagian, bon/piutang | Pembayaran dan sisa piutang tercatat di profil pelanggan |
| POS-07 | Struk | Cetak ke printer thermal Bluetooth; kirim lewat WhatsApp | Struk menampilkan nomor, item, total, pembayaran |
| POS-08 | Riwayat transaksi | Transaksi hari ini, cari, cetak ulang | Cetak ulang tidak membuat transaksi baru |
| POS-09 | Pesanan online | Daftar pesanan masuk dari toko online; ubah status menjadi `diproses` atau `siap`; konfirmasi serah terima | Status terlihat oleh pelanggan dan admin |
| POS-10 | Cek stok | Cari atau scan produk, lihat stok saat ini | Angka sama dengan Filament |

### 4.2 Mode Gudang (MVP)

| ID | Fitur | Keterangan | Kriteria selesai |
|---|---|---|---|
| GDG-01 | Scan dan cek barang | Scan barcode, lihat detail dan stok | - |
| GDG-02 | Terima barang | Pilih pembelian dari pemasok, konfirmasi jumlah diterima | Stok bertambah dan tercatat di `inventory_movements` |
| GDG-03 | Koreksi stok | Ubah stok dengan alasan wajib | Tercatat dengan pengguna dan alasan |
| GDG-04 | Stok opname | Hitung fisik per produk, bandingkan dengan sistem, ajukan penyesuaian | Penyesuaian menunggu persetujuan admin |
| GDG-05 | Daftarkan barcode | Menempelkan barcode ke produk yang belum punya | Barcode langsung dikenali di kasir dan Filament |

### 4.3 Tahap berikutnya

- **Mode offline:** transaksi disimpan lokal lalu disinkronkan saat sinyal kembali
- Cetak label barcode
- Tutup kasir harian (rekap tunai vs sistem)
- Notifikasi push untuk pesanan online baru
- Retur dari kasir (dengan izin)

## 5. Alur Utama: Penjualan

1. Kasir memindai/mencari produk dan mengatur jumlah serta satuan (pratinjau total di layar).
2. Kasir memilih pelanggan (opsional) dan metode bayar.
3. Aplikasi membuat `Idempotency-Key` unik untuk transaksi ini dan memanggil `POST /pos/transactions`.
4. Laravel menghitung harga, mengecek dan mengurangi stok, menyimpan transaksi.
5. Respons berisi total final dan data struk.
6. Aplikasi menampilkan hasil dan mencetak struk.

Kasus gagal yang harus ditangani:

| Kasus | Perilaku |
|---|---|
| Stok tidak cukup (`STOK_TIDAK_CUKUP`) | Tampilkan produk bermasalah dan stok tersedia; transaksi tidak tersimpan sampai diperbaiki |
| Sinyal putus saat kirim | Coba ulang dengan `Idempotency-Key` yang sama; tidak membuat transaksi ganda; tampilkan status "menunggu konfirmasi server" |
| Harga produk berubah sejak data dimuat | Total final dari server yang berlaku; aplikasi menampilkan selisih sebelum cetak struk |
| Printer tidak terhubung | Transaksi tetap tersimpan; struk bisa dicetak ulang dari riwayat |
| Sesi/token kedaluwarsa | Minta login ulang tanpa kehilangan keranjang yang sedang dibuat |

## 6. API yang Dipakai

| Kelompok | Endpoint |
|---|---|
| Autentikasi | `POST /login`, `GET /me` |
| Produk | `GET /products` (versi kasir: tanpa harga beli) |
| Penjualan | `POST /pos/transactions`, `GET /pos/transactions` |
| Pesanan online | `GET /pos/orders`, `PATCH /pos/orders/{id}/status` |
| Pelanggan | `GET /customers`, `POST /customers` |
| Stok | `GET /stock/{barcode}`, `POST /stock/receive`, `POST /stock/adjust`, `POST /stock/opname` |

Data produk boleh di-cache di perangkat agar pencarian cepat, tetapi cache hanya untuk tampilan; setiap transaksi tetap divalidasi server.

## 7. Kebutuhan Non-Fungsional

- **Kegunaan:** nyaman satu tangan; tombol besar; alur penjualan sesedikit mungkin ketukan; bahasa Indonesia.
- **Kinerja:** pencarian dan scan responsif; transaksi tersimpan dalam beberapa detik pada sinyal normal.
- **Keandalan:** tidak ada transaksi ganda (idempotensi); pesan kesalahan jelas.
- **Keamanan:** token disimpan di penyimpanan aman perangkat; tidak ada rahasia di dalam aplikasi; sesi dapat dicabut dari Filament.
- **Perangkat keras:** printer thermal Bluetooth (ukuran 58 mm atau 80 mm, ditentukan), kamera HP untuk scan barcode.
- **Portabilitas:** tidak memakai `supabase_flutter`; hanya berbicara dengan API Laravel.

## 8. Teknologi (usulan)

| Kebutuhan | Pilihan |
|---|---|
| Framework | Flutter |
| Permintaan jaringan | `dio` atau `http` |
| State management | Riverpod atau Bloc (pilih salah satu dan konsisten) |
| Scan barcode | `mobile_scanner` |
| Printer thermal Bluetooth | Paket ESC/POS untuk Flutter (dipilih setelah model printer pasti) |
| Penyimpanan token | `flutter_secure_storage` |
| Cache/offline (tahap lanjut) | Drift (SQLite) |

## 9. Tahapan

| Fase | Isi |
|---|---|
| 1 | Login, cari/scan produk, keranjang, pratinjau total (POS-01 sampai POS-04) |
| 2 | Pelanggan, pembayaran, simpan transaksi ke Laravel, struk (POS-05 sampai POS-08) |
| 3 | Pesanan online, cek stok (POS-09, POS-10) |
| 4 | Mode Gudang (GDG-01 sampai GDG-05) |
| 5 | Mode offline, tutup kasir, notifikasi push |

## 10. Pertanyaan Terbuka

1. Printer thermal apa yang dipakai (58 mm atau 80 mm, Bluetooth atau USB)?
2. Apakah sinyal di toko dan gudang stabil, atau mode offline perlu masuk lebih awal?
3. Apakah kasir boleh mengubah harga, dan dengan batas berapa?
4. Apakah bon/piutang dipakai, dan siapa yang boleh memberi bon?
5. Apakah satu HP dipakai bergantian oleh beberapa kasir (perlu ganti akun cepat)?
