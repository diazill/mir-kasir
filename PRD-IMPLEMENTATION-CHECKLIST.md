# PRD Implementation Checklist — MirKasir (Flutter)

Acuan: [docs/03-prd-kasir-mobile-flutter.md](docs/03-prd-kasir-mobile-flutter.md) (v0.1, 3 Nov 2026)
Terakhir diperbarui: 15 November 2026

**Tanda**

- `[x]` selesai dan sudah dicek
- `[~]` sebagian: tampilan ada, tetapi masih data contoh atau belum tersambung API
- `[ ]` belum dikerjakan
- 🔒 menunggu keputusan · 💡 usulan di luar PRD (belum disetujui sebagai ketentuan bisnis)

> **Kondisi saat ini:** aplikasi masih prototipe tampilan. Semua data berasal dari
> `lib/data/mock/`. Belum ada satu pun pemanggilan API Laravel, penyimpanan token,
> role/permission, kamera scanner, atau printer. Tampilan sekarang juga akan diganti
> lewat redesign (lihat bagian 9), jadi tanda `[~]` berarti "alurnya sudah terbukti
> bisa dijalankan", bukan "desainnya final".

---

## Ringkasan progres

| Bagian | Selesai | Sebagian | Belum |
|---|---|---|---|
| Mode Kasir (POS-01 s/d POS-10) | 0 | 10 | 0 |
| Mode Gudang (GDG-01 s/d GDG-05) | 0 | 3 | 2 |
| Aturan sistem PRD §2 | 1 | 1 | 2 |
| Kasus gagal PRD §5 | 0 | 1 | 4 |
| Integrasi API PRD §6 (13 endpoint) | 0 | 0 | 13 |
| Kebutuhan non-fungsional PRD §7 | 2 | 2 | 3 |
| Redesign (5 fase) | 3 | 1 | 1 |

---

## 1. Mode Kasir (PRD §4.1)

### POS-01 Login staf — `[~]`
- [x] Layar login: email/username + kata sandi, validasi di bawah field, tombol tampil/sembunyikan sandi
- [x] `POST /auth/login` (username atau email + kode perangkat), token di `flutter_secure_storage` (`lib/data/auth/`, 20 Nov 2026)
- [x] `GET /me` saat aplikasi dibuka; tanpa sinyal tetap masuk dengan sesi tersimpan
- [x] Mode menyesuaikan peran: kasir → Kasir, gudang → Gudang, owner/admin → keduanya
- [~] Penjaga route: splash mengarahkan ke login/beranda (belum ada redirect per route)
- [x] Keluar: `POST /auth/logout` + hapus token (tetap keluar walau server tak terjangkau)
- [x] Sesi yang dicabut (401) → otomatis kembali ke layar masuk dengan pemberitahuan
- [ ] **Kriteria PRD:** staf nonaktif tidak bisa masuk

### Buka toko: sinkron awal hari — `[ ]` (keputusan pemilik, di luar PRD)
- [ ] Layar "Buka toko" setelah login bila hari ini belum sinkron
- [ ] `GET /sync/catalog` lengkap dengan progres; header `X-Device-Code`
- [ ] Tanpa sinyal: pesan jelas + "Coba lagi"; penjualan belum bisa dimulai
- [ ] Status "Tersinkron HH.MM" di dashboard; "Sinkron ulang" di pengaturan
- [ ] Transaksi offline setelah sinkron pagi; tombol "Sinkron sekarang"; tanda "Belum terkirim" di riwayat dan struk
- [ ] `POST /sync/transactions`: hasil per nota (terkirim, sudah ada, ditolak)

