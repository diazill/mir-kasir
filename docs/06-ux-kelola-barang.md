# UX Kelola barang (Mode Gudang)

Status: disetujui pemilik (rancangan `docs/design/kelola-barang.html`, 20 Nov 2026). Keputusan UX di bawah diserahkan pemilik ke pengembang.
Dasar: skill ui-ux-pro-max (aturan sentuh 48dp, warna bukan satu-satunya penanda, umpan balik haptik hanya untuk konfirmasi, label selalu terlihat, *empty state* dengan solusi, progres unggah, `ListView.builder`), ditambah brief: staf lanjut usia, toko terang, satu tangan.

## 1. Tempat menu
- Tab paling kanan di Mode Gudang berganti dari **Stok** menjadi **Barang**, yang membuka layar Kelola barang. Mode Kasir tetap memakai layar Cek stok lama.
- Tombol tengah **Scan** di Mode Gudang membuka pemindai gudang. Hasilnya diarahkan ke detail barang atau ke lembar pasang barcode.
- Detail barang punya rute sendiri, `/barang/:id`, sehingga tombol kembali bisa ditebak dan posisi gulir di daftar tetap.

## 2. Daftar barang
- Kartu ringkasan berisi angka **tanpa barcode / tanpa foto / stok kosong**. Mengetuk angka langsung menyaring daftar (jalan pintas dari kartu ringkasan).
- Saringan bawaan: **Belum lengkap**. Barang belum lengkap diurutkan dulu, lalu menurut nama.
- Status tiap barang memakai **ikon + teks** ("✕ Barcode", "✓ Foto"), bukan hanya warna.
- Kerangka (skeleton) saat memuat, tarik ke bawah untuk muat ulang. Setelah barang diubah, daftar diperbarui di HP tanpa memuat ulang semuanya.
- Kalau **perangkat belum terdaftar** (`PERANGKAT_TIDAK_DIKENAL`), muncul penjelasan dan tombol **Masuk ulang dengan kode perangkat**. Daftar tidak dibiarkan kosong tanpa alasan.

## 3. Scan
- Kamera berhenti sejenak setelah satu barcode terbaca (tidak terbaca dua kali). Ada haptik singkat sebagai konfirmasi.
- Selalu ada **Ketik barcode** sebagai pengganti kamera, untuk label rusak, cahaya kurang, atau perangkat tanpa kamera (Windows).
- Barcode **sudah terdaftar** → langsung buka detail barangnya, dengan pesan "Barcode milik … (Karung)".
- Barcode **baru** → lembar pasang:
  - Cari barang; barang yang belum punya barcode tampil dulu.
  - Pilih kemasan. Kalau barang hanya punya satu kemasan, kemasan itu otomatis terpilih. Kemasan yang belum punya barcode diutamakan.
  - Tombol "Pasang ke {kemasan}".
- Scan dari detail barang (tombol **Scan** di baris kemasan) langsung memasang barcode ke kemasan itu, tanpa memilih barang lagi.
- Bentrok (`BARCODE_SUDAH_DIPAKAI`) → dialog berisi nama barang pemiliknya, dengan pilihan **Buka barang itu** atau **Tutup**. Tidak ada penimpaan diam-diam.
- Mengganti barcode yang sudah ada meminta konfirmasi dulu, karena kasir yang memakai barcode lama akan gagal scan.

## 4. Isi hasil hitung (opname)
- Satu baris penghitung per kemasan: kemasan besar dulu (Karung 50 kg), lalu satuan dasar (kg lepasan). Aplikasi yang menjumlah ke satuan dasar. Barang dengan satu satuan cukup satu baris.
- Penghitung: tombol − / + (48dp), dan angkanya bisa **diketuk untuk mengetik**, karena menghitung 120 bungkus dengan tombol + terlalu lama. Pecahan hanya untuk satuan yang mengizinkan.
- Ringkasan langsung terlihat: stok di sistem → hasil hitung → selisih (+/−).
- Alasan wajib dipilih. Bawaan: **Stok awal** bila stok 0, **Salah hitung** bila sudah ada stok. "Lainnya" wajib disertai catatan.
- `expected_base_qty` = stok yang terlihat saat lembar dibuka, supaya penjualan di antaranya tidak terhapus.
- Kunci idempotensi dibuat saat lembar dibuka dan dipakai ulang saat **Coba lagi**.
- Mengosongkan stok (hasil 0 dari stok > 0) meminta konfirmasi. Selain itu tidak ada dialog tambahan: perubahan tercatat dan bisa dikoreksi.
- Tutup lembar setelah ada isian → tanya "Buang hitungan?".

