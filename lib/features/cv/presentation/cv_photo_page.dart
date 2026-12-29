import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_models.dart';

/// Memilih foto dari galeri ([camera] false) atau kamera. null = batal.
typedef CvPickPhoto = Future<Uint8List?> Function({required bool camera});

final cvPickPhotoProvider = Provider<CvPickPhoto>((_) => _pickWithImagePicker);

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

/// Aturan foto (spec 5.2), sama dengan backend.
const cvPhotoMaxBytes = 5 << 20;
const cvPhotoWidth = 600;
const cvPhotoHeight = 800;
const cvSelfieWarning =
    'Foto ini terlihat seperti selfie. CV Profesional sebaiknya memakai foto formal dengan jas.';

const _recommended = [
  'Memakai jas/blazer dengan kemeja (berhijab rapi boleh)',
  'Setengah badan, menghadap kamera, wajah jelas',
  'Latar polos: merah, biru, atau putih',
  'Pencahayaan rata, tidak buram',
  'Diambil dalam 2 tahun terakhir',
];
const _avoid = [
  'Kaus, hoodie, atau pakaian santai',
  'Selfie: lengan terlihat, sudut dari bawah/atas, atau terlalu dekat',
  'Foto grup atau potongan dari foto ramai',
  'Filter, stiker, kacamata hitam, atau topi',
  'Foto lama atau foto liburan',
];

enum _Stage { loading, loadError, overview, crop }

/// Foto untuk CV Profesional: panduan, cek teknis di perangkat, potong 3:4,
/// daftar centang, lalu unggah. Kembali dengan `true` bila foto tersimpan.
class CvPhotoPage extends ConsumerStatefulWidget {
  const CvPhotoPage({super.key});

  @override
  ConsumerState<CvPhotoPage> createState() => _CvPhotoPageState();
}

class _CvPhotoPageState extends ConsumerState<CvPhotoPage> {
  _Stage _stage = _Stage.loading;
  String _loadError = '';
  CvPhotoInfo _info = const CvPhotoInfo();
  Uint8List? _current;
  String? _error;
  bool _picking = false, _uploading = false, _deleting = false;