### POS-02 Pencarian dan scan produk — `[~]`
- [x] Cari nama, merek, barcode (data contoh)
- [~] Layar scan: bingkai bidik + input barcode manual; kamera masih simulasi
- [ ] `mobile_scanner` terpasang di Android + izin kamera di `AndroidManifest`
- [~] Layar Jual memuat produk asli dari `GET /products` publik (19 Nov 2026: nama, harga, kategori, foto; `lib/data/catalog/`, `CatalogCubit`). Belum ada: stok asli, satuan karung/kg, barcode, harga grosir (semua dari `/sync/catalog` setelah login) dan cache offline (Drift)
- [ ] **Kriteria PRD:** produk ditemukan dalam hitungan detik (belum bisa diukur tanpa data asli)

### POS-03 Keranjang penjualan — `[~]`
- [x] Tambah barang, pilih satuan (karung/kg), catatan per item, hapus dengan "Batalkan"
- [x] Atur jumlah: tombol − dan +, dan angka jumlah bisa diketuk untuk diketik (layar Jual, Nota, Scan, lembar tambah barang; 10 Des 2026). Desimal mengikuti `allow_decimal_qty`
- [x] Pratinjau total berubah langsung
- [x] Nota selamat saat aplikasi ditutup atau sesi habis: disimpan di Hive (`kasir_nota`), termasuk kunci anti-dobel (10 Des 2026). Keluar akun = nota dihapus
- [x] **Tahan nota** (permintaan pemilik 10 Des 2026): kasir menahan nota pelanggan A (nama/ciri boleh kosong, otomatis "Pelanggan N"), melayani B, lalu melanjutkan A dari deretan nota ditahan di layar Jual. Nota berjalan ikut ditahan otomatis saat melanjutkan nota lain. Nama pelanggan ikut di catatan nota server
- [x] Pencegahan jumlah melebihi stok (stok `/sync/catalog`, semua satuan dihitung dalam satuan dasar; katalog publik tanpa stok tidak dibatasi). Stok di nota ikut diperbarui saat katalog dimuat ulang

### POS-04 Harga — `[~]`
- [x] Harga mengikuti satuan (pratinjau dari `/sync/catalog`: harga eceran khusus satuan, atau harga dasar × isi)
- [ ] Harga langganan sesuai pelanggan — ⏸ **ditunda pemilik** (20 Nov 2026). Tipe `langganan` sudah ada di `product_prices`, belum dipakai kasir
- [ ] Ubah harga hanya dengan izin 🔒 (PRD Q3)
- [x] **Kriteria PRD:** total final selalu dari Laravel — struk memakai `total_amount`, `paid_amount`, harga per baris dari jawaban `POST /pos/transactions` (7 Des 2026)

### POS-05 Pelanggan — `[~]`
- [x] Pilih pelanggan atau "Pelanggan umum", cari nama/nomor HP
- [~] Tambah pelanggan cepat (tersimpan lokal saja)
- [ ] `GET /customers`, `POST /customers` — 🛠 backend belum punya tabel/model pelanggan → prompt `docs/07` §1
- [ ] Pelanggan ikut `GET /sync/catalog` (untuk offline) → prompt `docs/07` §3
- [ ] Sementara (20 Nov 2026): pemilih pelanggan **disembunyikan** di alur jual, nota = "Umum"
- [ ] **Kriteria PRD:** pelanggan baru muncul di Filament dan toko online

