# Catatan perubahan MIR Kasir

Ditulis untuk staf toko: apa yang berubah dan apa yang perlu dilakukan.
Versi terbaru di paling atas. Format judul versi: `## 1.2.0 — 2026-12-31` (dibaca otomatis saat rilis).

## Belum dirilis

## 1.3.0 — 2026-12-11

- **Mode latihan** (khusus owner dan admin, di Pengaturan → Latihan): coba jual dari scan sampai cetak struk tanpa mengubah stok, riwayat, atau laporan. Cocok untuk tes dan demo ke pegawai. Selama menyala ada pita oranye "MODE LATIHAN" di atas layar, dan struk dicetak dengan tanda "LATIHAN, bukan bukti pembayaran". Nota asli disimpan dulu dan kembali utuh saat mode dimatikan. Mode ini mati sendiri saat aplikasi ditutup atau keluar akun. Jangan dipakai untuk pembeli sungguhan.
- Layar Jual: pemberitahuan (nota ditahan/dilanjutkan, stok kurang) tidak lagi menutupi tombol Tahan dan Bayar.

## 1.2.0 — 2026-12-10

**Penting, sekali saja:** pasang versi ini secara manual (cukup timpa, tidak perlu hapus aplikasi lama). Mulai versi berikutnya, pembaruan cukup lewat tombol **Perbarui sekarang** di Beranda.

**Mode Kasir**
- Cetak struk ke printer thermal Bluetooth: tekan **Cetak** setelah transaksi tersimpan. Kepala struk (nama toko, alamat, telepon, catatan kaki) diambil dari Pengaturan Toko di panel admin.
- Cetak ulang struk: buka **Riwayat**, ketuk notanya, tekan **Cetak ulang struk**. Struk ditandai "SALINAN" dan tidak membuat transaksi baru.
- Jumlah barang bisa diketik: ketuk angka jumlahnya (di layar Jual, Nota, atau Scan), lalu ketik, mis. 37,5.
- **Tahan nota**: pelanggan masih memilih barang? Tekan tombol ⏸ (di samping Bayar) atau **Tahan** di layar Nota, beri nama/ciri pelanggan, lalu layani pelanggan berikutnya. Nota yang ditahan tampil di atas layar Jual; ketuk untuk melanjutkan.
- Nota tidak hilang lagi saat aplikasi tertutup atau HP mati. Nota hanya terhapus bila disimpan, dikosongkan, atau saat keluar akun.
- Jumlah tidak bisa melebihi stok. Bila server menolak karena stok kurang, barangnya ditandai merah di nota dan bisa langsung diubah jumlahnya.
- Layar Scan: daftar barang bisa digeser turun (kamera hampir penuh) atau naik (daftar penuh). Ketuk judul daftar untuk berganti ukuran.

**Lainnya**
- Pemberitahuan "Versi baru tersedia" di Beranda, dengan catatan perubahan.
- **Perbarui dari dalam aplikasi:** tekan **Perbarui sekarang**, tunggu unduhan selesai, lalu pilih **Pasang** di layar Android. Pertama kali, Android meminta izin "Izinkan dari sumber ini" (sekali saja). Data login dan nota tetap tersimpan.
- Pengaturan menampilkan versi aplikasi yang terpasang.

## 1.1.0 — 2026-12-07

**Penting, sekali saja:** hapus (uninstall) MIR Kasir versi lama, lalu pasang versi ini. Mulai versi ini
aplikasi memakai tanda tangan resmi toko, jadi pembaruan berikutnya cukup dipasang di atasnya.
Setelah dipasang ulang: masuk lagi dan pilih printer lagi di Pengaturan.

**Mode Kasir**
- Bayar tunai sekarang tersimpan ke server: nomor nota, total, dan kembalian di struk berasal dari server, dan stok langsung berkurang.
- Sinyal putus saat menyimpan: tekan Simpan lagi tanpa mengubah nota. Nota tidak akan tercatat dua kali.
- Cara bayar sementara hanya tunai. QRIS menyusul.
- Daftar Jual menampilkan stok asli bila masuk dengan kode perangkat.
- Pilihan pelanggan dan bon disembunyikan sampai diputuskan pemilik.

**Stok**
- Angka stok dimuat ulang otomatis saat tab Stok atau Beranda Gudang dibuka, dan saat aplikasi dibuka lagi.
- Layar Stok menampilkan jam data diambil, mis. "per 14.05".

**Mode Gudang**
- Cetak label barcode ke printer thermal Bluetooth 80 mm (Pengaturan → Printer → Pilih printer → Cetak uji).
- Ubah data dan harga barang dari HP (aktif setelah server dashboard diperbarui).
- Tab "Opname" diganti "Lengkapi": melengkapi barcode, foto, dan stok barang satu per satu.

**Lainnya**
- Semua data contoh dihapus: yang tampil hanya data asli dari server.

## 1.0.0

- APK uji coba sebelum Desember 2026 (tanda tangan uji coba, belum ada nomor versi yang berbeda-beda).
