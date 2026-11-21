# Design System MirKasir — Phase 3

Status: **menunggu persetujuan** sebelum Phase 4 (implementasi) · 15 November 2026
Arah visual: Opsi B dengan warna logo MIR — lihat [art-direction.md](art-direction.md) dan [opsi-b.html](opsi-b.html).

Satu design system untuk seluruh aplikasi. Mode Kasir dan Mode Gudang memakai token dan komponen yang sama.

---

## 1. Arsitektur token (tiga lapis)

```
Primitif   nilai mentah             MirPalette.green600, MirSpace.s16
   ↓
Semantik   peran                    ColorScheme.primary, MirColors.action, MirStatus.warning
   ↓
Komponen   tema dan widget bersama  FilledButtonTheme, MirPrimaryButton, MirProductCard
```

Aturan: layar hanya memakai lapis semantik dan komponen. Nilai hex, angka jarak, dan `fontSize` mentah tidak boleh muncul di `lib/features/**`.

### Struktur berkas (usulan)

```
lib/core/design/
  tokens/
    mir_palette.dart      primitif warna
    mir_space.dart        jarak, ukuran sentuh, ukuran ikon
    mir_radius.dart       sudut
    mir_motion.dart       durasi dan kurva
    mir_type.dart         skala tipografi
  theme/
    mir_colors.dart       ThemeExtension: action, status, surface kerja
    mir_theme.dart        ThemeData + tema komponen Material
  widgets/                komponen bersama (bagian 7)
assets/fonts/Figtree-*.ttf  huruf dibundel (5 ketebalan)
```

Yang digantikan: `lib/core/theme/app_colors.dart`, `app_theme.dart`, `lib/core/widgets/bento.dart`, `app_widgets.dart`. Berkas lama dihapus setelah layar terakhir pindah.

---

## 2. Warna

### 2.1 Primitif

| Token | Nilai | Asal |
|---|---|---|
| `green600` | `#087B3A` | Hijau logo MIR |
| `green700` | `#066530` | Hijau saat ditekan |
| `green50` | `#EEF7F0` | Sorot pilihan |
| `gold500` | `#EBA73A` | Emas mahkota logo |
| `gold600` | `#D4932B` | Emas saat ditekan |
| `gold100` | `#FBE9C6` | Emas muda |
| `gold900` | `#2A1A00` | Teks di atas emas |
| `gold800` | `#6B4300` | Ikon di atas emas muda |
| `ink900` | `#10231A` | Teks utama |
| `ink600` | `#55625A` | Teks sekunder |
| `ink300` | `#C6CDC4` | Garis kuat, pegangan lembar |
| `line` | `#E1E6DC` | Garis pemisah |
| `canvas` | `#F0F5F0` | Latar kerja |
| `white` | `#FFFFFF` | Kartu |
| `okText` `#1D6A3C` · `okBg` `#E3F3E8` | | Berhasil, tersedia |
| `warnText` `#8A5200` · `warnBg` `#FDEFD3` | | Menipis, bon, belum terkirim |
| `dangerText` `#9B1C1C` · `dangerBg` `#FBE4E2` | | Habis, gagal |
| `infoText` `#1F4F7A` · `infoBg` `#E4EEF7` | | Pesanan baru |
| `maroon` | `#8A2D35` | Lencana jumlah di navigasi |

### 2.2 Semantik

| Peran | Token | Nilai | Pemakaian |
|---|---|---|---|
| `primary` | green600 | | Kepala, tab aktif, tombol sekunder, rel tablet |
| `onPrimary` | white | | Teks dan ikon di atas hijau |
| `action` | gold500 | | Satu aksi utama per layar, tombol +, lencana jumlah |
| `onAction` | gold900 | | Teks di atas emas |
| `actionSoft` / `onActionSoft` | gold100 / gold800 | | Lingkaran ikon, tombol aksi kecil |
| `surface` | white | | Kartu, kolom isian, lembar |
| `background` | canvas | | Latar di bawah kartu |
| `onSurface` | ink900 | | Teks utama |
| `onSurfaceVariant` | ink600 | | Teks sekunder |
| `outlineVariant` | line | | Garis pemisah |
| `error` | dangerText | | Kesalahan |

### 2.3 Kontras yang sudah dihitung

| Pasangan | Rasio | Catatan |
|---|---|---|
| Teks utama di atas putih | 16:1 | |
| Teks sekunder di atas putih / latar kerja | 6,4:1 / 5,9:1 | |
| Putih di atas hijau | 5,4:1 | Lolos AA; teks di kepala minimal 14 tebal 600 |
| Teks di atas emas | 8,1:1 | |
| Teks status (hijau, kuning tua) di atas putih | 6,4–6,5:1 | |
| Emas di atas hijau | 2,6:1 | **Dilarang** untuk teks dan ikon |

