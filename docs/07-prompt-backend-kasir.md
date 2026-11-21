# Prompt untuk proyek mirshop-dashboard: kebutuhan kasir

> Salin semua isi di bawah garis ini ke sesi Claude Code di `Z:\Project\Website\mirshop-dashboard`.

---

## Tujuan

Aplikasi HP MirKasir (Flutter) sedang menyelesaikan alur jual: scan → nota → bayar → struk, tersimpan lewat `POST /v1/pos/transactions`. Fitur PRD berikut **belum bisa jalan karena backend belum punya datanya**:

1. **Pelanggan** (POS-05): cari, pilih, tambah cepat dari kasir; nota boleh mencatat pelanggan. Pelanggan yang dibuat dari kasir juga muncul di Filament.
2. **Kepala struk** (POS-07): nama toko, alamat, telepon, catatan kaki.
3. **Ringkasan hari ini** untuk Beranda kasir: total, jumlah nota, per metode, per jam.
4. **Sinkron offline** ikut membawa pelanggan, dan nota offline boleh berpelanggan.

**Ditunda pemilik, JANGAN dibuat sekarang:** harga langganan per pelanggan, dan bon/piutang/bayar sebagian. Pembayaran tetap seperti sekarang (tunai ≥ total, transfer, QRIS). Rancang tabel pelanggan supaya kedua fitur itu mudah ditambah nanti (mis. kolom `price_type` dan `credit_limit` boleh disiapkan nullable), tanpa logikanya.

Tolong buatkan. **Ikuti pola yang sudah ada** (`TransactionService`, `StockService`, `SyncController`, bentuk error `{code, message, details?|errors}`, pesan bahasa Indonesia, atribut Scramble `#[Group]`, tes PHPUnit `RefreshDatabase`). **Jangan ubah perilaku endpoint yang sudah ada**: semua field baru opsional, dan nota tanpa pelanggan tetap jalan seperti sekarang.

Bila ada keputusan bisnis yang tidak jelas, pakai bawaan yang aman yang disebut di bawah, lalu tulis di ringkasan akhir.

## 1. Pelanggan

Data: `customers` (nama wajib, nomor HP opsional tapi unik bila diisi, alamat opsional, catatan opsional, `is_active`, soft delete, `created_by`). Boleh siapkan kolom nullable untuk fitur yang ditunda (`price_type`, `credit_limit`), tapi jangan dipakai di logika.
- Resource Filament: daftar, cari, ubah, nonaktifkan, dan riwayat nota pelanggan.
- Bila pelanggan toko online (PRD 02) nanti memakai tabel lain, siapkan kolom penghubung opsional; jangan dibuat sekarang bila belum jelas.

Endpoint (peran owner, admin, kasir):
- `GET /v1/customers?q=&per_page=`: cari nama atau HP. Hasil: `id, name, phone, address, is_active`.
- `POST /v1/customers`: tambah cepat dari kasir (`name` wajib, `phone` opsional). Header `Idempotency-Key` wajib, supaya kirim ulang tidak menggandakan pelanggan. HP sudah dipakai → 409 `PELANGGAN_SUDAH_ADA` dengan `details` berisi data pelanggan itu, supaya aplikasi bisa langsung memakainya.
- `GET /v1/customers/{id}`: detail + 10 nota terakhir.
- `POST /v1/pos/transactions` menerima `customer_id` opsional (pelanggan aktif). Tanpa `customer_id` = pembeli umum, perilaku lama tidak berubah. Respons nota menambahkan `customer: {id, name} | null`.

## 2. Info toko dan ringkasan hari ini

- `GET /v1/store`: `name, address, phone, receipt_footer` (mis. "Terima kasih"), `logo_url` opsional. Bisa diatur owner di Filament (halaman pengaturan toko). Dibaca kasir untuk kepala struk.
- `GET /v1/pos/summary?date=YYYY-MM-DD` (bawaan hari ini; kasir hanya miliknya sendiri, admin/owner semua, sama seperti `GET /pos/transactions`):
```json
{ "date": "2026-11-20", "count": 5, "total": 2876000,
  "by_method": { "tunai": 2124000, "transfer": 600000, "qris": 152000 },
  "cancelled_count": 0,
  "hourly": [ { "hour": 8, "total": 120000 }, { "hour": 9, "total": 300000 } ] }
```
  Nota batal tidak dihitung. `hourly` untuk grafik penjualan per jam di Beranda.

## 3. Sinkron offline

- `GET /v1/sync/catalog`: tambahkan `customers` (aktif, berubah sejak `since`; pelanggan terhapus masuk `deletions`).
- `POST /v1/sync/transactions`: setiap nota boleh membawa `customer_id` opsional. Pelanggan yang sudah nonaktif/terhapus saat sinkron **tidak membuat nota ditolak** (barang sudah keluar): simpan tanpa pelanggan dan tandai "Perlu ditinjau".
- Pelanggan baru yang dibuat offline: aplikasi mengirimnya lebih dulu lewat `POST /v1/customers` (dengan `Idempotency-Key`) saat Sinkron, lalu memakai `id` dari server. Tidak perlu endpoint sinkron pelanggan terpisah.

## Tes yang wajib ada

- Pelanggan: cari nama/HP; tambah cepat; kirim ulang dengan kunci sama tidak menggandakan; HP bentrok → 409 + details; kasir boleh, gudang → 403.
- Nota dengan `customer_id`: tercatat dan muncul di riwayat pelanggan; tanpa `customer_id` perilaku lama sama persis; pelanggan nonaktif → 422.
- Ringkasan: angka cocok dengan nota hari itu; nota batal tidak dihitung; kasir hanya melihat miliknya.
- Sinkron: pelanggan ikut catalog (`since` + deletions); nota offline berpelanggan tercatat; pelanggan terhapus → nota diterima + perlu ditinjau.
- Semua tes lama tetap lulus.

## Yang dikembalikan ke saya

1. Endpoint final (method, URL, peran) + contoh request/response sukses.
2. Semua `code` error baru per endpoint.
3. Perubahan bentuk respons endpoint lama (field tambahan).
4. Migrasi baru untuk deploy.
5. Keputusan bawaan yang kamu ambil dan hal yang menyimpang dari prompt ini.
