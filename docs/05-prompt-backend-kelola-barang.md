# Prompt untuk proyek mirshop-dashboard: API kelola barang

> Salin semua isi di bawah garis ini ke sesi Claude Code di `Z:\Project\Website\mirshop-dashboard`.

---

## Tujuan

Aplikasi HP MirKasir (Flutter) akan punya fitur **Kelola barang** untuk staf gudang:
1. Scan barcode kemasan, lalu pasang barcode itu ke satuan produk yang sudah ada.
2. Isi atau koreksi stok. Saat ini semua stok produk masih 0 karena belum pernah diisi.
3. Ambil foto produk dengan kamera HP untuk produk yang belum punya foto.

Semua proses ini **online** (langsung ke server, tidak lewat jalur sinkron offline). Aplikasi HP hanya bicara dengan API Laravel ini, tidak pernah langsung ke database.

Tolong buatkan endpoint API-nya. **Ikuti pola yang sudah ada di proyek ini** dan jangan mengubah perilaku endpoint yang sudah ada.

## Aturan umum

- Semua endpoint ada di `routes/api.php` dalam grup `v1` → `auth:sanctum` + `active`. Peran yang boleh: **`owner`, `admin`, `gudang`** (kasir tidak). Pakai middleware `role:` yang sudah ada.
- **Jangan** pakai middleware `device`; ini endpoint online biasa, seperti `/pos/transactions`.
- Semua perubahan stok **wajib lewat `App\Services\StockService`** (jangan ubah `current_stock` langsung).
- Bentuk error sama dengan yang sudah ada: `{code, message, details?}` atau `{code, message, errors}` untuk validasi (lihat `bootstrap/app.php` dan `BusinessException`). Semua pesan dalam bahasa Indonesia, singkat, dan bisa dibaca staf.
- Tambahkan atribut Scramble `#[Group(...)]` seperti controller lain, misalnya grup `'Gudang'`.
- Tes: PHPUnit feature test dengan `RefreshDatabase`, gaya sama seperti `tests/Feature/OfflineSyncTest.php` dan `StockServiceTest.php`.
- Setelah selesai, perbarui `PRD-IMPLEMENTATION-CHECKLIST.md`: GDG-05 (daftarkan barcode), `POST /stock/adjust`, `POST /stock/opname`, dan upload foto produk.

## Endpoint yang dibuat

### 1. Pasang / hapus barcode satuan produk

`PUT /v1/product-units/{productUnit}/barcode`

Isi request:
```json
{ "barcode": "8991001000011" }
```
- `barcode`: string atau `null` (null = lepas barcode). Di-*trim*, panjang 4–64, hanya huruf, angka, `-`, dan `.`.
- Barcode harus **unik di semua `product_units`** (kolom `barcode` sudah unique), kecuali milik satuan ini sendiri.
- Tolak bila produknya sudah dihapus (soft delete).

Hasil 200: **bentuk `data` sama persis dengan `GET /v1/barcode/{barcode}`** di `BarcodeController` (ekstrak ke method atau resource bersama supaya tidak duplikat). Bila barcode di-null-kan, kembalikan data satuan dengan `barcode: null`, dan tambahkan field `barcode` ke payload itu.

Error:
- 409 `BARCODE_SUDAH_DIPAKAI`: "Barcode 899… sudah dipakai {judul produk} ({satuan})." dengan `details: {product_id, product_unit_id, title, unit_name}`, supaya aplikasi bisa menampilkan barangnya.
- 422 `VALIDASI_GAGAL` untuk format salah.
- 422 `PRODUK_DIHAPUS` bila produknya sudah dihapus.

Audit: tambahkan kolom nullable `barcode_updated_by` (FK users) dan `barcode_updated_at` di `product_units` lewat migrasi baru, lalu isi setiap kali barcode berubah. Tampilkan juga di tabel atau form satuan di Filament bila mudah.

### 2. Isi stok hasil hitung (dipakai untuk stok awal)

`POST /v1/stock/opname`

Header wajib: `Idempotency-Key: <uuid>`

Isi request:
```json
{
  "product_id": 12,
  "counted_base_qty": "37",
  "expected_base_qty": "0",
  "reason": "stok_awal",
  "notes": "Hitung rak depan"
}
```
- Memanggil `StockService::opname(...)` dengan `expectedBaseQty` = stok yang dilihat staf saat mulai menghitung. Jadi kalau ada penjualan di antaranya, penjualan itu tidak terhapus.
- `reason` **wajib**, nilainya dari `App\Enums\AdjustmentReason` (mis. `stok_awal`, `salah_hitung`). Saat ini `opname()` belum menerima alasan. Tambahkan parameter opsional `?AdjustmentReason $reason = null` di akhir signature (pemanggil lama tetap jalan), lalu simpan ke kolom alasan mutasi seperti pada `adjust()`.
- `notes` wajib bila `reason = lainnya`.
- **Keputusan pemilik: hasil langsung berlaku** (tidak menunggu persetujuan admin), tapi selalu tercatat siapa, kapan, dan alasannya di mutasi stok.
- Jumlah mengikuti aturan satuan dasar (`allow_decimal_qty`); hasil hitung tidak boleh negatif.

### 3. Koreksi stok (+/−)

`POST /v1/stock/adjust`