Aturan pemakaian warna:
- Emas hanya untuk aksi dan jumlah. Maksimal satu tombol emas utama per layar.
- Status selalu warna + ikon atau teks, tidak warna saja.
- Tanpa gradien. Tanpa tema gelap.

---

## 3. Tipografi

Huruf: **Figtree** (dipilih 18 Nov 2026 dari perbandingan `font.html`), dibundel sebagai aset (tanpa unduhan saat aplikasi berjalan). Cadangan: Roboto.
Semua angka memakai digit sama lebar (`FontFeature.tabularFigures`).

| Token | Ukuran / tebal / tinggi baris | Peran Material | Dipakai untuk |
|---|---|---|---|
| `numberXL` | 40 / 800 / 1.0 | displaySmall | Total besar, stok di lembar scan |
| `display` | 36 / 800 / 1.05 | — | Total penjualan di Beranda, cincin opname, logo "MIR" |
| `numberL` | 28 / 800 / 1.0 | headlineMedium | Angka di ubin, total nota |
| `numberM` | 24 / 800 / 1.05 | — | Total di bilah Bayar, nilai kartu statistik |
| `screenTitle` | 26 / 800 / 1.15 | headlineLarge | Kepala layar ("Halo, Staf Toko", "Jual", "Buka toko") |
| `headline` | 24 / 800 / 1.2 | headlineSmall | Judul penting bukan angka ("Transaksi tersimpan") |
| `title` | 22 / 800 / 1.2 | titleLarge | Judul layar, judul lembar |
| `section` | 20 / 800 / 1.2 | titleMedium | Judul bagian |
| `item` | 17 / 600 / 1.3 | titleSmall | Nama barang, judul baris |
| `price` | 18 / 800 / 1.2 | — | Harga |
| `body` | 16 / 400 / 1.45 | bodyLarge | Isi |
| `bodyStrong` | 16 / 700 / 1.45 | — | Label tombol sekunder, nilai |
| `caption` | 14 / 500 / 1.4 | bodySmall | Keterangan (ukuran terkecil) |
| `nav` | 13 / 600 (aktif 800) | labelSmall | Label kecil non-isi |
| `badge` | 11 / 800 / 1.0 | — | Angka 1–2 digit di lencana merah saja |
| `button` | 17 / 800 | labelLarge | Tombol |
| `buttonXL` | 20 / 800 | — | "Mulai jual", "Scan barang" |

Aturan:
- Tidak ada teks isi di bawah 14. Layar harus tetap utuh saat teks sistem diperbesar 130%.
- **Layar dan widget tidak menulis `fontSize:` sendiri** (19 Nov 2026: 0 tempat di luar token). Pakai token; `copyWith` hanya untuk warna, ketebalan, atau jarak huruf. Butuh ukuran baru → tambah token di `mir_type.dart` dan tabel ini.
- Skala sengaja lebih besar dari skala aplikasi umum (12/14/16/20/24/32) karena pengguna termasuk staf lanjut usia.

---

## 4. Jarak, ukuran, sudut, elevasi

**Jarak** (kelipatan 4): `s4 s8 s12 s16 s20 s24 s32`. Tepi layar 16. Jarak antar kartu 12.

**Ukuran sentuh**

| Token | Nilai |
|---|---|
| `tapMin` | 48 |
| `buttonH` | 56 |
| `buttonXLH` | 64 |
| `fieldH` | 52 |
| `chipH` | 40 |
| `navH` | 80 |
| `iconBtn` | 48 (lingkaran) |

**Ikon**: `iconS` 20 · `iconM` 24 · `iconL` 28. Satu keluarga: Material Symbols Rounded, gaya garis, tebal 2.

**Sudut** (sengaja bertingkat, tidak satu nilai untuk semua)

| Token | Nilai | Dipakai untuk |
|---|---|---|
| `pill` | 999 | Tombol, kolom cari, chip, lencana, bilah ganda |
| `card` | 22 | Kartu, ubin |
| `media` | 16 | Foto di dalam kartu |
| `thumb` | 14 | Foto kecil di daftar |
| `sheet` | 28 (atas) | Lembar bawah, dialog |
| `head` | 30 (bawah) | Kepala hijau |

**Elevasi**

| Tingkat | Nilai | Dipakai untuk |
|---|---|---|
| 0 | tanpa bayangan | Kartu di atas latar kerja (pemisah = beda warna) |
| 1 | `0 16 26 -12 rgba(0,0,0,.35)` | Bilah ganda Simpan / Bayar saja |
| 2 | scrim `rgba(8,30,18,.6)` | Di belakang lembar dan dialog |

