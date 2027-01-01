# Desain REXTRA (aplikasi mobile)

<!-- ryux-context:start -->
- **Product**: REXTRA, persiapan karier digital untuk siswa dan mahasiswa Indonesia
- **UI direction**: Premium, elegan, minimalis; gradasi biru merek, tidak ramai
- **Brand source**: Paket GSM REXTRA (warna, supergraphic, logo, maskot Rexi)
- **Design system**: `lib/core/brand/` (token di `brand.dart`, komponen di `brand_widgets.dart`)
<!-- ryux-context:end -->

## Visual and motion language

```yaml
direction:
  id: panggung-biru-dan-pita
  status: chosen # dipilih pengguna 2026-12-30: "A + pita B"
  philosophy: kepala biru merek sebagai panggung Rexi, isi tenang di lembar terang
  grammar:
    - semua halaman: gradasi biru di atas, lembar terang bersudut bulat di bawahnya
    - halaman perjalanan (persona, tes Kenali Diri, roadmap Rencana Karier): jalur pita gradasi
  type:
    display: Montserrat Alternates 700 (600 tersedia), 16 sampai 28
    body: Poppins 400 sampai 600, 11 sampai 15
  colour:
    navy: "#070874" # aksen kecil, bukan kepala halaman
    royal: "#0046E6"
    blue: "#0057FF"
    turquoise: "#23DCE1"
    canvas: "#F2F7FF"
    tint: "#E6F0FF"
    ice: "#E0F6FF"
    ink: "#0B1240"
    body: "#4A5272"
    contrast: pasangan teks diuji minimal 4.5 banding 1 di test/brand_test.dart
  shape:
    radius: [16, 18, 22, 26, 32] # 16 isian, 18 tombol
  depth: satu bayangan lembut, 0x1A0B2A8C blur 28 offset 0 10
  motion:
    durations: [120, 240, 260, 420, 2600]
    rules: sekali jalan, tidak berulang; mati bila pengguna mengurangi animasi
  imagery: Rexi, ikon, dan supergraphic dari GSM di assets/images/rexi dan assets/images/brand; ubin huruf RIASEC di assets/images/riasec, ikon kategori di assets/images/kamus/ikon_*
  riasec: warna huruf mengikuti ubin GSM; kode selalu ikut ditulis sebagai teks karena ubin I mirip P
  splash: logogram terisi, lalu tulisan REXTRA terbuka dari kiri ke kanan di sebelahnya (logo mendatar GSM)
  signature: Rexi berdiri di belakang tepi lembar; melompat kecil saat diketuk
  ribbon:
    stroke: 20 # 10 sampai 12 di kuis dan daftar misi
    base: "#D3E4FF"
    done: [turquoise, blue, navy]
  avoid:
    - pose Rexi bertulisan Inggris atau bergambar kode OTP; aplikasi mengirim tautan
    - kepala halaman navy; pengguna menilainya terlalu gelap (2026-12-30)
    - karakter manusia 3D; tokohnya Rexi
    - panel putih atau lapisan lengkung di onboarding; gradasi mulus dengan biru dan sian seimbang, lingkaran dan garis spiral lembut (2026-12-30)
    - teks putih kecil di atas ujung gradasi yang terang
    - lebih dari satu kartu gradasi gelap per layar
    - animasi yang terus bergerak
    - angka atau pesan Rexi tanpa sumber data
  trade_offs:
    - warna paket Rextra Club tetap di kartu profil walau berbeda dari biru merek
    - semua label navigasi selalu tampil, tidak hanya ikon seperti di mockup
```

## Components