Header wajib: `Idempotency-Key: <uuid>`

Isi request:
```json
{ "product_id": 12, "product_unit_id": 30, "qty": "-2", "reason": "rusak", "notes": null }
```
- Memanggil `StockService::adjust(...)`. `qty` bertanda (positif menambah, negatif mengurangi) dalam satuan `product_unit_id`. Bila `product_unit_id` kosong, pakai satuan dasar.
- `allowNegative` **selalu false** dari endpoint ini.

Hasil 200 untuk endpoint 2 dan 3:
```json
{
  "replayed": false,
  "data": {
    "product_id": 12,
    "current_stock": "37.000",
    "base_unit_name": "Pcs",
    "movement": { "id": 501, "type": "OPNAME", "reason": "stok_awal", "qty_change": "37.000", "stock_after": "37.000", "created_at": "2026-11-20T09:15:00+07:00" }
  }
}
```

Idempotensi untuk endpoint 2 dan 3, mengikuti pola `idempotency_key` + `request_hash` di transaksi POS:
- Simpan kunci di `inventory_movements` lewat migrasi baru: `idempotency_key`, `request_hash`, unique `(user_id, idempotency_key)`.
- Kunci dan isi yang sama dikirim ulang → kembalikan hasil asli dengan `replayed: true`, **tanpa** mengubah stok lagi. Ini penting karena sinyal di gudang bisa putus.
- Kunci sama tapi isi berbeda → 409 `IDEMPOTENCY_CONFLICT` (pakai exception yang sudah ada).

Error: 422 `STOK_TIDAK_CUKUP` (pakai yang sudah ada), 422 `JUMLAH_TIDAK_VALID` (dari `InvalidStockQuantityException`), 404 bila produk tidak ada.

### 4. Upload foto produk

`POST /v1/products/{product}/images` (multipart/form-data)

- Field `image`: wajib, jpg/jpeg/png/webp, maks 5 MB. Aplikasi sudah memperkecil foto ke ±1200 px.
- Field `is_primary`: opsional, boolean. Default `true` bila produk belum punya foto. Bila true, foto utama lain di produk itu di-set false.
- Simpan **persis seperti Filament**: disk `s3` (Supabase Storage), folder `katalog-produk/{Y}/{m}`, nama acak, lalu buat baris `ProductImage` dengan `sort_order` = terakhir + 1.
- Hasil 201:
```json
{
  "data": { "id": 88, "url": "https://…/katalog-produk/2026/11/abc.webp", "is_primary": true, "sort_order": 1 },
  "product": { "id": 12, "image_url": "https://…", "image_count": 1 }
}
```
  URL dibuat dengan cara yang sama seperti `ProductController::publicImageUrl` (ekstrak ke helper bersama).
- Throttle lebih ketat, misalnya `throttle:20,1`.

### 5. Perubahan kecil di `GET /v1/sync/catalog`

Aplikasi perlu tahu produk mana yang **belum punya foto**:
- Tambahkan ke setiap produk: `image_url` (foto utama, URL publik, atau null) dan `image_count`.
- Tambahkan `protected $touches = ['product'];` di `ProductImage` supaya menambah atau menghapus foto ikut mengubah `products.updated_at`. Dengan begitu sinkron `?since=` membawa perubahan foto.
- Perubahan barcode sudah ikut terbawa karena `product_units.updated_at` berubah. Pastikan tetap begitu.

## Tes yang wajib ada

- Barcode: berhasil pasang; pasang ke barcode milik satuan lain → 409 dengan `details` berisi pemiliknya; pasang barcode yang sama ke dirinya sendiri → 200; null melepas barcode; format salah → 422; produk terhapus → 422; peran kasir → 403; tanpa token → 401; kolom audit terisi.
- Opname: stok awal 0 → 37 tercatat sebagai mutasi OPNAME dengan alasan `stok_awal` dan user pelaku; ada penjualan di antaranya (`expected_base_qty` lebih besar dari stok sekarang) → penjualan tidak terhapus; kirim ulang dengan kunci sama → `replayed: true` dan stok tidak berubah dua kali; kunci sama isi beda → 409; tanpa header `Idempotency-Key` → 422; pecahan di satuan non-desimal → 422.
- Adjust: tambah dan kurang dengan satuan non-dasar (konversi benar); hasil akan negatif → `STOK_TIDAK_CUKUP`; `lainnya` tanpa catatan → 422.
- Foto: `Storage::fake('s3')`; file tersimpan di `katalog-produk/Y/m`; foto pertama otomatis utama; `is_primary=true` melepas utama sebelumnya; file bukan gambar atau lebih dari 5 MB → 422; `products.updated_at` berubah.
- Catalog: `image_url` dan `image_count` ada; produk yang fotonya baru ditambah muncul di `?since=`.
- Semua tes lama tetap lulus: `php artisan test`.

## Yang dikembalikan ke saya

Setelah selesai, tuliskan ringkasan singkat:
1. Daftar endpoint final (method, URL, peran), plus satu contoh request dan response sukses masing-masing.
2. Daftar semua `code` error yang mungkin dari tiap endpoint.
3. Migrasi baru yang perlu dijalankan saat deploy.
4. Hal yang menyimpang dari prompt ini, beserta alasannya.