### POS-06 Pembayaran — `[~]`
- [x] Tunai dengan hitung kembalian + numpad + nominal cepat
- [ ] ~~Transfer / QRIS manual~~ — **dihapus** (keputusan pemilik 7 Des 2026): cara bayar hanya **tunai** dan **QRIS yang dibuat aplikasi per nota** (QR dinamis). Transfer tidak dipakai
- [ ] QRIS dinamis dari aplikasi — ⏸ **nanti** (pemilik). Butuh payment gateway + endpoint backend (buat QR per nota, status lunas via webhook) → perlu prompt dashboard saat dimulai
- [x] Bayar sebagian (sisa jadi bon; hanya untuk pelanggan terdaftar)
- [x] Bon/piutang dengan konfirmasi; diblokir untuk pelanggan umum 🔒 (PRD Q4)
- [x] Tombol simpan tidak bisa ditekan dua kali
- [x] `POST /pos/transactions` dengan `Idempotency-Key` (7 Des 2026): kirim `product_unit_id`, `qty`, cara bayar, `paid_amount` (tunai), catatan; tanpa harga. Kunci sama saat simpan diulang, baru bila isi nota berubah. Pelanggan belum (ditunda)
- [x] Daftar Jual dari `/sync/catalog` setelah login dengan kode perangkat (satuan + stok asli); tanpa kode perangkat tetap katalog publik dan nota ditolak di HP dengan arahan. Scan barcode (`/barcode`) selalu bisa disimpan
- [ ] Uji di HP dengan server asli: tunai. Layar pilih cara bayar dihapus; "Lanjut ke pembayaran" langsung ke layar tunai
- [ ] **Kriteria PRD:** pembayaran dan sisa piutang tercatat di profil pelanggan
- [ ] Bon/piutang + bayar sebagian + pelunasan — ⏸ **ditunda pemilik** (20 Nov 2026). Backend hanya terima tunai (≥ total), transfer, QRIS
- [x] Opsi **Bon dan bayar sebagian disembunyikan** di alur jual selama ditunda

### POS-07 Struk — `[~]`
- [x] Kepala struk dari `GET /store` (nama toko, alamat, telepon, catatan kaki), salinan terakhir disimpan di HP (10 Des 2026)
- [x] Tampilan struk: nomor, item, total, pembayaran, kembalian/sisa
- [x] Cetak struk ESC/POS 80 mm (48 huruf) ke printer Bluetooth (10 Des 2026). **Belum diuji di printer asli** (printer belum dibeli)
- [ ] Izin Bluetooth di `AndroidManifest`
- [ ] Kirim lewat WhatsApp
- [x] Pengaturan printer: pilih printer Bluetooth yang sudah dipasangkan, diingat di HP, cetak uji

### POS-08 Riwayat transaksi — `[~]`
- [x] Daftar transaksi hari ini, cari nota/pelanggan, detail
- [x] `GET /pos/transactions`
- [x] Cetak ulang: Riwayat → detail nota (`GET /pos/transactions/{id}`) → Cetak ulang struk, bertanda "SALINAN / CETAK ULANG" (10 Des 2026)
- [x] **Kriteria PRD:** cetak ulang tidak membuat transaksi baru (hanya membaca nota)
- [ ] Ringkasan hari ini untuk Beranda (total, jumlah nota, per metode, per jam) → prompt `docs/07` §2

### POS-09 Pesanan online — `[~]`
- [x] Daftar pesanan, filter status, detail, ubah status dengan "Batalkan"
- [ ] `GET /pos/orders`, `PATCH /pos/orders/{id}/status` — 🔒 menunggu checkout toko online (PRD 02) membuat pesanan; backend belum punya model pesanan
- [ ] Konfirmasi serah terima yang tercatat di server
- [ ] **Kriteria PRD:** status terlihat oleh pelanggan dan admin

### POS-10 Cek stok — `[~]`
- [x] Cari produk, lihat stok, filter
- [ ] `GET /stock/{barcode}`
- [ ] **Kriteria PRD:** angka sama dengan Filament

---

## 2. Mode Gudang (PRD §4.2)

- [ ] **Dashboard Gudang** (belum ada; fitur gudang masih diselipkan di tab "Stok")
- [ ] **Mode switcher** untuk pengguna yang punya izin dua mode

### GDG-01 Scan dan cek barang — `[~]`
- [x] Pemindai gudang sendiri (`/gudang/scan`, mobile_scanner + ketik manual): barcode dikenal → detail barang
- [x] Halaman detail barang: foto, barcode per kemasan, stok (`/barang/:id`) — Kelola barang, `docs/06-ux-kelola-barang.md`

