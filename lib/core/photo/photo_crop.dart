import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../brand/brand.dart';

/// Memilih foto dari galeri ([camera] false) atau kamera. null = batal.
typedef PickPhoto = Future<Uint8List?> Function({required bool camera});

final pickPhotoProvider = Provider<PickPhoto>((_) => _pickWithImagePicker);

Future<Uint8List?> _pickWithImagePicker({required bool camera}) async {
  // Diperkecil di perangkat supaya foto kamera tetap di bawah 5 MB; di HP
  // langkah ini juga meluruskan orientasi foto.
  final file = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 2400,
    maxHeight: 3200,
    imageQuality: 92,
    requestFullMetadata: false,
  );
  return file?.readAsBytes();
}

const photoMaxBytes = 5 << 20;
const photoPickError =
    'Galeri atau kamera belum bisa dibuka. Periksa izin aplikasi.';

/// Foto yang ditolak di perangkat, dengan alasan yang bisa ditampilkan.
class PhotoRejected implements Exception {
  const PhotoRejected(this.message);
  final String message;
}

/// Foto terpilih yang sedang dipotong menjadi [width]×[height] piksel.
class PhotoCrop {
  PhotoCrop._(this.bytes, this._image, this.width, this.height, this.frameWidth)
      : _scale0 = math.max(frameWidth / _image.width,
            frameWidth * height / width / _image.height) {
    // Mulai dari tengah foto.
    _ctrl.value = Matrix4.identity()
      ..translateByDouble(-(_shown.width - frameWidth) / 2,
          -(_shown.height - frameHeight) / 2, 0, 1);
  }

  final Uint8List bytes;
  final ui.Image _image;
  final int width, height;

  /// Lebar bingkai di layar.
  final double frameWidth;
  double get frameHeight => frameWidth * height / width;

  final double _scale0;
  final _ctrl = TransformationController();
  Size get _shown => Size(_image.width * _scale0, _image.height * _scale0);

  /// Cek format, ukuran berkas, dan resolusi. Melempar [PhotoRejected].
  static Future<PhotoCrop> open(Uint8List b,
      {required int width,
      required int height,
      required double frameWidth}) async {
    if (b.length > photoMaxBytes) {
      throw const PhotoRejected('Ukuran foto maksimal 5 MB.');
    }
    const format = PhotoRejected('Foto harus berformat JPG atau PNG.');
    final jpeg = b.length > 3 && b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff;
    final png = b.length > 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4e &&
        b[3] == 0x47;
    if (!jpeg && !png) throw format;
    final ui.Image img;
    try {
      final codec = await ui.instantiateImageCodec(b);
      img = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {
      throw format;
    }
    if (img.width < width || img.height < height) {
      img.dispose();
      throw PhotoRejected('Resolusi foto minimal $width×$height piksel.');
    }
    return PhotoCrop._(b, img, width, height, frameWidth);
  }

  void dispose() {
    _ctrl.dispose();
    _image.dispose();
  }

  /// Bagian foto asli yang terlihat di bingkai, dalam piksel foto.
  Rect _rect() {
    final child = MatrixUtils.transformRect(Matrix4.inverted(_ctrl.value),
        Rect.fromLTWH(0, 0, frameWidth, frameHeight));
    return Rect.fromLTRB(child.left / _scale0, child.top / _scale0,
            child.right / _scale0, child.bottom / _scale0)
        .intersect(Rect.fromLTWH(
            0, 0, _image.width.toDouble(), _image.height.toDouble()));
  }

  /// Potongan yang terlihat sebagai PNG [width]×[height].
  Future<Uint8List> export() async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      _image,
      _rect(),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final out = await rec.endRecording().toImage(width, height);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return data!.buffer.asUint8List();
  }
}

/// Bingkai potong: foto digeser dan diperbesar di dalamnya. [circle]
/// menggelapkan bagian di luar lingkaran; hasilnya tetap persegi utuh.
class PhotoCropFrame extends StatelessWidget {
  const PhotoCropFrame(this.crop, {super.key, this.circle = false});
  final PhotoCrop crop;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final maxScale =
        math.max(1.0, crop.frameWidth / (crop._scale0 * crop.width));
    return Container(
      width: crop.frameWidth,
      height: crop.frameHeight,
      // Di atas foto: garis biasa mengecilkan isi, dan potongannya meleset.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Brand.blue, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(fit: StackFit.expand, children: [
          InteractiveViewer(
            transformationController: crop._ctrl,
            constrained: false,
            minScale: 1,
            maxScale: maxScale,
            boundaryMargin: EdgeInsets.zero,
            child: SizedBox.fromSize(
              size: crop._shown,
              child: Image.memory(crop.bytes,
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  semanticLabel: 'Foto yang dipilih'),
            ),
          ),
          if (circle)
            const IgnorePointer(child: CustomPaint(painter: _CircleGuide())),
        ]),
      ),
    );
  }
}

class _CircleGuide extends CustomPainter {
  const _CircleGuide();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(box)
          ..addOval(box),
        Paint()..color = const Color(0x8C0B1240));
  }

  @override
  bool shouldRepaint(_CircleGuide old) => false;
}

/// Alasan foto ditolak atau gagal disimpan.
class PhotoErrorBox extends StatelessWidget {
  const PhotoErrorBox(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFDECEC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFF3B4B4)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, size: 20, color: Color(0xFFB42318)),
            const SizedBox(width: 8),
            Expanded(
                child: Text(message,
                    style: Brand.text(13, color: const Color(0xFF7A1A12)))),
          ]),
        ),
      );
}
