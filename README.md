# MirKasir

Aplikasi kasir dan gudang untuk toko pakan ternak & petshop, dibuat dengan Flutter. Satu aplikasi punya dua mode: **Kasir** untuk berjualan dan **Gudang** untuk menyiapkan barang. Mode yang tampil menyesuaikan peran akun yang masuk.

Tampilannya dirancang untuk staf toko: tema terang, huruf besar, tombol lebar, dan pesan dalam bahasa Indonesia.

## Fitur

### Mode Gudang (Kelola barang)
- Daftar barang dengan penanda hal yang belum lengkap: barcode, foto, dan stok.
- **Lengkapi beruntun**: membuka barang yang belum lengkap satu per satu dan pindah otomatis setelah satu barang selesai.
- **Barcode**: scan dengan kamera atau scanner USB, lalu pasang ke satuan barang. Barcode yang sudah dipakai barang lain akan ditolak dan aplikasi menunjukkan pemiliknya.
- **Barcode toko**: untuk barang tanpa barcode pabrik, aplikasi membuat kode EAN-13 berawalan `20` dan menampilkan pratinjau labelnya.
- **Stok**: hitung stok (opname) dan koreksi stok, keduanya wajib disertai alasan. Satuan besar dihitung otomatis, misalnya 1 karung = 50 kg.
- **Foto**: ambil dari kamera atau galeri, diperkecil otomatis sebelum diunggah supaya hemat kuota.

### Mode Kasir
- **Scan jual**: kamera di bagian atas dan barang hasil scan langsung masuk ke daftar di bawahnya. Jumlah bisa diubah, dan totalnya terlihat terus.
- Daftar jual dengan pencarian dan kategori.
- Nota dikirim dengan kunci idempotensi, supaya nota yang terkirim ulang saat sinyal putus tidak tercatat dua kali.

### Umum
- Masuk dengan username atau email, kata sandi, dan kode perangkat. Token disimpan di penyimpanan aman perangkat (Keystore/Keychain).
- Sesi yang kedaluwarsa membuat aplikasi keluar dengan pemberitahuan yang jelas.
- Tata letak menyesuaikan HP maupun tablet.
- Skeleton loading saat data dimuat.

## Teknologi

| Bagian | Paket |
| --- | --- |
| Framework | Flutter (Material 3) |
| State | flutter_bloc (Cubit) |
| Navigasi | go_router (`StatefulShellRoute`) |
| Jaringan | dio |
| Scan barcode | mobile_scanner (Android/iOS) |
| Foto | image_picker |
| Penyimpanan aman | flutter_secure_storage |
| Huruf | Figtree (dibundel, lisensi OFL) |

Server adalah backend Laravel terpisah (REST API dengan token Sanctum). Harga dan total selalu dihitung ulang di server, sehingga aplikasi tidak menjadi sumber kebenaran harga.

## Struktur folder

```
lib/
  core/
    design/        token desain (warna, tipografi, jarak) dan komponen UI bersama
    routes/        definisi rute go_router
    utils/         utilitas, misalnya EAN-13
  data/
    api/           klien HTTP, bentuk error, kunci idempotensi
    auth/          sesi, login, penyimpanan token
    catalog/       katalog barang untuk mode Kasir
    warehouse/     model, layanan, dan cubit Kelola barang
    mock/          data contoh untuk mode demo dan tes
  presentation/
    shell/         kerangka aplikasi dan navigasi bawah
    screens/       layar per fitur (auth, home, sell, warehouse, ...)
test/              tes widget dan unit
docs/              dokumen produk, arsitektur, dan rancangan UX
```

## Menjalankan

Kebutuhan: Flutter SDK (Dart ^3.11).

```bash
flutter pub get
flutter run
```

### Konfigurasi saat build

| Variabel | Fungsi |
| --- | --- |
| `MIR_API_URL` | Alamat dasar API, misalnya `https://contoh.domain/api/v1` |
| `MIR_DEMO` | `true` menjalankan aplikasi dengan data contoh di memori, tanpa server |

Contoh:

```bash
flutter run --dart-define=MIR_API_URL=https://contoh.domain/api/v1
flutter run --dart-define=MIR_DEMO=true
```

Dalam mode demo, login dengan nama yang mengandung kata `gudang` membuka mode Gudang. Login lain membuka mode Kasir.

### Catatan platform
- Scan kamera hanya tersedia di Android dan iOS. Di desktop, barcode bisa dimasukkan lewat scanner USB (yang bekerja seperti keyboard) atau diketik manual.
- Android memerlukan izin internet dan kamera. Keduanya sudah diatur di manifest.

## Tes

```bash
flutter analyze
flutter test
```

Tes memakai layanan demo di memori (`DemoWarehouseService`, `DemoAuthService`, `MemorySessionStore`), jadi tidak butuh server maupun jaringan.

Format kode: `dart format -l 120 lib test`.

## Rilis

APK dibuat oleh GitHub Actions ([.github/workflows/release.yml](.github/workflows/release.yml)), bukan di komputer pribadi.

1. Naikkan `version` di `pubspec.yaml` (mis. `1.2.0+3`; angka setelah `+` selalu naik).
2. Tulis catatan untuk staf di `CHANGELOG.md` dengan judul `## 1.2.0 — YYYY-MM-DD`.
3. Commit, push, lalu push tag yang sama dengan versinya:
   ```bash
   git tag v1.2.0
   git push origin v1.2.0
   ```
4. Workflow menjalankan analisis dan tes, membuat APK (arm64 dan HP lama) yang ditandatangani kunci rilis, lalu membuat GitHub Release berisi APK dan catatan dari `CHANGELOG.md`.

Workflow gagal dengan sengaja bila tag tidak sama dengan `pubspec.yaml`, catatan versinya tidak ada, atau kunci rilis belum diisi di Secrets repo.

## Status

Sudah berjalan:
- login
- Kelola barang: barcode, barcode toko, stok, foto, lengkapi beruntun
- scan jual

Sedang dikerjakan atau direncanakan:
- alur nota, bayar, dan struk
- katalog lengkap untuk mode Kasir
- mode offline dengan sinkronisasi
- cetak label dan struk ke printer thermal
- data pelanggan

Daftar tugas yang lengkap ada di `PRD-IMPLEMENTATION-CHECKLIST.md`.