### GDG-02 Terima barang — `[ ]`
- [ ] Pilih pembelian dari pemasok
- [ ] Konfirmasi jumlah diterima → `POST /stock/receive`
- [ ] **Kriteria PRD:** stok bertambah dan tercatat di `inventory_movements`

### GDG-03 Koreksi stok — `[~]`
- [x] Lembar Koreksi ± (Tambah/Kurangi, per kemasan, alasan wajib, stok tidak boleh minus)
- [x] `POST /stock/adjust` dengan `Idempotency-Key`
- [x] **Kriteria PRD:** tercatat dengan pengguna dan alasan (server)

### GDG-04 Stok opname — `[~]`
- [x] Input hitung fisik, perbandingan dengan sistem, progres, konfirmasi ajukan
- [x] Hitung dalam karung + kg lepasan (lembar Isi hasil hitung di Kelola barang)
- [x] `POST /stock/opname` dengan `expected_base_qty` + `Idempotency-Key`
- [x] ~~Penyesuaian menunggu persetujuan admin~~ → keputusan pemilik 20 Nov 2026: **langsung berlaku**, alasan wajib, tercatat
- [ ] Layar opname massal lama (`/stock/opname`) masih data contoh

### GDG-05 Daftarkan barcode — `[x]`
- [x] Scan barcode baru → pilih barang + kemasan → `PUT /product-units/{id}/barcode`; bentrok → dialog pemilik
- [x] Scan dari detail barang langsung ke kemasan tertentu; ganti barcode minta konfirmasi
- [x] Tambahan: foto barang dari kamera/galeri → `POST /products/{id}/images` dengan progres

### GDG-06 Ubah data barang dan harga per satuan (permintaan pemilik, 1 Des 2026) — `[~]`
- [x] Layar Ubah barang (`/barang/:id/ubah`) dari detail barang; `GET /products/{id}/edit`
- [x] `PATCH /products/{id}` hanya kolom berubah + `expected`; 409 `DATA_SUDAH_BERUBAH` → nilai terbaru tampil, tidak dikirim ulang otomatis
- [x] Harga per satuan (eceran/grosir) → `PUT /product-units/{id}/prices`; label "harga khusus" / "dasar × isi"
- [x] Konfirmasi bila harga berubah > 30%; saklar aktif hanya owner/admin; offline → "Butuh koneksi internet…"
- [x] Saringan "Nonaktif" + kartu "N barang nonaktif perlu dicek" di Kelola barang
- [ ] Endpoint edit belum di-deploy (live masih 404) → uji di HP setelah dashboard di-deploy

---

## 3. Aturan sistem (PRD §2)

- [x] Tidak ada koneksi langsung ke database atau Supabase (belum ada jaringan sama sekali)
- [~] Perhitungan resmi di Laravel — pratinjau sudah diberi label "perkiraan", tetapi struk masih memakai hitungan lokal
- [ ] Klien tidak mengirim harga — pengiriman transaksi belum dibuat
- [ ] Harga beli tidak pernah sampai ke aplikasi — **`costPrice` masih ada di `lib/data/models/product_model.dart`** (model Hive, tidak dipakai tampilan)

## 4. Kasus gagal (PRD §5)

- [x] Stok tidak cukup (`STOK_TIDAK_CUKUP`): pesan server + barangnya ditandai merah di nota dengan stok dari server, tombol "Ubah jumlah" (10 Des 2026)
- [ ] Sinyal putus: coba ulang dengan `Idempotency-Key` yang sama + status "menunggu konfirmasi server"
- [ ] Harga berubah: tampilkan selisih sebelum cetak struk
- [~] Printer tidak terhubung: transaksi tetap tersimpan (baru berupa pesan singkat; cetak ulang belum ada)
- [x] Sesi kedaluwarsa: login ulang tanpa kehilangan nota (nota disimpan di HP; hanya keluar akun yang menghapus)

## 5. Integrasi API (PRD §6)

