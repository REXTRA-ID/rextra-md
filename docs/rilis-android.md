# Merilis REXTRA ke Google Play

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
