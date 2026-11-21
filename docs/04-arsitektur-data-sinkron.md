# Arsitektur data dan sinkron (offline-first)

Status: **rancangan, menunggu persetujuan** · 18 Nov 2026
Keputusan pemilik: Drift (SQLite) untuk DB lokal, Bloc/Cubit untuk state, flutter_secure_storage untuk token.
Sumber kontrak: `mirshop-dashboard` → `routes/api.php`, `SyncController`, `AuthController`, `TransactionService`, `PricingService`.

## 1. Prinsip

- **Simpan dulu di HP, kirim belakangan.** Nota selalu ditulis ke DB lokal. Layar membaca dari DB lokal dan tidak pernah menunggu jaringan.
- **HP memegang fakta kejadian** (nota, harga yang dipakai, waktu). **Server memegang data induk** (produk, harga resmi, stok gabungan semua sumber, laporan).
- Server tidak mengubah total nota offline. Kalau harga beda dari harga resmi, di bawah HPP, atau stoknya jadi minus, nota hanya **ditandai untuk ditinjau** di dashboard.
- Arsitektur API tetap **REST JSON** (Laravel Sanctum), sama seperti website. Tidak memakai GraphQL, gRPC, atau WebSocket.

## 2. Endpoint yang dipakai

| Endpoint | Kapan | Catatan |
|---|---|---|
| `POST /v1/auth/login` | Login (online) | Kirim `email`, `password`, `device_name`, `device_code`. Hasilnya token 30 hari, `device_code`, dan `user{id,name,role}`. |
| `GET /v1/me` | Buka aplikasi saat online | Cek token dan peran |
| `POST /v1/auth/logout` | Keluar | Token dihapus di server |
| `GET /v1/sync/catalog` | Buka toko (lengkap), lalu `?since=` setiap Sinkron | Isinya `server_time`, `deletions`, `units`, `products` (dengan `current_stock`), `product_units` (barcode, isi, pecahan), `product_prices` (eceran/grosir, `min_qty`) |
| `POST /v1/sync/transactions` | Tombol Sinkron | Maksimal 100 nota dan 2.000 baris per request. Hasil per nota: `created` / `duplicate` / `rejected` (dengan `code` dan `message`). |
| `GET /v1/barcode/{barcode}` | Online saja, opsional | Saat offline, barcode dicari di DB lokal |

Header untuk semua request: `Authorization: Bearer`, `Accept: application/json`, dan `X-Device-Code`.
Bentuk error: `{code, message, errors?}`.

## 3. Tabel lokal (Drift)

**Salinan katalog.** Isinya ditimpa dari server dengan upsert dan tidak pernah diedit di HP:
- `units(id, name, code, allow_decimal_qty, is_active)`
- `products(id, sku, title, category, brand, price, current_stock, min_stock, is_active, is_deleted, updated_at)`
- `product_units(id, product_id, unit_id, unit_name, conversion_qty, is_base, barcode, allow_decimal_qty, is_sellable)`
- `product_prices(id, product_unit_id, price_type, min_qty, price)`

**Milik HP:**
- `sales(client_id PK, invoice_no, occurred_at, cashier_id, payment_method, paid_amount, total, notes, status, attempts, last_error_code, last_error_message, server_id, synced_at)`
- `sale_items(id, client_id FK, product_unit_id, product_name, unit_name, qty, base_qty, price, price_type, subtotal)`
  - Nama dan harga disalin saat nota dibuat, supaya riwayat dan cetak ulang tidak berubah kalau katalog berubah.
- `meta(key, value)`: berisi `catalog_server_time`, `device_code`, `invoice_counter_date`, `invoice_counter`, `user_json`.

Token disimpan di **flutter_secure_storage**, bukan di DB.

## 4. Status nota

```
draft (keranjang)  ──Bayar──▶  pending  ──Sinkron──▶  synced
                                  │                     ▲
                                  ├── jaringan putus ───┘  (tetap pending, coba lagi; kunci sama → aman)
                                  └── rejected  (alasan dari server, ditampilkan; perlu tindakan owner)
```

- **Satu transaksi DB lokal:** nota, semua barisnya, dan kenaikan nomor nota tersimpan bersamaan, atau tidak tersimpan sama sekali.
- `client_id` adalah UUID v4 dari `Random.secure()`, tanpa paket tambahan. Server memakainya sebagai kunci idempotensi, jadi kirim ulang hasilnya `duplicate`, bukan nota ganda.
- `rejected` tidak dikirim ulang otomatis. Contoh penyebabnya: nota lebih tua dari 3 hari, atau `NOMOR_NOTA_BENTROK`.

## 5. Nomor nota

Formatnya `{device_code}-{YYYYMMDD}-{####}`, misalnya `K01-20261118-0001`.

- Penghitung harian disimpan di `meta` dan naik di dalam transaksi yang sama dengan penyimpanan nota.
- **Risiko:** kalau aplikasi diinstal ulang di hari yang sama, penghitung kembali ke 0001 dan server menolak nomor yang bentrok. **Usulan backend:** `GET /sync/catalog` ikut mengirim nomor nota terakhir untuk perangkat ini, lalu HP melanjutkan dari situ.