---

## 5. Gerak

| Token | Nilai | Dipakai untuk |
|---|---|---|
| `fast` | 120 md | Umpan balik tekan (skala 0,97) |
| `base` | 200 md | Pergantian status, pudar-silang angka |
| `sheet` | 250 md | Lembar naik, pindah mode |
| Kurva | `Cubic(0.2, 0, 0, 1)` | Semua transisi |

Tidak ada animasi masuk berurutan. Bila "kurangi animasi" aktif: semua jadi pergantian langsung.

---

## 6. Status setiap komponen interaktif

| Status | Tampilan |
|---|---|
| Normal | Sesuai spesifikasi |
| Ditekan | Lapisan gelap 10% + skala 0,97 |
| Fokus | Garis 2,5 hijau, jarak 2 |
| Nonaktif | Latar `line`, teks `ink600`, tanpa aksi |
| Memuat | Label diganti indikator putar, ukuran tetap, tidak bisa ditekan |
| Salah | Garis dan teks `dangerText`, pesan di bawah komponen |

---

## 7. Komponen bersama

Kolom "Asal": **baru**, **angkat** (sekarang privat atau ganda di kode, dijadikan satu), **ada** (tinggal ganti kulit).

### Aksi

| Komponen | Spesifikasi | Asal |
|---|---|---|
| `MirPrimaryButton` | Emas, pil, tinggi 56, teks `button`; varian `xl` tinggi 64 dengan lingkaran panah | ada |
| `MirSecondaryButton` | Hijau, teks putih, pil, tinggi 52 | ada |
| `MirGhostButton` | Putih, teks hijau, pil; untuk "Simpan" di bilah ganda | baru |
| `MirIconButton` | Lingkaran 48; varian putih, hijau, bergaris (di kepala) | ada |
| `MirDualBar` | Kapsul hijau tinggi 72, isi dua tombol (rasio 1 : 1,7), elevasi 1 | baru |

### Isian

| Komponen | Spesifikasi | Asal |
|---|---|---|
| `MirTextField` | Putih, sudut 16, tinggi 52, label di atas, pesan salah di bawah | ada |
| `MirSearchBar` | Pil putih tinggi 52, ikon cari; slot kanan untuk filter dan scan | ada |
| `MirQtyField` | Tombol − dan + (48) **dan jumlah bisa diketik**; menghormati `allow_decimal_qty` | angkat |
| `MirUnitSelector` | Segmen pil: kg, karung, bungkus; menampilkan harga per satuan | angkat (2 versi) |
| `MirNumpad` | Tombol 3×4, tinggi 64, sudut `card` | angkat |

### Tampilan data

| Komponen | Spesifikasi | Asal |
|---|---|---|
| `MirPrice` | `Rp` + angka, digit sama lebar; ukuran `price`, `numberL`, `numberXL` | baru |
| `MirProductCard` | Kartu 22: foto 16 (rasio 1,4), nama satu baris, harga, tombol + emas 44, lencana jumlah di sudut foto | angkat |
| `MirProductRow` | Baris: foto 52–64, nama, satuan × harga, subtotal; dipakai di nota, stok, hasil cari | angkat |
| `MirProductImage` | Foto dari URL; tanpa foto: latar `canvas` + ikon + "Foto belum ada" | angkat |
| `MirStatTile` | Ubin 22: lingkaran ikon emas muda, angka `numberL` atau panah, label | baru |
| `MirRunningCard` | Kartu "berjalan": tumpukan foto atau cincin progres, dua baris teks, tombol pil hijau | baru |
| `MirTransactionRow` | Waktu, pelanggan, nomor nota, cara bayar, total, lencana status | angkat |
| `MirSummary` | Daftar baris nota + total + bayar + kembalian atau sisa | angkat |

### Status

| Komponen | Spesifikasi | Asal |
|---|---|---|
| `MirStatusBadge` | Pil kecil: ikon + teks; nada ok, warn, danger, info, netral | ada |
| `MirStockStatus` | Tersedia / Sisa N / Habis, selalu dengan angka dan satuan | angkat (2 versi) |
| `MirSyncChip` | "Tersinkron 08.02" (titik hijau) · "3 nota belum terkirim" (kuning) · "Tanpa sinyal" (abu) | baru |
| `MirEmptyState` | Ikon, judul, satu kalimat, satu tombol | ada |
| `MirErrorState` | Sama dengan kosong + "Coba lagi"; menampilkan pesan dari `{code, message}` | baru |
| `MirSkeleton` | Balok abu berdenyut untuk kartu produk dan baris | baru |
| `MirSnackbar` | Mengambang, sudut 16, maksimal satu aksi | ada |