- `BrandAppBar`: app bar semua halaman (`AuthAppBar`, `kdAppBar` meneruskannya). `sheet: false` untuk halaman bergambar latar sendiri.
- `BrandTabPage`: kepala tetap + lembar untuk tab utama. `below` untuk isian di kepala, `onBack` untuk halaman yang bukan tab.
- `BrandHeroPage`: kepala biru dengan judul dan Rexi yang ikut tergulir, isi di lembar terang (formulir akun, info dan hasil persona). Isi dibangun utuh; jangan taruh `Form` di `ListView`, karena kolom yang tergulir jauh tidak ikut divalidasi.
- `BrandSky` dan `RexiStagePage` (`auth/presentation/widgets/brand_sky.dart`): gradasi onboarding, untuk momen singkat saja.
- `RibbonProgress`, `RibbonStop` (`core/brand/brand_ribbon.dart`): pita kemajuan dan jalur misi, hanya di halaman perjalanan. `RibbonStop` memakai nomor atau `icon` (roadmap: kalender).
- `kenali_widgets.dart`: `KdButton`, `KdOption` (pilihan tunggal), `KdPill`, `KdBar`, `KdStep`, `KdNote`, `RiasecTile`, `KdCodeRow`; dipakai juga oleh Kamus Karier.
- `auth_kit.dart`: isian (sudut 16), tombol utama dan kedua (sudut 18, tinggi minimal 52), layar status dengan Rexi.
- `core/theme/app_theme.dart`: `rextraTheme()`, tema aplikasi; warna utama sama dengan `blue`, dialog putih sudut 28.
- `core/widgets/select_fields.dart`: `SelectFieldBox`, `SelectOptionsPanel`, `SelectOptionRow`; semua pilihan memakai kotak dan daftar yang sama.
- `js_widgets.dart`: `JsPage` (formulir dan detail, tombol simpan tetap di bawah), `JsSection`, `JsDialog` (aksi bertumpuk), `jsDangerStyle` (hapus permanen), `revealFirstError` (gulir ke isian salah pertama).
- `BrandCard`: kartu; `onTap` memberi efek tekan, `flat` untuk kartu berwarna.
- `PushPrompt` (`lib/features/notifikasi/`): ajakan menyalakan notifikasi, kartu `ice` datar dengan dua tombol teks, hanya di tempat yang membutuhkannya. Sakelar tetapnya di Profil.
- `PhotoCrop`, `PhotoCropFrame`, `PhotoErrorBox` (`core/photo/photo_crop.dart`): pilih dan potong foto; dipakai foto CV (3:4) dan foto profil (persegi, dengan panduan lingkaran).
- `MembershipAvatar`: foto profil berbingkai warna paket; ikon orang bila belum ada foto. Emblem paket menempati sudut kanan bawah, jadi ajakan mengubah foto ditulis di bawahnya, bukan lencana kamera.
- Panduan Rexi (`lib/features/panduan/`): `GuideHost` membungkus halaman, `GuideTarget` menandai bagian yang disorot, teksnya di `guide_content.dart`. Rexi bercerita sebagai teman jalan ("kita", "yuk"), satu perjalanan dari Jejak Studi sampai CV; bukan keterangan tombol. Setiap langkah tetap menyebut kegunaan nyata, paling banyak dua atau tiga kalimat pendek; langkah membayar tanpa kiasan dan harga tidak ditulis di teks. Halaman baru dengan fitur utama ikut diberi panduan. Langkah `GuideTap` harus diketuk pengguna dan ketukannya sampai ke fitur: `here` untuk ganti tab, `away` untuk membuka halaman yang punya panduannya sendiri (selalu langkah terakhir). Jangan dipakai untuk tombol yang membayar, memakai token, atau menyimpan. "Lewati" hanya ada di halaman pembelian; di halaman lain tombol kembali menutup panduan dan sisanya muncul saat halaman dibuka lagi.
- Saldo Token Rextra: kartu profil di Beranda dan baris "Token Rextra" di Profil, dari `tokenBalanceProvider`; gagal dimuat berarti tidak ada angka, bukan 0.
- Nama di layar: "Token Rextra" (bukan token AI; dipakai untuk CV dan tes Ikigai) dan "Rextra AI" (bukan nama penyedianya). Layar persetujuan tetap menyebut penyedia AI pihak ketiga.
- `BrandIconTile`, `RexiMessage` (kosong/gagal), `Rexi`, `Reveal`, `Pressable`.

## Status

- Selesai: fondasi, splash, onboarding, masuk, daftar, lupa password, verifikasi, persona, Beranda, Portofolio, Cari, Kegiatan, Profil, Kenali Diri (beranda, info, tes, hasil, riwayat), Kamus Karier (detail, cek kecocokan), Jejak Studi (beranda, riwayat, formulir, detail, dialog), Rencana Karier (daftar, formulir, roadmap, langkah).
- Baru mendapat latar, app bar, dan font judul: halaman lain.
