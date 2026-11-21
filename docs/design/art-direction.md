# Brief Redesign MirKasir — Phase 2: Art Direction

Status: **Opsi B dipilih** (15 November 2026), Mode Gudang berwarna sama dengan Kasir, palet diganti ke warna logo MIR. Menunggu persetujuan arahan lengkap di bagian 7 sebelum Phase 3.
Papan terpilih: [opsi-b.html](opsi-b.html) · gambar: [opsi-b-1.png](opsi-b-1.png), [opsi-b-2.png](opsi-b-2.png), [opsi-b-3.png](opsi-b-3.png)
Tiga opsi awal: [moodboard.html](moodboard.html)

Dokumen ini melengkapi brief redesign (5 fase) dengan referensi yang disukai pemilik dan keputusan yang sudah diambil. Fakta produk ada di [PRODUCT.md](../../PRODUCT.md); status fitur di [PRD-IMPLEMENTATION-CHECKLIST.md](../../PRD-IMPLEMENTATION-CHECKLIST.md).

## 1. Yang sudah tetap

| Hal | Keputusan |
|---|---|
| Identitas | Mengikuti toko online MIR: hijau merek `#1e513c`, emas mahkota logo, marun spanduk toko `#8a2d35`, krem, huruf Geist |
| Tema | Selalu terang. Teks isi minimal 16, target sentuh minimal 48dp (staf lanjut usia) |
| Mode | Satu aplikasi, dua mode, **warna sama** (hijau tua + emas). Pembeda: label mode yang selalu terlihat, isi beranda, dan tujuan navigasi |
| Beranda Kasir | Ada dashboard (bukan langsung layar Jual) |
| Foto produk | Foto asli dari katalog. Tanpa foto: bingkai "Foto belum tersedia", bukan ikon tiruan |
| Perangkat | HP Android (utama) dan tablet Android di meja kasir |
| Buka toko | Aplikasi wajib online saat buka toko untuk menyinkronkan semua data (lihat bagian 5) |
| Fitur di luar PRD | Boleh tampil sebagai usulan bertanda: total penjualan hari ini, ambang stok menipis, "sering dijual" |

## 2. Referensi yang disukai pemilik

Referensi menentukan **tingkat kerapian dan pola**, bukan untuk ditiru mentah.

| Referensi | Yang diambil | Yang tidak diambil |
|---|---|---|
| Majoo Lite (beranda) | Kepala berwarna berisi nama toko dan angka hari ini; kartu aksi cepat yang menumpang di kepala; navigasi bawah 5 tab berlabel | Banner promosi, saldo QRIS, warna toska Majoo |
| Point of Sale app, UI Raihan (Dribbble) | Kepala gelap dengan satu aksen terang; grid foto produk; tombol dan kolom berbentuk pil; bilah ganda "Simpan / Bayar" mengambang; kartu total besar | Navy + lime (diganti hijau tua + emas MIR); teks kecil 10–12 px |
| Mobile Inventory UX, UITOP (Dribbble) | Layar scan dengan lembar hasil; angka stok sangat besar; tiga tombol aksi bertepi garis; baris aktif disorot; satu warna kuat untuk aksi utama | Lokasi rak/gudang majemuk (tidak ada di PRD) |

Pola yang sama di ketiganya, dan menjadi syarat semua opsi: foto produk nyata, kartu putih di atas latar terang, sudut membulat, satu aksen kuat, angka besar.

## 3. Tiga opsi

Setiap opsi digambar pada tiga layar yang sama: Beranda Kasir, Jual, dan Gudang (scan dan cek barang).

### Opsi A — Hijau ramah (acuan: Majoo)
- Kepala hijau merek berisi nama toko, pengguna, pemilih mode, angka hari ini, dan status sinkron.
- Kartu putih empat aksi cepat (Jual, Scan, Pesanan, Cek stok) menumpang di kepala.
- Nota berjalan sebagai kartu marun; daftar transaksi dalam kartu putih.
- Jual: grid dua kolom berfoto, bilah keranjang mengambang dengan tombol "Bayar" emas.
- Sudut 14–22. Navigasi bawah 5 tab.
- Risiko: paling mirip aplikasi kasir umum di Indonesia, jadi paling tidak khas.

