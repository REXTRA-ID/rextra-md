import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../akses/plan_access.dart';
import '../../../core/utils/external_link.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../umur/ai_gate.dart';
import '../data/portfolio_repository.dart';
import 'portfolio_widgets.dart';

/// Mengatur halaman yang bisa dibuka siapa pun lewat tautan. Perubahan baru
/// berlaku setelah disimpan; mematikan profil berlaku saat itu juga.
class PublicProfilePage extends ConsumerStatefulWidget {
  const PublicProfilePage({super.key});

  @override
  ConsumerState<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends ConsumerState<PublicProfilePage> {
  final _headline = TextEditingController();

  /// Yang tersimpan di server, dan yang sedang diatur.
  PublicProfile? _saved;
  late PublicProfile _draft;
  Object? _error;
  bool _busy = false;

  PortfolioRepository get _repo => ref.read(portfolioRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _headline.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      _show(await _repo.publicProfile());
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _show(PublicProfile p, {bool keepDraft = false}) {
    if (!mounted) return;
    setState(() {
      _saved = p;
      if (keepDraft) return;
      _draft = p;
      _headline.text = p.headline;
    });
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _write(Future<PublicProfile> Function() write, String done,
      {bool keepDraft = false}) async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      _show(await write(), keepDraft: keepDraft);
      if (mounted) _toast(done);
    } catch (e) {
      if (mounted) _toast(portfolioError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  PublicProfile get _edited => _draft.copyWith(headline: _headline.text.trim());

  Future<void> _share() async {
    if (_draft.activityIds.isEmpty) {
      _toast('Pilih minimal satu kegiatan untuk ditampilkan.');
      return;
    }
    if (!await ensureAiAccess(context, ref, copy: AgeCopy.publicProfile) ||
        !mounted) {
      return;
    }
    final already = _saved!.enabled;
    if (!already &&
        (!await ensurePlan(context, ref, PlanFeature.publicProfile) ||
            !mounted)) {
      return;
    }
    await _write(() => _repo.savePublicProfile(_edited.copyWith(enabled: true)),
        already ? 'Profil publik diperbarui' : 'Profil publik aktif');
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AuthColors.error),
                child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _stop() async {
    if (await _confirm(
            'Berhenti membagikan?',
            'Tautannya langsung tidak bisa dibuka. Pilihanmu tetap tersimpan.',
            'Berhenti') &&
        mounted) {
      await _write(
          () => _repo.savePublicProfile(_edited.copyWith(enabled: false)),
          'Profil publik dimatikan');
    }
  }

  Future<void> _replaceLink() async {
    if (await _confirm(
            'Ganti tautan?',
            'Tautan lama berhenti berlaku untuk semua orang yang sudah menerimanya.',
            'Ganti') &&
        mounted) {
      await _write(_repo.newPublicLink, 'Tautan baru siap dibagikan',
          keepDraft: true);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _saved!.url));
    if (mounted) _toast('Tautan disalin');
  }

  Future<void> _open() async {
    final ok = await ref
        .read(openExternalProvider)(Uri.parse(_saved!.url))
        .catchError((_) => false);
    if (!ok && mounted) _toast('Tautan belum bisa dibuka.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
          title: 'Profil Publik',
          onBack: () => popOrGo(context, '/home?tab=portofolio')),
      body: SafeArea(
        top: false,
        child: _saved != null
            ? _body(_saved!)
            : _error == null
                ? const Center(child: CircularProgressIndicator())
                : PortfolioLoadError(
                    title: 'Profil publik belum bisa dimuat',
                    message: portfolioError(_error!),
                    onRetry: _load),
      ),
    );
  }

  static final _h = poppins.copyWith(fontSize: 17, fontWeight: FontWeight.w700);
  static final _p =
      poppins.copyWith(fontSize: 13, height: 1.5, color: AuthColors.body);

  Widget _body(PublicProfile saved) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          if (saved.enabled)
            ..._linkCard(saved)
          else ...[
            Text('Belum dibagikan', style: _h),
            const SizedBox(height: 4),
            Text(
                'Pilih isinya, lalu aktifkan untuk mendapat tautan yang bisa dibuka siapa pun tanpa login.',
                style: _p),
          ],
          const SizedBox(height: 28),
          const AuthLabel('Kalimat pembuka (opsional)'),
          TextField(
            key: const Key('public-headline'),
            controller: _headline,
            enabled: !_busy,
            maxLength: 120,
            minLines: 1,
            maxLines: 3,
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
            decoration: authInputDecoration(
                'Contoh: Mahasiswa Informatika, fokus backend'),
          ),
          const SizedBox(height: 16),
          Text('Kegiatan yang ditampilkan', style: _h),
          const SizedBox(height: 4),
          Text(
              'Nama, peran, waktu, tulisan, dan skill dari kegiatan ini tampil. Kegiatan baru tidak ikut tampil sampai kamu mencentangnya.',
              style: _p),
          const SizedBox(height: 4),
          if (saved.activities.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Belum ada kegiatan di Portofoliomu.',
                  style: poppins.copyWith(fontSize: 14)),
            ),
          for (final a in saved.activities)
            CheckboxListTile(
              value: _draft.activityIds.contains(a.id),
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _draft = _draft.copyWith(
                      activityIds: v == true
                          ? {..._draft.activityIds, a.id}
                          : ({..._draft.activityIds}..remove(a.id)))),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: AuthColors.blue,
              title: Text(a.name,
                  style: poppins.copyWith(
                      fontSize: 14.5, fontWeight: FontWeight.w500)),
              subtitle: Text(a.detail, style: _p),
            ),
          const SizedBox(height: 20),
          Text('Tampilkan juga', style: _h),
          _switch('Pendidikan', 'Kampus, jurusan, dan tahun. IPK tidak tampil.',
              _draft.showEducation, (v) => _draft.copyWith(showEducation: v)),
          _switch(
              'Tautan profesional',
              'LinkedIn, GitHub, dan tautan lain di profilmu.',
              _draft.showLinks,
              (v) => _draft.copyWith(showLinks: v)),
          _switch(
              'Bukti kegiatan',
              'Pastikan dokumennya tidak memuat data pribadi, misalnya NIK.',
              _draft.showProof,
              (v) => _draft.copyWith(showProof: v)),
          const SizedBox(height: 16),
          Text(
              'Nomor HP, email, dan tanggal lahir di akunmu tidak pernah tampil. Periksa lagi tulisan di kegiatanmu, karena isinya tampil apa adanya.',
              style: _p),
          const SizedBox(height: 20),
          AuthPrimaryButton(
              label: saved.enabled ? 'Simpan Perubahan' : 'Aktifkan Tautan',
              loading: _busy,
              onPressed: _share),
          if (saved.enabled)
            TextButton(
              onPressed: _busy ? null : _stop,
              style: _linkStyle(AuthColors.error),
              child: const Text('Berhenti Membagikan'),
            ),
        ],
      );

  static ButtonStyle _linkStyle(Color color) => TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
            fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w600),
      );

  Widget _switch(String title, String detail, bool value,
          PublicProfile Function(bool) change) =>
      SwitchListTile(
        value: value,
        onChanged: _busy ? null : (v) => setState(() => _draft = change(v)),
        contentPadding: EdgeInsets.zero,
        activeTrackColor: AuthColors.blue,
        title: Text(title,
            style:
                poppins.copyWith(fontSize: 14.5, fontWeight: FontWeight.w500)),
        subtitle: Text(detail, style: _p),
      );

  List<Widget> _linkCard(PublicProfile saved) => [
        Text('Profilmu bisa dibuka lewat tautan ini', style: _h),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: const Color(0xFFF3F5F8),
              borderRadius: BorderRadius.circular(10)),
          child: SelectableText(saved.url,
              style: poppins.copyWith(fontSize: 13.5, height: 1.5)),
        ),
        const SizedBox(height: 12),
        AuthPrimaryButton(
            label: 'Salin Tautan', onPressed: _busy ? null : _copy),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: _busy ? null : _open,
              style: _linkStyle(AuthColors.blue),
              child: const Text('Lihat Halaman')),
          TextButton(
              onPressed: _busy ? null : _replaceLink,
              style: _linkStyle(AuthColors.blue),
              child: const Text('Ganti Tautan')),
        ]),
      ];
}
