import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/brand.dart';
import '../../core/photo/photo_crop.dart';
import '../../core/photo/photo_return.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../club/data/club_repository.dart';
import '../club/presentation/membership_widgets.dart';
import '../jejakstudi/presentation/widgets/js_widgets.dart';
import 'profile_photo.dart';

/// Sama dengan backend.
const profilePhotoSize = 512;

/// Foto profil: lihat, ganti dari galeri atau kamera, atur posisi, dan hapus.
class ProfilePhotoPage extends ConsumerStatefulWidget {
  const ProfilePhotoPage({super.key, this.recover = false});

  /// Aplikasi sempat mati saat memilih foto: ambil kembali fotonya.
  final bool recover;

  @override
  ConsumerState<ProfilePhotoPage> createState() => _ProfilePhotoPageState();
}

class _ProfilePhotoPageState extends ConsumerState<ProfilePhotoPage> {
  PhotoCrop? _crop;
  String? _error;
  bool _picking = false, _saving = false, _deleting = false;

  ProfilePhotoRepository get _repo => ref.read(profilePhotoRepositoryProvider);

  @override
  void initState() {
    super.initState();
    if (widget.recover) _use(ref.read(lostPhotoProvider));
  }

  @override
  void dispose() {
    _crop?.dispose();
    super.dispose();
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<void> _pick({required bool camera}) =>
      _use(() => pickPhotoFor(ref, '/profil/foto', camera: camera));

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
      final crop = await PhotoCrop.open(bytes,
          width: profilePhotoSize,
          height: profilePhotoSize,
          frameWidth: math.min(MediaQuery.sizeOf(context).width - 64, 320));
      if (!mounted) return crop.dispose();
      setState(() => _crop = crop);
    } on PhotoRejected catch (e) {
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _closeCrop() {
    _crop?.dispose();
    setState(() {
      _crop = null;
      _error = null;
    });
  }

  /// Memuat ulang dari server, supaya Profil dan Beranda ikut berganti.
  Future<void> _reload() async {
    ref.invalidate(profilePhotoProvider);
    try {
      await ref.read(profilePhotoProvider.future);
    } catch (_) {
      // Perubahannya sudah tersimpan. Ikon bawaan tampil sampai foto dimuat.
    }
  }

  void _done(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _repo.save(await _crop!.export());
      if (!mounted) return;
      await _reload();
      if (!mounted) return;
      _done('Foto profil diperbarui.');
      popOrGo(context, '/home');
    } on ProfilePhotoException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Foto belum bisa diproses. Coba foto lain.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => JsDialog(title: 'Hapus foto profil?', children: [
        Text(
            'Fotomu dihapus dari REXTRA dan diganti ikon bawaan. '
            'Foto di CV Profesional tidak berubah.',
            style: Brand.text(14)),
        const SizedBox(height: 20),
        FilledButton(
            style: jsDangerStyle,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus')),
        const SizedBox(height: 10),
        AuthSecondaryButton(
            label: 'Batal', onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await _repo.delete();
      if (!mounted) return;
      await _reload();
      if (mounted) _done('Foto profil dihapus.');
    } on ProfilePhotoException catch (e) {
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  bool get _busy => _picking || _saving || _deleting;

  void _leave() {
    if (_saving || _deleting) return;
    if (_crop != null) return _closeCrop();
    popOrGo(context, '/home');
  }

  @override
  Widget build(BuildContext context) {
    final crop = _crop;
    return PopScope(
      canPop: crop == null && !_deleting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AuthAppBar(
            title: crop == null ? 'Foto Profil' : 'Atur Posisi Foto',
            onBack: _leave),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            if (_error != null) PhotoErrorBox(_error!),
            ...crop == null ? _overview() : _cropping(crop),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                children: crop == null
                    ? [
                        AuthPrimaryButton(
                            label: 'Pilih dari galeri',
                            loading: _picking,
                            onPressed:
                                _busy ? null : () => _pick(camera: false)),
                        if (!kIsWeb) ...[
                          const SizedBox(height: 10),
                          AuthSecondaryButton(
                              label: 'Ambil foto',
                              onPressed:
                                  _busy ? null : () => _pick(camera: true)),
                        ],
                      ]
                    : [
                        AuthPrimaryButton(
                            label: 'Simpan foto',
                            loading: _saving,
                            onPressed: _save),
                        const SizedBox(height: 10),
                        AuthSecondaryButton(
                            label: 'Pilih foto lain',
                            onPressed: _saving ? null : _closeCrop),
                      ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _overview() {
    final photo = ref.watch(profilePhotoProvider);
    final current = photo.photo;
    // Gagal memuat tidak sama dengan belum ada foto.
    final failed = photo.hasError && !photo.isLoading;
    return [
      const SizedBox(height: 8),
      Center(
        child: photo.isLoading && current == null
            ? const SizedBox.square(
                dimension: 160,
                child: Center(
                    child: CircularProgressIndicator(
                        semanticsLabel: 'Memuat foto profil')))
            : MembershipAvatar(
                status: ref.watch(membershipStatusProvider).valueOrNull,
                size: 160,
                circle: true,
                photo: current),
      ),
      const SizedBox(height: 14),
      if (failed) ...[
        Text('Foto profilmu belum bisa dimuat.',
            textAlign: TextAlign.center, style: Brand.text(14)),
        Center(
          child: TextButton(
              onPressed: () => ref.invalidate(profilePhotoProvider),
              child: const Text('Coba lagi')),
        ),
      ] else if (current != null)
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(
                foregroundColor: AuthColors.error,
                minimumSize: const Size(0, 48)),
            icon: _deleting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.delete_outline_rounded, size: 20),
            label: const Text('Hapus foto'),
          ),
        ),
      const SizedBox(height: 14),
      const _Note(Icons.lock_outline_rounded,
          'Tampil di Beranda dan Profil. Hanya kamu yang bisa melihatnya.'),
      const _Note(Icons.badge_outlined,
          'Foto di CV Profesional diatur terpisah dan tidak ikut berubah.'),
      const _Note(Icons.image_outlined,
          'JPG atau PNG, minimal $profilePhotoSize×$profilePhotoSize piksel, maksimal 5 MB.'),
    ];
  }

  List<Widget> _cropping(PhotoCrop crop) => [
        Text('Geser dan perbesar sampai wajahmu pas di dalam lingkaran.',
            textAlign: TextAlign.center, style: Brand.text(14)),
        const SizedBox(height: 18),
        Center(
          child: IgnorePointer(
              ignoring: _saving, child: PhotoCropFrame(crop, circle: true)),
        ),
      ];
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: Brand.blue),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Brand.text(13))),
        ]),
      );
}