Kotak centang = sudah dipakai aplikasi ini. Kolom "Backend" diambil dari
`mirshop-dashboard/PRD-IMPLEMENTATION-CHECKLIST.md` (dibaca 15 Nov 2026).

| Endpoint | Aplikasi | Backend |
|---|---|---|
| `POST /login` | [ ] | Siap (Sanctum: login, profil, logout) |
| `GET /me` | [ ] | Siap |
| `GET /products` | [x] | Publik, dipakai layar Jual (stok hanya tersedia/habis) |
| `POST /pos/transactions` | [ ] | Siap, wajib `Idempotency-Key` |
| `GET /pos/transactions` | [ ] | Siap (+ detail dan batal) |
| `GET /pos/orders` | [ ] | Belum |
| `PATCH /pos/orders/{id}/status` | [ ] | Belum |
| `GET /customers` | [ ] | Belum |
| `POST /customers` | [ ] | Belum |
| `GET /stock/{barcode}` | [ ] | Siap, dibuat sebagai `GET /barcode/{barcode}` |
| `POST /stock/receive` | [ ] | Belum |
| `POST /stock/adjust` | [ ] | Belum |
| `POST /stock/opname` | [ ] | Belum |

Fakta backend yang mengikat aplikasi ini:
- Format error seragam: `{code, message, details|errors}`; `STOK_TIDAK_CUKUP` dikirim sebagai 422.
- Stok desimal dalam satuan dasar; `product_units.conversion_qty` (1 karung = N kg); `allow_decimal_qty` menentukan boleh tidaknya jumlah pecahan.
- Kirim ulang dengan `Idempotency-Key` yang sama mengembalikan nota yang sama; kunci sama dengan isi berbeda ditolak (409).

Pekerjaan pendukung:
- [ ] API client (`dio`): base URL, timeout, sisipan token, log mode debug
- [ ] Pemetaan kode error Laravel ke pesan bahasa Indonesia (format sudah diketahui, lihat di atas)
- [ ] Konfigurasi environment (dev/staging/prod) 🔒
- [ ] Model data dari JSON (`fromJson`)

## 6. Kebutuhan non-fungsional (PRD §7)

- [x] Bahasa Indonesia di seluruh tampilan
- [x] Tidak memakai `supabase_flutter`
- [~] Tombol besar, nyaman satu tangan — target sentuh sudah ≥48dp; pencarian di layar Jual masih di atas, di luar jangkauan jempol
- [~] Pesan kesalahan jelas — ada untuk validasi form dan barcode tak dikenal; belum ada untuk kesalahan server
- [ ] Alur penjualan sesedikit mungkin ketukan — penjualan tunai paling sederhana masih 7 ketukan
- [ ] Token di penyimpanan aman perangkat
- [ ] Tidak ada transaksi ganda (idempotensi)

Sudah dicek di luar PRD:
- [x] Semua 17 layar tampil tanpa meluber di HP 360dp dengan teks diperbesar 130% (widget test)
- [x] `flutter analyze` bersih; 20 widget test lulus
- [x] Aplikasi selalu terang dengan teks besar (permintaan pemilik: staf lanjut usia)

## 7. Teknologi (PRD §8)

- [x] Flutter + `go_router`
- [ ] 🔒 State management — **ditunda sampai API siap** (keputusan 15 Nov 2026). Sementara: `ChangeNotifier` di `lib/data/mock/cart_controller.dart`
- [ ] `dio` — ada di pubspec, belum dipakai
- [ ] `mobile_scanner` — ada di pubspec, belum dipakai
- [ ] `flutter_secure_storage` — belum terpasang
- [x] Printer: `blue_thermal_printer` diganti `print_bluetooth_thermal` (disetujui pemilik 1 Des 2026); perintah ESC/POS ditulis sendiri (`lib/core/printing/escpos.dart`)
- [x] Cetak label barcode dari detail barang (jumlah label 1–50; EAN-13 sebagai gambar, kode lain CODE128)
- [ ] Putuskan nasib `hive`, `hive_flutter`, `sentry_flutter`, `equatable`, `flutter_bloc` (terpasang, tidak dipakai tampilan)

