import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photo_crop.dart';

/// Android bisa mematikan aplikasi selagi kamera atau galeri terbuka karena
/// memori habis. Halaman yang sedang memilih foto dicatat dulu, supaya setelah
/// aplikasi menyala lagi halaman itu dibuka kembali bersama fotonya.
abstract final class PhotoReturn {
  static const _key = 'photo_return';
  static const _maxAge = Duration(minutes: 15);

  /// Halaman yang boleh dibuka kembali.
  static const pages = {'/profil/foto', '/cv/foto'};

  static String? _read(SharedPreferences sp) {
    final saved = sp.getStringList(_key);
    if (saved == null || saved.length != 2) return null;
    final page = saved.first, time = DateTime.tryParse(saved.last);
    if (!pages.contains(page) || time == null) return null;
    final age = DateTime.now().difference(time);
    return age.isNegative || age > _maxAge ? null : page;
  }

  /// Aplikasi mati di tengah memilih foto.
  static Future<bool> interrupted() async {
    try {
      return _read(await SharedPreferences.getInstance()) != null;
    } catch (_) {
      return false;
    }
  }

  /// Rute yang harus dibuka kembali, sekali saja.
  static Future<String?> take() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final page = _read(sp);
      await sp.remove(_key);
      return page == null ? null : '$page?pulihkan=1';
    } catch (_) {
      return null;
    }
  }

  static Future<void> _mark(String? page) async {
    try {
      final sp = await SharedPreferences.getInstance();
      page == null
          ? await sp.remove(_key)
          : await sp
              .setStringList(_key, [page, DateTime.now().toIso8601String()]);
    } catch (e) {
      // Memilih foto tetap jalan tanpa catatan ini.
      debugPrint('Catatan foto: $e');
    }
  }
}

/// Memilih foto untuk [page], dengan catatan kalau aplikasi mati di tengahnya.
Future<Uint8List?> pickPhotoFor(WidgetRef ref, String page,
    {required bool camera}) async {
  final pick = ref.read(pickPhotoProvider);
  await PhotoReturn._mark(page);
  try {
    return await pick(camera: camera);
  } finally {
    await PhotoReturn._mark(null);
  }
}

/// Foto yang dipilih tepat sebelum aplikasi mati. null = memang tidak ada.
final lostPhotoProvider =
    Provider<Future<Uint8List?> Function()>((_) => () async {
          if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
            return null;
          }
          // Fotonya baru ada setelah selesai diterima dari kamera.
          final picker = ImagePicker();
          for (var i = 0; i < 6; i++) {
            final file = (await picker.retrieveLostData()).file;
            if (file != null) return file.readAsBytes();
            await Future<void>.delayed(const Duration(milliseconds: 400));
          }
          return null;
        });
