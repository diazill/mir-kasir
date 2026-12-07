# Prompt untuk mirshop-dashboard: rilis aplikasi MIR Kasir

Salin semua isi di bawah garis ke sesi kerja proyek `mirshop-dashboard`.

---

## Konteks

Aplikasi HP **MIR Kasir** (Flutter, repo public `github.com/diazill/mir-kasir`) sekarang dirilis otomatis oleh
GitHub Actions. Setiap tag `vX.Y.Z` membuat **GitHub Release** yang berisi:

- judul `MIR Kasir X.Y.Z`, tag `vX.Y.Z`;
- `body` = catatan perubahan untuk staf (Markdown sederhana: judul tebal `**...**` dan daftar `- ...`);
- 3 aset: `mir-kasir-X.Y.Z-arm64.apk` (HP umum), `mir-kasir-X.Y.Z-hp-lama.apk` (HP lama/armeabi-v7a), `SHA256SUMS.txt`.

Rilis pertama sudah ada: `v1.1.0`.

Dashboard perlu: (1) mencatat setiap rilis, (2) halaman untuk owner/admin melihat dan mengunduh versi,
(3) API agar aplikasi bisa menampilkan "Versi baru tersedia". File APK **tidak** disimpan di dashboard: unduhan
memakai link aset GitHub (repo public, tanpa token).

## Yang dibuat

### 1. Tabel `app_releases`

| Kolom | Isi |
|---|---|
| `id` | |
| `app` | string, selalu `kasir` untuk sekarang (siap bila nanti ada aplikasi lain) |
| `version` | string `X.Y.Z` tanpa `v`, unik per `app` |
| `tag` | string `vX.Y.Z` |
| `notes` | text, `body` rilis apa adanya (Markdown) |
| `published_at` | timestamp |
| `release_url` | `html_url` rilis |
| `arm64_url`, `arm64_size` | `browser_download_url` + `size` aset yang namanya berakhiran `-arm64.apk` |
| `legacy_url`, `legacy_size` | aset berakhiran `-hp-lama.apk` (boleh null) |
| `is_hidden` | boolean, default false: owner bisa menyembunyikan rilis bermasalah |
| timestamps | |

Urutan "terbaru" = perbandingan versi per angka (1.10.0 > 1.9.0), **bukan** urutan huruf dan bukan `id`.

### 2. Webhook GitHub: `POST /api/v1/webhooks/github`

- Tanpa login, tetapi **wajib** verifikasi `X-Hub-Signature-256` (HMAC SHA-256 dari body mentah dengan
  `config('services.github.webhook_secret')`, env `GITHUB_WEBHOOK_SECRET`). Bandingkan dengan `hash_equals`.
  Tanda tangan salah/tidak ada → 401, tidak menyimpan apa pun.
- Event `ping` → 200 `{ "ok": true }`.
- Event `release` dengan `action` = `published` (abaikan draft dan prerelease), `repository.full_name` =
  `config('services.github.kasir_repo')` (env `GITHUB_KASIR_REPO`, isi `diazill/mir-kasir`). Repo lain → 202, diabaikan.
- Tag harus `v<angka>.<angka>.<angka>`. Simpan dengan **upsert berdasarkan `app` + `version`** (kiriman ulang aman).
- Event `release` dengan `action` = `deleted` → hapus baris versi itu.
- Batasi: throttle wajar (mis. 30/menit), body maks. ~1 MB.
- Catat ke audit log yang sudah ada (siapa = "GitHub", versi apa).

### 3. Tarik manual (cadangan bila webhook terlewat)

Perintah artisan `app-releases:sync` dan tombol **"Ambil dari GitHub"** di halaman (owner saja):
`GET https://api.github.com/repos/{repo}/releases?per_page=30` (tanpa token, repo public), lalu upsert seperti webhook.
Tangani rate limit GitHub (403/429) dengan pesan jelas, bukan error 500.

### 4. Halaman Filament "Aplikasi Kasir"