### Opsi B — Gelap + emas (acuan: UI Raihan)
- Kepala hijau sangat tua dengan emas sebagai aksen; satu tombol besar "Mulai jual".
- Empat ubin navigasi dengan angka; nota berjalan dengan tumpukan foto barang.
- Jual: foto besar, tombol + emas, lencana jumlah di foto, bilah ganda "Simpan / Bayar".
- Semua kontrol berbentuk pil; sudut kartu 22.
- Gudang: kepala cokelat tua, aksi utama oranye.
- Risiko: paling banyak bentuk pil dan elemen mengambang; grid dua kolom memuat lebih sedikit barang per layar daripada daftar.

### Opsi C — Putih bersih (acuan: UITOP)
- Latar putih, garis tipis, tanpa bayangan; logo MIR dan pemilih mode dua ruas selalu terlihat.
- Angka penjualan sangat besar, tiga angka kecil dipisah garis, tiga tombol bertepi garis.
- "Perlu dikerjakan" dengan baris aktif disorot; tombol "Jual baru" selebar layar di bawah.
- Jual: daftar berfoto kecil (lima barang per layar), ringkasan total dan tombol "Bayar" di bawah.
- Gudang: aksi utama terakota.
- Risiko: paling tenang; kalau dirasa "datar" seperti desain pertama, ini bukan pilihannya.

Opsi boleh digabung per bagian, misalnya Beranda A + Jual B + Gudang C. Yang harus sama di seluruh aplikasi: palet, huruf, bentuk tombol, dan sudut.

## 4. Catatan jujur terhadap brief §5.2

- Ketiga opsi masih menampilkan total penjualan hari ini. Itu usulan di luar PRD; bila ditolak, tempatnya diisi nama toko dan status sinkron.
- Opsi A memakai satu lingkaran dekoratif di kepala; Opsi B memakai empat ubin berangka. Keduanya mengikuti referensi dan bisa dikurangi.
- Teks di referensi Dribbble berukuran 10–12 px. Di sini semua teks isi 16 ke atas, jadi kepadatan per layar lebih rendah daripada referensi.
- Jumlah barang bisa diketik (bukan hanya tombol − dan +). Itu perbaikan dari audit Phase 1 dan berlaku di opsi mana pun.

## 5. Buka toko: sinkron wajib online

Keputusan pemilik: di awal buka toko, aplikasi harus online untuk menyinkronkan semua data.

Usulan alur (rinciannya disetujui dulu sebelum dibuat):

1. Setelah login, bila hari ini belum sinkron, tampil layar **Buka toko**.
2. Aplikasi mengambil data lengkap (`GET /sync/catalog`: produk, satuan, barcode, harga, stok; harga beli tidak dikirim) dan menampilkan progres.
3. Berhasil: masuk dashboard, kepala menampilkan "Tersinkron 08.02".
4. Gagal atau tidak ada sinyal: pesan jelas dan tombol "Coba lagi". Penjualan belum bisa dimulai.
5. Tombol "Sinkron ulang" tersedia di pengaturan.

Diputuskan 15 Nov 2026: setelah sinkron pagi, transaksi boleh offline. Nota dikirim saat pengguna menekan tombol Sinkron (`POST /sync/transactions`). Komponennya ada di [design-system.md](design-system.md) bagian 9.

## 6. Setelah opsi dipilih

1. Lengkapi Phase 2 untuk opsi itu: dashboard Gudang, mode switcher, layar Buka toko, tata letak tablet (produk kiri, keranjang kanan), tipografi, ikon, gerak.
2. Persetujuan, lalu Phase 3 (design system Flutter).

## 7. Arahan lengkap Opsi B (untuk disetujui)

### Warna