## 8. Pembersihan dan rilis

- [ ] Hapus `costPrice` dari `ProductModel`
- [ ] 🔒 Nasib model Hive transaksi (`isSynced`): tergantung keputusan offline (lihat bagian 11)
- [ ] Satukan dua model produk (`Product` contoh dan `ProductModel` Hive)
- [ ] Pisahkan komponen bersama dari data contoh (`core/widgets` masih mengimpor `data/mock`)
- [ ] Hapus `hs_err_pid18272.log` dan `replay_pid18272.log` di root (log crash JVM)
- [ ] Ganti `applicationId` dari `com.example.mirkasir`
- [ ] Label aplikasi "MirKasir" (sekarang `mirkasir`), ikon, splash native
- [ ] Kunci tanda tangan Android + build rilis
- [ ] Uji di HP Android sungguhan: kamera, printer Bluetooth

## 9. Redesign (brief 15 Nov 2026)

- [x] **Phase 1 — Audit** (skor teknis 10/20, heuristik 23/40)
- [x] **Phase 2 — Art direction**: Opsi B dengan warna logo MIR (hijau `#087b3a`, emas `#eba73a`), Mode Gudang berwarna sama — `docs/design/art-direction.md`, `docs/design/opsi-b.html`
- [x] **Phase 3 — Design system**: `docs/design/design-system.md`
- [x] **Gaya Soft UI** disetujui 18 Nov 2026 (`docs/design/soft-ui.html`): kanvas `#EAF0E8`, kartu `#FBFCFA` bergaris, hijau `#0F6B3A`, emas `#EBA73A`, radius kartu 24, dock pil melayang dengan tombol tengah Jual/Scan, header hijau besar dihapus
- [~] **Phase 4 — Implementasi** bertahap:
  - [x] 1. Fondasi: token (`lib/core/design/tokens/`), tema (`mir_theme.dart`), huruf Figtree dibundel
  - [x] 2. Komponen bersama gelombang pertama (`lib/core/design/widgets/`) + galeri `/design`
  - [ ] 3. Login dan Buka toko
  - [~] 4. Pemilih mode dan navigasi per mode (jalan; izin dari Laravel belum)
  - [x] 5. Beranda Kasir (Soft UI, grafik per jam = usulan)
  - [~] 6. Alur jual: layar Jual sudah Soft UI (daftar produk, jumlah di baris); nota, pembayaran, struk masih susunan lama
  - [ ] 7. Halaman Kasir lain (pesanan, riwayat, cek stok)
  - [x] 8. Beranda Gudang (Soft UI, cincin opname = usulan)
  - [ ] 9. Alur gudang (scan, terima, koreksi, opname, barcode)
  - [ ] 10. Tablet
- [ ] **Phase 5 — Validasi**

Keputusan yang sudah diambil:
- Mode Kasir **punya dashboard** (bukan langsung ke layar Jual)
- Fitur di luar PRD **dipertahankan sebagai usulan bertanda** (lihat bagian 10)
- Satu aplikasi, satu autentikasi, satu design system, dua mode
- Identitas visual **mengikuti toko online MIR** (`mirshop_app`): hijau `#1e513c`, marun spanduk `#8a2d35`, krem, huruf Geist
- Perangkat target: HP Android dan tablet Android di meja kasir (Windows hanya untuk pengembangan)
- Fakta produk untuk desain dicatat di `PRODUCT.md`
- **Buka toko wajib online** untuk sinkron semua data (15 Nov 2026)

## 10. Usulan di luar PRD 💡

Semua butir ini ada di prototipe tetapi tidak disebut PRD. Belum menjadi ketentuan bisnis.
Kategori produk tidak masuk daftar ini: backend dan toko online sudah punya kategori.