  // Tahap potong.
  Uint8List? _bytes;
  ui.Image? _image;
  double _frameW = 0, _scale0 = 1;
  final _ctrl = TransformationController();
  bool _formal = false, _background = false, _notSelfie = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _image?.dispose();
    super.dispose();
  }

  CvRepository get _repo => ref.read(cvRepositoryProvider);

  Future<void> _load() async {
    setState(() => _stage = _Stage.loading);
    try {
      final info = await _repo.photoInfo();
      final current = info.hasPhoto ? await _repo.photoBytes() : null;
      if (!mounted) return;
      setState(() {
        _info = info;
        _current = current;
        _stage = _Stage.overview;
      });
    } on CvException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _stage = _Stage.loadError;
      });
    }
  }

  Future<void> _pick({required bool camera}) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final Uint8List? bytes;
      try {
        bytes = await ref.read(cvPickPhotoProvider)(camera: camera);
      } catch (_) {
        _fail('Galeri atau kamera belum bisa dibuka. Periksa izin aplikasi.');
        return;
      }
      if (bytes == null || !mounted) return;
      final problem = await _inspect(bytes);
      if (problem != null) {
        _fail(problem);
        return;
      }
      if (!mounted) return;
      final screenW = MediaQuery.sizeOf(context).width;
      final img = _image!;
      final fw = math.min(screenW - 64, 300.0);
      final fh = fw * 4 / 3;
      final s0 = math.max(fw / img.width, fh / img.height);
      final cw = img.width * s0, ch = img.height * s0;
      _ctrl.value = Matrix4.identity()
        ..translateByDouble(-(cw - fw) / 2, -(ch - fh) / 2, 0, 1);
      setState(() {
        _bytes = bytes;
        _frameW = fw;
        _scale0 = s0;
        _formal = _background = _notSelfie = false;
        _stage = _Stage.crop;
      });
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  /// Cek teknis di perangkat: format, ukuran berkas, dan resolusi.
  Future<String?> _inspect(Uint8List b) async {
    if (b.length > cvPhotoMaxBytes) return 'Ukuran foto maksimal 5 MB.';
    final jpeg = b.length > 3 && b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff;
    final png = b.length > 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4e &&
        b[3] == 0x47;
    const format = 'Foto harus berformat JPG atau PNG.';
    if (!jpeg && !png) return format;
    try {
      final codec = await ui.instantiateImageCodec(b);
      final frame = await codec.getNextFrame();
      codec.dispose();
      final img = frame.image;
      if (img.width < cvPhotoWidth || img.height < cvPhotoHeight) {
        img.dispose();
        return 'Resolusi foto minimal 600×800 piksel.';
      }
      _image?.dispose();
      _image = img;
      return null;
    } catch (_) {
      return format;
    }
  }

  /// Bagian foto asli yang terlihat di bingkai, dalam piksel foto.
  Rect _cropRect() {
    final img = _image!;
    final view = Rect.fromLTWH(0, 0, _frameW, _frameW * 4 / 3);
    final child =
        MatrixUtils.transformRect(Matrix4.inverted(_ctrl.value), view);
    final r = Rect.fromLTRB(child.left / _scale0, child.top / _scale0,
        child.right / _scale0, child.bottom / _scale0);
    return r.intersect(
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()));
  }

  Future<Uint8List> _export() async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      _image!,
      _cropRect(),
      Rect.fromLTWH(0, 0, cvPhotoWidth.toDouble(), cvPhotoHeight.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final out = await rec.endRecording().toImage(cvPhotoWidth, cvPhotoHeight);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _save() async {
    final checks = CvPhotoChecks(
        formal: _formal, plainBackground: _background, notSelfie: _notSelfie);
    if (!checks.all) {
      final keep = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Foto kurang sesuai'),
          content: const Text(cvSelfieWarning),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tetap pakai')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ganti foto')),
          ],
        ),
      );
      if (keep == null) return;
      if (!keep) {
        _backToOverview();
        return;
      }
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final png = await _export();
      await _repo.uploadPhoto(png, checks);
      if (!mounted) return;
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/cv');
      }
    } on CvException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Foto belum bisa diproses. Coba foto lain.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _backToOverview() => setState(() {
        _stage = _Stage.overview;
        _bytes = null;
        _error = null;
      });

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus foto CV?'),
        content: const Text(
            'CV Profesional tidak bisa diunduh sampai kamu menambahkan foto lagi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _deleting = true);
    try {
      await _repo.deletePhoto();
      if (!mounted) return;
      setState(() {
        _info = const CvPhotoInfo();
        _current = null;
      });
    } on CvException catch (e) {
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  void _leave() {
    if (_stage == _Stage.crop && !_uploading) {
      _backToOverview();
      return;
    }
    popOrGo(context, '/cv');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _stage != _Stage.crop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        appBar: AuthAppBar(
            title: _stage == _Stage.crop ? 'Atur Posisi Foto' : 'Foto CV',
            onBack: _leave),
        body: switch (_stage) {
          _Stage.loading => const Center(child: CircularProgressIndicator()),
          _Stage.loadError => Padding(
              padding: const EdgeInsets.all(16),
              child: PortfolioLoadError(
                  title: 'Foto belum bisa dimuat',
                  message: _loadError,
                  onRetry: _load),
            ),
          _Stage.overview => _overview(),
          _Stage.crop => _crop(),
        },
        bottomNavigationBar: switch (_stage) {
          _Stage.overview => _actions([
              AuthPrimaryButton(
                  label: 'Pilih dari galeri',
                  loading: _picking,
                  onPressed: () => _pick(camera: false)),
              if (!kIsWeb)
                _Secondary(
                    label: 'Ambil foto',
                    onPressed: _picking ? null : () => _pick(camera: true)),
            ]),
          _Stage.crop => _actions([
              AuthPrimaryButton(
                  key: const Key('cv-photo-save'),
                  label: 'Simpan foto',
                  loading: _uploading,
                  onPressed: _save),
              _Secondary(
                  label: 'Ganti foto',
                  onPressed: _uploading ? null : _backToOverview),
            ]),
          _ => null,
        },
      ),
    );
  }

  Widget _actions(List<Widget> buttons) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE3E6EB))),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              buttons[i],
            ],
          ]),
        ),
      );

  Widget _errorBox() => _error == null
      ? const SizedBox.shrink()
      : Container(
          key: const Key('cv-photo-error'),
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
                child: Text(_error!,
                    style: poppins.copyWith(
                        fontSize: 13,
                        height: 1.4,
                        color: const Color(0xFF7A1A12)))),
          ]),
        );

  Widget _overview() {
    final current = _current;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _errorBox(),
        if (current != null) ...[
          _Card(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(current,
                    key: const Key('cv-photo-current'),
                    width: 90,
                    height: 120,
                    fit: BoxFit.cover,
                    semanticLabel: 'Foto CV Profesional-mu'),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Foto tersimpan',
                          style: poppins.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                          _info.checks.all
                              ? 'Foto ini dipakai di setiap CV Profesional-mu.'
                              : 'Kamu menandai foto ini belum memenuhi semua syarat. Ganti bila ada foto formal dengan jas.',
                          style: poppins.copyWith(
                              fontSize: 13,
                              height: 1.45,
                              color: AuthColors.body)),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        onPressed: _deleting ? null : _delete,
                        style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFB42318),
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 44)),
                        icon: const Icon(Icons.delete_outline, size: 20),
                        label: const Text('Hapus foto'),
                      ),
                    ]),
              ),
            ]),
          ]),
          const SizedBox(height: 14),
        ],
        Text(
            current == null
                ? 'CV Profesional memakai foto formal. Pilih foto setengah badan yang memakai jas atau blazer.'
                : 'Pilih foto baru untuk menggantinya.',
            style: poppins.copyWith(
                fontSize: 13, height: 1.5, color: AuthColors.body)),
        const SizedBox(height: 14),
        const _Card(children: [
          _GuideList(
              title: 'Disarankan',
              items: _recommended,
              icon: Icons.check_circle,
              color: Color(0xFF1B7F3B)),
          SizedBox(height: 14),
          _GuideList(
              title: 'Tidak disarankan',
              items: _avoid,
              icon: Icons.warning_amber_rounded,
              color: Color(0xFFB54708)),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_outline, size: 18, color: AuthColors.body),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                'Foto hanya dipakai di CV Profesional-mu dan tidak dikirim ke REXTRA AI. '
                'Ukuran maksimal 5 MB, minimal 600×800 piksel, format JPG atau PNG.',
                style: poppins.copyWith(
                    fontSize: 12, height: 1.5, color: AuthColors.body)),
          ),
        ]),
      ],
    );
  }

  Widget _crop() {
    final img = _image!;
    final fw = _frameW, fh = _frameW * 4 / 3;
    final cw = img.width * _scale0, ch = img.height * _scale0;
    final maxScale = math.max(1.0, fw / (_scale0 * cvPhotoWidth));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _errorBox(),
        Text('Geser dan perbesar sampai kepala dan bahu pas di bingkai 3:4.',
            style: poppins.copyWith(
                fontSize: 13, height: 1.5, color: AuthColors.body)),
        const SizedBox(height: 14),
        Center(
          child: Container(
            key: const Key('cv-crop'),
            width: fw,
            height: fh,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AuthColors.blue, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: InteractiveViewer(
                transformationController: _ctrl,
                constrained: false,
                minScale: 1,
                maxScale: maxScale,
                boundaryMargin: EdgeInsets.zero,
                child: SizedBox(
                  width: cw,
                  height: ch,
                  child: Image.memory(_bytes!,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      semanticLabel: 'Foto yang dipilih'),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _Card(children: [
          Text('Periksa fotomu',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          _check('cv-check-formal', 'Saya memakai jas/blazer', _formal,
              (v) => setState(() => _formal = v)),
          _check('cv-check-background', 'Latar polos', _background,
              (v) => setState(() => _background = v)),
          _check('cv-check-selfie', 'Bukan selfie', _notSelfie,
              (v) => setState(() => _notSelfie = v)),
        ]),
      ],
    );
  }

  Widget _check(String key, String label, bool value, ValueChanged<bool> on) =>
      CheckboxListTile(
        key: Key(key),
        value: value,
        onChanged: _uploading ? null : (v) => on(v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: poppins.copyWith(fontSize: 14)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE3E6EB)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );
}

class _GuideList extends StatelessWidget {
  const _GuideList(
      {required this.title,
      required this.items,
      required this.icon,
      required this.color});
  final String title;
  final List<String> items;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  poppins.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(t,
                        style: poppins.copyWith(
                            fontSize: 13, height: 1.4, color: AuthColors.ink))),
              ]),
            ),
        ],
      );
}

class _Secondary extends StatelessWidget {
  const _Secondary({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          child: Text(label, textAlign: TextAlign.center),
        ),
      );
}
