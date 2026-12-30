import 'package:flutter/material.dart';

/// Token merek REXTRA (GSM). Arah dan alasannya ada di DESIGN.md.
abstract final class Brand {
  static const navy = Color(0xFF070874);
  static const blue = Color(0xFF0057FF);
  static const turquoise = Color(0xFF23DCE1);

  static const ink = Color(0xFF0B1240);
  static const body = Color(0xFF4A5272);
  static const line = Color(0xFFDCE6F8);

  /// Latar semua halaman, menggantikan putih polos.
  static const canvas = Color(0xFFF2F7FF);

  /// Latar kecil di dalam kartu putih, misalnya wadah ikon.
  static const tint = Color(0xFFE6F0FF);

  /// Kartu catatan Rexi.
  static const ice = Color(0xFFE0F6FF);

  /// Teks kedua di atas biru.
  static const onBlue = Color(0xFFE3ECFF);

  static const display = 'MontserratAlternates';

  static const royal = Color(0xFF0046E6);

  /// Kepala halaman. Biru muda hanya di ujung kanan, di luar judul, supaya
  /// teks putih tetap terbaca.
  static const bar = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [royal, blue, Color(0xFF1A86F7)],
    stops: [0, 0.6, 1],
  );

  /// Kartu ajakan utama. Teks hanya di bagian kiri yang gelap.
  static const deep = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0038D6), royal, blue, Color(0xFF11A9EE)],
    stops: [0, 0.45, 0.8, 1],
  );

  /// Tab aktif di navigasi bawah.
  static const pill = LinearGradient(colors: [Color(0xFF0038D6), blue]);

  /// Pita halaman perjalanan.
  static const ribbonBase = Color(0xFFD3E4FF);
  static const ribbon = LinearGradient(colors: [turquoise, blue, navy]);

  static const shadow = [
    BoxShadow(color: Color(0x1A0B2A8C), blurRadius: 28, offset: Offset(0, 10)),
  ];

  static const sheetRadius = 32.0;
  static const cardRadius = 22.0;
  static const fieldRadius = 16.0;
  static const buttonRadius = 18.0;

  /// Judul: Montserrat Alternates. Berat yang tersedia hanya 600 dan 700.
  static TextStyle title(double size, {Color color = ink}) => TextStyle(
        fontFamily: display,
        fontSize: size,
        height: 1.25,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle text(double size,
          {Color color = body, FontWeight weight = FontWeight.w400}) =>
      TextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        height: 1.45,
        fontWeight: weight,
        color: color,
      );
}

/// Sapaan Beranda menurut jam perangkat.
String greetingAt(DateTime now) => switch (now.hour) {
      >= 4 && < 11 => 'Selamat pagi',
      >= 11 && < 15 => 'Selamat siang',
      >= 15 && < 18 => 'Selamat sore',
      _ => 'Selamat malam',
    };
