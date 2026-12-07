# Catatan perubahan MIR Kasir

Ditulis untuk staf toko: apa yang berubah dan apa yang perlu dilakukan.
Versi terbaru di paling atas. Format judul versi: `## 1.2.0 — 2026-12-31` (dibaca otomatis saat rilis).

## Belum dirilis

- Pemberitahuan "Versi baru tersedia" di Beranda, dengan catatan perubahan dan tombol Unduh (aktif setelah dashboard diperbarui).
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
