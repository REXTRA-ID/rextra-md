# Merilis REXTRA ke Google Play

## 0. Cek dulu di Play Console

Cari aplikasi dengan nama paket `id.rextra.student`. Kalau sudah pernah ada
unggahan, kunci baru akan ditolak: cari kunci lamanya, atau minta penggantian
kunci unggah di halaman App signing.

## 1. Buat kunci unggah (sekali saja)

Jalankan di komputer sendiri. Perintahnya menanyakan kata sandi; jangan
menuliskannya di chat, email, atau repo.

```sh
mkdir -p ~/kunci-rextra && chmod 700 ~/kunci-rextra
keytool -genkeypair -v -storetype PKCS12 -keystore ~/kunci-rextra/unggah.jks \
  -alias unggah -keyalg RSA -keysize 4096 -validity 10000
```

Simpan salinan `unggah.jks` dan kata sandinya di dua tempat berbeda, misalnya
pengelola kata sandi dan flashdisk. Bila hilang, pemilik akun Play Console bisa
meminta penggantian kunci unggah, asalkan Play App Signing aktif.

## 2. Beri tahu proyek tempat kuncinya

Buat `android/key.properties` (sudah diabaikan git):

```properties
storeFile=/home/NAMA/kunci-rextra/unggah.jks
storePassword=...
keyAlias=unggah
keyPassword=...
```

Untuk PKCS12, `keyPassword` sama dengan `storePassword`.
`android/app/google-services.json` dari Firebase juga harus ada.

## 3. Naikkan versi dan bangun

Di `pubspec.yaml`, `version: 1.0.3+4` berarti versi 1.0.3, unggahan ke-4. Angka
setelah `+` harus lebih besar dari semua yang pernah diunggah.

```sh
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://ALAMAT-SERVER/api/v1
```

Hasilnya `build/app/outputs/bundle/release/app-release.aab`. Tanpa alamat https
atau tanpa kunci, pembangunan berhenti dengan pesan.

## 4. Setelah unggahan pertama

Google menandatangani ulang aplikasi dengan kuncinya sendiri. Salin **SHA-1 dan
SHA-256 App signing key** dari halaman App signing di Play Console ke Firebase
(Project settings, aplikasi Android). Tanpa ini, masuk dengan Google gagal di
aplikasi yang dipasang dari Play.

## 5. Uji tertutup

**Uji internal** (sampai 100 orang) bisa dimulai lebih dulu, tanpa kebijakan
privasi dan formulir Data safety. Pakai ini untuk mencoba di HP tim.

**Uji tertutup** membutuhkan:

- alamat publik Kebijakan Privasi, yang sudah disetujui dan tanpa bagian kosong;
- alamat hapus akun: `https://DOMAIN-API/hapus-akun`;
- formulir Data safety, lihat isian di bawah;
- kelompok umur di formulir Target audience: 18 tahun ke atas saja;
- akun contoh untuk peninjau Google, sudah terverifikasi emailnya dan berisi
  tanggal lahir 18 tahun ke atas, tanpa data orang
  sungguhan;
- `XENDIT_SECRET_KEY` kosong di server. Pembelian mati dan halaman bayar
  menampilkan "Metode pembayaran belum tersedia."

Akun Play Console **pribadi** yang dibuat setelah 13 November 2023 wajib diuji
oleh minimal 12 orang selama 14 hari berturut-turut sebelum boleh rilis umum.
Siapkan lebih dari 12, karena yang keluar tidak dihitung.

### Isian Data safety

Cocokkan lagi dengan Kebijakan Privasi yang disetujui sebelum dikirim. Data
dikirim terenkripsi, dan pengguna bisa meminta penghapusan.

| Jenis data | Dikumpulkan | Wajib | Tujuan |
| --- | --- | --- | --- |
| Nama, email, ID pengguna | ya | ya | akun, fungsi aplikasi |
| Nomor telepon | ya | ya | akun, CV, pembayaran OVO |
| Tanggal lahir, pendidikan, isi CV dan portofolio, jawaban tes | ya | sebagian | fungsi aplikasi |
| Foto | ya | tidak | foto profil dan CV |
| Riwayat pembelian | ya | tidak | fungsi aplikasi |
| Log error dan diagnostik | ya | ya | analisis kerusakan |
| ID perangkat (ID pemasangan, token notifikasi) | ya | ya | notifikasi, analisis kerusakan |
| Lokasi, kontak, pesan, mikrofon | tidak | - | - |

Penyedia yang memproses data atas nama kita (server, Firebase, AI, Xendit) umumnya
tidak dihitung sebagai "dibagikan" menurut definisi Google. Periksa lagi
definisinya di formulir.
