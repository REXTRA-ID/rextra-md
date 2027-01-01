import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/photo/photo_crop.dart';
import '../../../core/photo/photo_return.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_models.dart';

/// Aturan foto (spec 5.2), sama dengan backend.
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
  const CvPhotoPage({super.key, this.recover = false});

  /// Aplikasi sempat mati saat memilih foto: ambil kembali fotonya.
  final bool recover;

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
  PhotoCrop? _photo;
  bool _formal = false, _background = false, _notSelfie = false;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (widget.recover && mounted) _use(ref.read(lostPhotoProvider));
    });
  }

  @override
  void dispose() {
    _photo?.dispose();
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

  Future<void> _pick({required bool camera}) =>
      _use(() => pickPhotoFor(ref, '/cv/foto', camera: camera));

  Future<void> _use(Future<Uint8List?> Function() source) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final Uint8List? bytes;
      try {
        bytes = await source();
      } catch (_) {
        _fail(photoPickError);
        return;
      }
      if (bytes == null || !mounted) return;
      final photo = await PhotoCrop.open(bytes,
          width: cvPhotoWidth,
          height: cvPhotoHeight,
          frameWidth: math.min(MediaQuery.sizeOf(context).width - 64, 300));
      if (!mounted) return photo.dispose();
      setState(() {
        _photo = photo;
        _formal = _background = _notSelfie = false;
        _stage = _Stage.crop;
      });
    } on PhotoRejected catch (e) {
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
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
      final png = await _photo!.export();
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

  void _backToOverview() {
    _photo?.dispose();
    setState(() {
      _photo = null;
      _stage = _Stage.overview;
      _error = null;
    });
  }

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
      : PhotoErrorBox(_error!, key: const Key('cv-photo-error'));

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
                'Foto hanya dipakai di CV Profesional-mu dan tidak dikirim ke Rextra AI. '
                'Ukuran maksimal 5 MB, minimal 600×800 piksel, format JPG atau PNG.',
                style: poppins.copyWith(
                    fontSize: 12, height: 1.5, color: AuthColors.body)),
          ),
        ]),
      ],
    );
  }

  Widget _crop() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _errorBox(),
        Text('Geser dan perbesar sampai kepala dan bahu pas di bingkai 3:4.',
            style: poppins.copyWith(
                fontSize: 13, height: 1.5, color: AuthColors.body)),
        const SizedBox(height: 14),
        Center(
          child: PhotoCropFrame(_photo!, key: const Key('cv-crop')),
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