## 5. Koreksi ±
- Pilihan besar **Tambah / Kurangi** di atas, jumlah dengan penghitung, dan pilihan kemasan.
- Alasan menyesuaikan arah: kurangi → Rusak, Hilang, Susut, Kedaluwarsa, Salah hitung, Lainnya; tambah → Salah hitung, Lainnya.
- Hasil langsung terlihat ("stok jadi 112,5 kg"). `STOK_TIDAK_CUKUP` tampil di dekat tombol Simpan.

## 6. Foto
- Pilihan **Ambil foto** (kamera) atau **Galeri**. Di Windows hanya galeri.
- Foto diperkecil ke 1200 px dengan kualitas 82, lalu **pratinjau** dengan pilihan Ulangi atau Pakai foto ini, lalu unggah dengan **progres %**. Foto pertama otomatis jadi foto utama.
- Gagal unggah → pesan beserta **Coba lagi** tanpa mengambil foto ulang.

## 7. Umpan balik
- Sukses: SnackBar singkat ("Stok Pakan Ayam jadi 162,5 kg", "Barcode terpasang ke Karung"), haptik ringan.
- Gagal: pesan dari server ditampilkan apa adanya, dekat tombol, dengan jalan keluar (Coba lagi).
- Semua tombol aksi berubah jadi *loading* dan tidak bisa ditekan dua kali.

## 8. Lengkapi beruntun (20 Nov 2026)
- Tombol emas **Mulai lengkapi (N)** di kartu ringkasan. N dan urutannya mengikuti daftar yang sedang terlihat (saringan + pencarian).
- Barang dibuka satu per satu. Bagian yang **belum lengkap tampil di atas**, dengan penanda "Yang kurang: …".
- Begitu barcode, foto, dan stok terisi: haptik + pesan "Lengkap!", lalu **lanjut sendiri** setelah 0,9 detik (langsung bila "kurangi animasi" aktif).
- Bilah bawah memakai satu tombol saja: belum lengkap → **Lewati** (garis); sudah lengkap → **Berikutnya** (emas). Bilah ini ada di `bottomNavigationBar`, jadi notifikasi muncul di atasnya dan tidak menutupi tombol.
- Akhir putaran: ringkasan berapa yang lengkap dan berapa yang kurang, tombol **Lanjutkan yang kurang (N)**, dan **Kembali ke daftar**.
- Berikutnya: barcode toko + cetak label untuk barang tanpa barcode pabrik (keputusan pemilik).

## 9. Barcode toko (20 Nov 2026)
- Untuk kemasan tanpa barcode pabrik (keputusan pemilik): tombol **Buat kode toko** di bawah tombol Scan.
- Format **EAN-13 awalan `20`** + id satuan (10 digit) + digit periksa (`lib/core/utils/ean13.dart`). Awalan 20–29 disediakan GS1 untuk kode internal toko, jadi tidak pernah bentrok dengan barcode pabrik. Kode unik karena id satuan unik, dan server tetap memeriksa.
- Kodenya dibuat di HP dan disimpan lewat endpoint pasang barcode yang sama, tanpa perubahan backend.
- **Pratinjau label**: nama barang, kemasan, dan gambar barcode (dengan tepi putih untuk pemindai), plus tombol salin kode. Penanda "Kode toko" berbeda dengan "Ada" (pabrik).
- **Cetak label menyusul** setelah model printer diketahui.
