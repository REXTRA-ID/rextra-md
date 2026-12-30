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
    - halaman perjalanan (roadmap, persona): jalur pita gradasi, dikerjakan di kelompok berikutnya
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
    radius: [18, 22, 26, 32]
  depth: satu bayangan lembut, 0x1A0B2A8C blur 28 offset 0 10
  motion:
    durations: [120, 240, 260, 420, 2600]
    rules: sekali jalan, tidak berulang; mati bila pengguna mengurangi animasi
  imagery: Rexi, ikon, dan supergraphic dari GSM di assets/images/rexi dan assets/images/brand
  splash: logogram terisi, lalu tulisan REXTRA terbuka dari kiri ke kanan di sebelahnya (logo mendatar GSM)
  signature: Rexi berdiri di belakang tepi lembar; melompat kecil saat diketuk
  ribbon:
    stroke: 20
    base: "#D3E4FF"
    done: [turquoise, blue, navy]
  avoid:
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

- `BrandAppBar`: app bar semua halaman (`AuthAppBar`, `kdAppBar`, `jsAppBar` meneruskannya). `sheet: false` untuk halaman bergambar latar sendiri.
- `BrandTabPage`: kepala tetap + lembar untuk tab utama. `below` untuk isian di kepala.
- `BrandCard`: kartu; `onTap` memberi efek tekan, `flat` untuk kartu berwarna.
- `BrandIconTile`, `RexiMessage` (kosong/gagal), `Rexi`, `Reveal`, `Pressable`.

## Status

- Selesai: fondasi, splash, onboarding, Beranda, Portofolio, Cari, Kegiatan, Profil.
- Baru mendapat latar, app bar, dan font judul: halaman lain.