- 💡 Kartu "Penjualan hari ini" (total, tunai, bon) di dashboard kasir — terdekat di PRD: "tutup kasir harian" (fase 5)
- 💡 Ambang "stok menipis" per produk
- 💡 Label pesanan "Diantar / Ambil di toko"
- 💡 Saklar "Cetak otomatis" setelah transaksi tersimpan
- 💡 Tombol "Muat ulang data produk"
- 💡 Nomor rekening toko di layar bayar transfer (sekarang angka contoh)

## 11. Pertanyaan terbuka (PRD §10 + temuan audit)

- [x] Sinkron awal hari: **wajib online saat buka toko** (keputusan pemilik, 15 Nov 2026)
- [x] Setelah sinkron pagi **transaksi boleh offline**, dikirim lewat tombol Sinkron (keputusan pemilik, 15 Nov 2026). Ini menggantikan larangan offline di brief redesign §9.3
- [ ] 🔒 Penyimpanan lokal untuk nota offline: Drift (usulan PRD §8) atau Hive (sudah terpasang)
- [ ] 🔒 Aturan nota offline mengikuti backend? (nomor nota dari HP `K01-YYYYMMDD-####`, tanda "Harga beda" dan "Stok minus")

- [ ] 🔒 Q1 Printer thermal: 58 mm atau 80 mm, Bluetooth atau USB, model apa
- [ ] 🔒 Q2 Sinyal di toko dan gudang stabil, atau offline perlu dimajukan
- [ ] 🔒 Q3 Kasir boleh mengubah harga? Batasnya berapa
- [ ] 🔒 Q4 Bon/piutang dipakai? Siapa yang boleh memberi bon
- [ ] 🔒 Q5 Satu HP dipakai bergantian? Perlu ganti akun cepat
- [ ] 🔒 API Laravel sudah bisa dipakai, atau perlu server tiruan dulu
- [ ] 🔒 Bentuk data izin dari `GET /me` (menentukan mode switcher dan menu)
- [x] Endpoint untuk GDG-05 (daftarkan barcode) — dibuat di mirshop-dashboard 20 Nov 2026

### REL-01 Rilis APK otomatis — `[~]` (7 Des 2026)
- [x] Versi aplikasi mulai naik: `1.1.0+2` (sebelumnya selalu `1.0.0+1`)
- [x] `CHANGELOG.md` untuk staf (bahasa sehari-hari), dibaca otomatis saat rilis
- [x] GitHub Actions `release.yml`: push tag `vX.Y.Z` → cek tag = pubspec = CHANGELOG → analyze + test → APK arm64 + HP lama bertanda tangan kunci rilis → GitHub Release (+ SHA256SUMS). Repo public: build gratis, kunci di Secrets
- [x] Pemilik mengisi 4 Secrets kunci rilis (langkah 2). Rilis pertama `v1.1.0` terbit lewat Actions (7 Des 2026)
- [ ] Dashboard: tabel `app_releases`, webhook GitHub Release, halaman "Aplikasi Kasir", `GET /app/kasir/latest` → prompt `docs/08-prompt-dashboard-rilis-aplikasi.md` (menunggu dikerjakan di dashboard)
- [x] Aplikasi: kartu "Versi X tersedia" di Beranda + catatan + tombol Unduh (arm64 / HP lama); versi terpasang di Pengaturan. Tanpa paket baru: saluran Android `mir/app` di `MainActivity.kt` (versi + buka link). Diam saat API 404
- [x] Perbarui dari dalam aplikasi (10 Des 2026): unduh APK sesuai jenis HP (arm64 / HP lama) dengan progres dan Batal, cek ukuran file, izin `REQUEST_INSTALL_PACKAGES` (sekali), lalu layar pasang Android lewat FileProvider (`cache/updates`). Android menolak APK bertanda tangan lain. Unduh lewat browser tetap ada sebagai cadangan. **Belum diuji di HP** (menunggu `GET /app/kasir/latest` di dashboard)