### Kerangka

| Komponen | Spesifikasi | Asal |
|---|---|---|
| `MirHeroHeader` | Kepala hijau sudut bawah 30: tombol menu, pemilih mode, avatar, judul kecil, angka besar, chip, tombol XL | baru |
| `MirAppBar` | Bilah judul layar dalam: kembali, judul `title`, pil mode | baru |
| `MirModeSwitch` | Pil putih bertuliskan nama mode; membuka `MirModeSheet`. Tidak dirender bila izin hanya satu mode | baru |
| `MirBottomNav` | 5 tujuan, ikon + label, indikator pil hijau, lencana marun | ada |
| `MirNavRail` | Versi tablet: rel hijau 104, item aktif emas, pemilih mode di dasar | baru |
| `MirSheet` | Lembar bawah sudut 28 dengan pegangan; di tablet menjadi dialog lebar maks. 560 | angkat |
| `MirConfirmDialog` | Judul, satu kalimat akibat, Batal + aksi; aksi merusak berwarna `dangerText` | angkat (4 salinan) |
| `MirScannerOverlay` | Bingkai sudut emas, pil status di atas, tombol senter | angkat |
| `MirCustomerSelector` | Baris pelanggan + lembar pilih, cari, tambah cepat | angkat (2 versi) |
| `MirPaymentMethodSelector` | Empat pilihan: Tunai, QRIS, Transfer, Bon; yang dipilih bergaris hijau + centang | angkat |

---

## 8. Khusus mode

Komponen sama, isi berbeda. Tidak ada widget khusus Kasir atau Gudang di lapis design system.

| | Mode Kasir | Mode Gudang |
|---|---|---|
| `MirHeroHeader` | "Penjualan hari ini" (usulan) · tombol "Mulai jual" | "Menunggu diterima" · tombol "Scan barang" |
| `MirStatTile` ×4 | Pesanan baru, Nota hari ini, Cek stok, Pelanggan | Terima barang, Stok opname, Koreksi stok, Daftar barcode |
| `MirRunningCard` | Nota berjalan | Opname berjalan |
| `MirBottomNav` | Beranda, Jual, Pesanan, Riwayat, Stok | Beranda, Scan, Terima, Opname, Stok |

Label mode tampil di setiap layar (`MirHeroHeader` atau `MirAppBar`), karena kedua mode berwarna sama.

---

## 9. Offline dan sinkron

Keputusan pemilik (15 Nov 2026): sinkron wajib online saat buka toko; setelah itu transaksi boleh offline; ada tombol Sinkron untuk dipakai kapan saja.

| Kebutuhan | Komponen |
|---|---|
| Layar Buka toko | `MirHeroHeader` (tanpa aksi) + kartu progres + langkah (selesai, berjalan, menunggu) + `MirErrorState` bila gagal |
| Status di beranda | `MirSyncChip` di kepala; ditekan → lembar Sinkron |
| Tombol Sinkron | `MirSecondaryButton` "Sinkron sekarang" di lembar Sinkron dan di Pengaturan |
| Nota offline | `MirStatusBadge` nada warn "Belum terkirim" di riwayat dan struk |
| Hasil sinkron | Per nota: Terkirim, Sudah ada, Ditolak (dengan alasan dari server) |

Yang masih perlu dirancang di Phase 4 bersama backend: nomor nota dari HP, tanda "Harga beda" dan "Stok minus", dan penyimpanan lokal (PRD §8 menyebut Drift; proyek ini masih punya Hive).

---

## 10. Adaptif

| Lebar | Navigasi | Layar Jual | Lembar |
|---|---|---|---|
| < 600dp (HP) | `MirBottomNav` | Grid 2 kolom + `MirDualBar` mengambang | Lembar bawah |
| 600–839dp | `MirBottomNav` | Grid 3 kolom | Lembar bawah |
| ≥ 840dp (tablet) | `MirNavRail` | Grid 3 kolom + panel nota 380dp tetap di kanan | Dialog 560dp |

---

## 11. Yang perlu disetujui sebelum Phase 4

1. Menambah berkas huruf Figtree ke `assets/fonts/` (lisensi OFL, tanpa package baru).
2. Mengganti tema dan komponen lama (`app_theme.dart`, `bento.dart`, `app_widgets.dart`) dengan struktur di bagian 1.
3. Urutan implementasi mengikuti brief: fondasi token dan tema → komponen bersama → login dan Buka toko → pemilih mode → Beranda Kasir → alur jual → halaman Kasir lain → Beranda Gudang → alur gudang → tablet.