## 6. Harga di HP

Aturannya sama dengan `PricingService::unitPrice` di server. Untuk satu satuan, jenis harga (eceran/grosir), dan jumlah tertentu:
1. Cari harga dengan jenis itu dan `min_qty` ≤ jumlah. Ambil yang `min_qty`-nya paling besar.
2. Kalau tidak ada, ulangi dengan jenis `eceran`.
3. Kalau tetap tidak ada, pakai `products.price × conversion_qty`, dibulatkan.

Harga ini yang dikirim di nota offline (`items.*.price`). Server membandingkannya dengan harga resmi dan memberi tanda "Harga beda" bila berbeda.

## 7. Stok di HP

Stok **dihitung, tidak diubah langsung**:

```
stok tampil = products.current_stock (dari katalog terakhir)
            − Σ base_qty nota yang  pending
                                  atau synced setelah catalog_server_time
```

Dengan cara ini stok tidak terhitung dua kali, termasuk kalau nota sudah terkirim tapi ambil katalog sesudahnya gagal. Stok boleh minus, sesuai aturan server untuk nota offline. Kalau minus, layar menampilkan tanda peringatan, bukan memblokir penjualan.

## 8. Alur utama

**Buka toko (wajib online):**
1. Token ada dan `GET /me` berhasil? Kalau tidak, ke layar Login.
2. Nota `pending` dari hari sebelumnya dikirim dulu.
3. `GET /sync/catalog` tanpa `since`. Isi DB lokal diganti di dalam satu transaksi, lalu `catalog_server_time` disimpan.
4. Layar menampilkan progres: "Mengunduh 412 produk…", lalu "Toko siap".

**Tombol Sinkron:**
1. Kirim nota `pending` per 100.
2. Tandai `synced` / `rejected` per hasil.
3. `GET /sync/catalog?since=catalog_server_time`. Terapkan `deletions` dulu, lalu upsert sisanya, lalu simpan `server_time` yang baru.
4. Tampilkan ringkasan: "12 terkirim · 1 ditolak".

Tidak ada sinkron otomatis di latar belakang (keputusan pemilik). Yang ada hanya penanda di layar: jumlah nota belum terkirim, dan peringatan kalau umurnya lebih dari 24 jam.

**Token habis atau dicabut (401):** nota lokal tetap aman. Minta login ulang, lalu lanjutkan sinkron. Keranjang tidak hilang (PRD).

## 9. Struktur kode

```
lib/data/
  api/        mir_api.dart (dio + interceptor token/device/error), api_error.dart
  db/         mir_db.dart (Drift: tabel, migrasi), daos/
  repo/       auth_repository, catalog_repository, sales_repository, sync_repository
  sync/       sync_service.dart (urutan kirim → tarik, batch 100)
lib/presentation/**/cubit/
              session_cubit, open_store_cubit, catalog_cubit, cart_cubit, sync_cubit
```

- `lib/data/mock/` tetap dipakai oleh galeri `/design` dan tes sampai layar sudah memakai data nyata.
- Model Hive lama (`lib/data/models/*`, `hive`, `hive_flutter`, `hive_generator`) **dihapus** setelah Drift jalan.

## 10. Selisih UI dengan backend (perlu keputusan)

Fitur berikut **ada di PRD dan di tampilan**, tapi **belum ada di backend sinkron**:

| Fitur | Kondisi backend | Usulan sementara |
|---|---|---|
| Pelanggan dan harga langganan (POS-04) | Tidak ada di `/sync/catalog` maupun di nota | Pemilih pelanggan disembunyikan sampai backend siap |
| Bon / piutang dan bayar sebagian (POS-06) | Metode hanya `tunai` / `transfer` / `qris`; tunai harus ≥ total | Opsi Bon disembunyikan |
| Pesanan online (POS-09) | Belum ada endpoint `/pos/orders` | Tab Pesanan diberi tanda "belum tersambung" |
| Gudang: terima, koreksi, opname offline | Masih di checklist backend (belum) | Mode Gudang tetap memakai data contoh |
| Ganti kasir di HP yang sama saat offline | `cashier_id` hanya untuk user yang pernah login di perangkat ini | Simpan daftar user yang pernah login. Cara verifikasi offline (PIN?) belum ada di PRD. |

## 11. Paket yang ditambah

- `drift`
- `drift_flutter` (atau `sqlite3_flutter_libs` + `path_provider`)
- `flutter_secure_storage`
- dev: `drift_dev`. `build_runner` sudah ada.

`hive`, `hive_flutter`, dan `hive_generator` dihapus.

## 12. Urutan pengerjaan

1. Klien API, error, dan penyimpanan token, beserta tes dengan server palsu.
2. Drift: tabel, DAO, aturan harga, dan perhitungan stok, beserta tes unit.
3. Sync service, beserta tes untuk: kirim ulang, duplikat, ditolak, batch 100, dan katalog gagal setelah nota terkirim.
4. Layar Login + Buka toko (Soft UI) memakai Cubit.
5. Alur jual menulis nota `pending` dan menampilkan penanda belum terkirim, lalu tombol Sinkron.