- Grup navigasi **Pengaturan**, ikon HP. Akses: owner dan admin (sesuai `canAccessPanel`).
- Paling atas: kartu **versi terbaru** — nomor versi, tanggal terbit, catatan perubahan (render Markdown
  dengan aman: escape HTML, tanpa script), tombol **Unduh (arm64, X MB)** dan link kecil
  **"HP menolak memasang? Unduh versi HP lama"**, plus link ke halaman Release GitHub.
- Di bawahnya: daftar versi sebelumnya (versi, tanggal, catatan bisa dibuka-tutup, tombol unduh).
- Owner: aksi **Sembunyikan/Tampilkan** per versi (rilis tersembunyi tidak muncul di API).
- Kosong: "Belum ada rilis. Pastikan webhook GitHub sudah dipasang, atau tekan Ambil dari GitHub."
- Bantuan singkat di halaman: cara memasang di HP baru (unduh → buka file → izinkan instal → masuk dengan akun
  dan kode perangkat).

### 5. API untuk aplikasi: `GET /api/v1/app/kasir/latest`

- `auth:sanctum` + `active`, peran owner, admin, kasir, gudang. Tidak perlu kode perangkat.
- Throttle wajar (aplikasi memanggil sekali setiap dibuka).
- Rilis tidak tersembunyi dengan versi tertinggi. Belum ada rilis → **404** `{ "code": "RILIS_TIDAK_ADA", "message": "..." }`
  (aplikasi diam saja bila 404).
- Jawaban 200 (aplikasi sudah memakai bentuk ini persis):

```json
{
  "data": {
    "version": "1.1.0",
    "notes": "**Mode Kasir**\n- Bayar tunai sekarang tersimpan ke server\n...",
    "published_at": "2026-12-07T10:15:00+00:00",
    "release_url": "https://github.com/diazill/mir-kasir/releases/tag/v1.1.0",
    "downloads": {
      "arm64": { "url": "https://github.com/diazill/mir-kasir/releases/download/v1.1.0/mir-kasir-1.1.0-arm64.apk", "size": 29200000 },
      "legacy": { "url": "https://github.com/diazill/mir-kasir/releases/download/v1.1.0/mir-kasir-1.1.0-hp-lama.apk", "size": 24600000 }
    }
  }
}
```

`legacy` boleh `null` bila asetnya tidak ada. Masukkan ke dokumentasi Scramble (grup "Aplikasi HP").

### 6. Tes

- Webhook: tanda tangan benar → tersimpan; salah/tidak ada → 401 dan tidak tersimpan; kiriman ulang tidak dobel;
  draft/prerelease/repo lain diabaikan; `deleted` menghapus.
- Urutan versi: 1.10.0 menang atas 1.9.0.
- API: 404 saat kosong; rilis tersembunyi tidak muncul; peran tanpa izin ditolak; bentuk JSON persis seperti contoh.
- `app-releases:sync` dengan HTTP palsu (`Http::fake`).

## Setelah deploy (dikerjakan pemilik)

1. Isi env `GITHUB_WEBHOOK_SECRET` (teks acak panjang) dan `GITHUB_KASIR_REPO=diazill/mir-kasir`.
2. GitHub → repo `mir-kasir` → Settings → Webhooks → Add webhook:
   Payload URL `https://<domain-dashboard>/api/v1/webhooks/github`, Content type `application/json`,
   Secret = nilai `GITHUB_WEBHOOK_SECRET`, event: **Releases** saja.
3. Di dashboard tekan **Ambil dari GitHub** sekali, supaya `v1.1.0` (terbit sebelum webhook ada) ikut tercatat.

## Yang tidak dibuat

- Unggah APK ke penyimpanan dashboard (tidak perlu: file ada di GitHub).
- Halaman unduh publik untuk kasir/gudang tanpa login (belum diputuskan pemilik).
- Paksa update (versi minimum): belum diputuskan.