| Peran | Nilai | Dipakai untuk |
|---|---|---|
| Hijau logo | `#087b3a` (diambil dari file logo MIR) | Kepala, tombol sekunder, tab aktif, bilah ganda. Teks dan ikon di atasnya putih |
| Emas mahkota | `#eba73a` (diambil dari logo; teks di atasnya `#2a1a00`) | Aksi utama: Mulai jual, Bayar, tombol +, lencana jumlah |
| Emas muda | `#fbe9c6` (ikon `#6b4300`) | Lingkaran ikon, tombol aksi sekunder |
| Latar kerja | `#f0f5f0` | Latar di bawah kartu |
| Kartu | `#ffffff` | Semua kartu dan kolom isian |
| Teks | `#10231a`, sekunder `#55625a` | — |
| Status | hijau `#1d6a3c`, kuning tua `#8a5200`, marun `#8a2d35` | Tersedia, menipis/bon, lencana jumlah baru. Selalu bersama teks |

Emas hanya untuk aksi dan jumlah. Tidak ada gradien. Emas tidak dipakai untuk teks atau ikon di atas hijau (kontras hanya 2,6:1); di sana dipakai putih (5,4:1).

### Bentuk
- Tombol, kolom cari, chip, lencana: pil penuh.
- Kartu dan ubin: sudut 22. Foto di dalam kartu: 16. Kepala gelap: sudut bawah 30. Lembar bawah: sudut atas 24–28.
- Bayangan hanya pada elemen mengambang (bilah Simpan / Bayar).

### Tipografi (Figtree, dibundel sebagai aset; tanpa unduhan saat aplikasi jalan)

| Peran | Ukuran / tebal |
|---|---|
| Angka utama (total, stok) | 38–40 / 800 |
| Judul layar | 22–32 / 800 |
| Judul bagian | 20 / 800 |
| Nama barang, judul baris | 16–17 / 600 |
| Harga | 18 / 800 |
| Isi | 16–17 / 400 |
| Keterangan | 14–15 / 400–600 (paling kecil) |

Semua angka memakai digit sama lebar.

### Ikon
Satu keluarga ikon garis, tebal 2, ujung membulat (Material Symbols Rounded, gaya outline). Tidak mencampur ikon isi dan garis, kecuali tab aktif.

### Navigasi

| | Mode Kasir | Mode Gudang |
|---|---|---|
| Tab bawah | Beranda, Jual, Pesanan, Riwayat, Stok | Beranda, Scan, Terima, Opname, Stok |
| Aksi utama beranda | Mulai jual | Scan barang |
| Angka kepala | Penjualan hari ini (usulan) | Pembelian menunggu diterima |
| Kartu "berjalan" | Nota berjalan | Opname berjalan |

- **Pemilih mode**: pil putih di tengah kepala, selalu menampilkan nama mode. Ditekan → lembar bawah "Pindah mode". Hanya muncul bila Laravel memberi izin dua mode. Nota berjalan tidak hilang saat pindah.
- Layar penuh di atas navigasi: scan, keranjang, pembayaran, struk, opname, pengaturan.

### Tablet (lebar ≥ 840dp)
- Tab bawah menjadi rel kiri dengan label; pemilih mode di dasar rel.
- Layar Jual menjadi dua panel: grid produk tiga kolom di kiri, nota berjalan tetap terlihat di kanan dengan tombol Simpan / Bayar.
- Lembar bawah menjadi dialog di tengah, lebar maksimal 560dp.

### Gerak
- 150–250 md, kurva "emphasized" Material. Tombol mengecil 3% saat ditekan.
- Lencana jumlah dan total berganti dengan pudar-silang, bukan loncat.
- Tidak ada animasi masuk berurutan. Mengikuti pengaturan "kurangi animasi".

### Catatan jujur
- Karena warna dua mode sama, salah mode lebih mungkin terjadi. Penangkalnya hanya label mode dan isi layar; itu sebabnya label mode ada di setiap layar, termasuk layar scan.
- Kepala hijau hanya di beranda, Buka toko, dan bilah judul layar scan. Area kerja tetap terang untuk staf lanjut usia.
- "Penjualan hari ini", "1.248 barang", dan angka lain di gambar adalah contoh.
