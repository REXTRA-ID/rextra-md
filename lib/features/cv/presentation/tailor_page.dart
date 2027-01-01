import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../../club/data/checkout_repository.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_job.dart';
import '../domain/cv_tailor.dart';
import 'cv_ai_widgets.dart';
import 'cv_format.dart';
import 'job_widgets.dart';

enum _Stage { loading, form, working, failed }

/// Membuat versi CV untuk satu lowongan: periksa posisinya, lalu bayar.
class TailorPage extends ConsumerStatefulWidget {
  const TailorPage(
      {super.key,
      required this.cvId,
      required this.checkId,
      this.position = 0});
  final String cvId, checkId;
  final int position;

  @override
  ConsumerState<TailorPage> createState() => _TailorPageState();
}

class _TailorPageState extends ConsumerState<TailorPage> {
  final _formKey = GlobalKey<FormState>();
  final _target = TextEditingController();
  _Stage _stage = _Stage.loading;
  String? _loadError;
  CvJobFit? _fit;
  int? _balance;
  CvException? _failure;

  /// Dipakai ulang saat mencoba lagi, supaya token terpotong sekali saja.
  String? _requestId;
  String _requestTarget = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  Future<int?> _readBalance() => ref
      .read(checkoutRepositoryProvider)
      .tokenBalance()
      .then<int?>((v) => v)
      .catchError((_) => null);

  Future<void> _load() async {
    setState(() {
      _stage = _Stage.loading;
      _loadError = null;
    });
    try {
      final balance = _readBalance();
      final fit = await ref
          .read(cvRepositoryProvider)
          .jobFit(widget.cvId, widget.checkId, position: widget.position);
      _balance = await balance;
      if (!mounted) return;
      final name = fit.position < fit.positions.length
          ? fit.positions[fit.position]
          : '';
      _target.text = name.trim();
      setState(() {
        _fit = fit;
        _stage = _Stage.form;
      });
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _topUp() async {
    await context.push('/token');
    final balance = await _readBalance();
    if (!mounted) return;
    setState(() {
      _balance = balance;
      _stage = _Stage.form;
    });
  }

  Future<void> _submit() async {
    if (!validateAndReveal(_formKey)) return;
    FocusScope.of(context).unfocus();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gunakan $cvTailorCost token?'),
        content: const Text(
            'Rextra AI akan membuat CV baru untuk lowongan ini. Token hanya '
            'terpotong jika versinya berhasil dibuat.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Gunakan $cvTailorCost token')),
        ],
      ),
    );
    if (yes == true && mounted) await _make();
  }

  Future<void> _make() async {
    final target = _target.text.trim();
    if (_requestId == null || _requestTarget != target) {
      _requestId = newRequestId();
      _requestTarget = target;
    }
    setState(() {
      _stage = _Stage.working;
      _failure = null;
    });
    try {
      final doc = await ref.read(cvRepositoryProvider).tailorJob(
          widget.cvId, widget.checkId,
          requestId: _requestId!,
          position: widget.position,
          targetPosition: target);
      // A new stage: the source CV's pages are finished.
      if (mounted) context.go('/cv/${doc.id}/perubahan');
    } on CvException catch (e) {
      if (!mounted) return;
      setState(() {
        _failure = e;
        _stage = _Stage.failed;
        if (e.insufficientTokens) _balance = e.balance;
        if (!e.uncertain && e.status != 503) _requestId = null;
      });
    }
  }

  void _leave() =>
      popOrGo(context, '/cv/${widget.cvId}/lowongan/${widget.checkId}');

  @override
  Widget build(BuildContext context) {
    final working = _stage == _Stage.working;
    return PopScope(
      canPop: !working,
      child: Scaffold(
        appBar: AuthAppBar(
            title: 'Versi Lowongan', onBack: working ? null : _leave),
        body: _loadError != null
            ? PortfolioLoadError(
                title: 'Lowongan belum bisa dimuat',
                message: _loadError!,
                onRetry: _load)
            : switch (_stage) {
                _Stage.loading =>
                  const Center(child: CircularProgressIndicator()),
                _Stage.working =>
                  const CvWorking(title: 'Menyusun versi untuk lowongan ini…'),
                _Stage.failed => CvFailed(
                    failure: _failure!,
                    title: _failure!.code == 'no_changes'
                        ? 'Tidak ada yang perlu diubah'
                        : _failure!.uncertain
                            ? 'Versi CV belum diterima'
                            : 'Versi CV belum dibuat',
                    backLabel: 'Kembali',
                    onRetry: _make,
                    onTopUp: _topUp,
                    onBack: () => setState(() => _stage = _Stage.form)),
                _Stage.form => _form(_fit!),
              },
      ),
    );
  }

  Widget _form(CvJobFit f) {
    final enough = _balance == null || _balance! >= cvTailorCost;
    final body =
        poppins.copyWith(fontSize: 14, height: 1.5, color: AuthColors.body);
    return Form(
      key: _formKey,
      child: FormScroll(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          Text([f.title, if (f.company.isNotEmpty) f.company].join(' · '),
              style: body),
          const SizedBox(height: 4),
          Text('CV baru yang menonjolkan pengalamanmu untuk lowongan ini',
              style: poppins.copyWith(
                  fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          for (final t in const [
            'Ringkasan dan poin kegiatan ditulis ulang dari datamu sendiri.',
            'Kegiatan yang tidak terkait bisa disembunyikan. Kamu bisa menampilkannya lagi.',
            'Skill yang belum terlihat di datamu tidak ditambahkan.',
            'CV yang sekarang tidak berubah.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.check_rounded,
                      size: 20, color: AuthColors.blue),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(t,
                        style: poppins.copyWith(fontSize: 14, height: 1.5))),
              ]),
            ),
          if (f.languageDiffers) ...[
            const SizedBox(height: 6),
            JobNotice(
                key: const Key('tailor-language'),
                warn: true,
                text:
                    'Lowongan ini berbahasa ${cvLanguageLabel(f.language)}, tetapi versi ini tetap memakai bahasa CV-mu yang sekarang. Untuk CV berbahasa ${cvLanguageLabel(f.language)}, buat draf baru dalam bahasa itu.'),
          ],
          const SizedBox(height: 14),
          const AuthLabel('Posisi yang ditulis di CV'),
          TextFormField(
            key: const Key('tailor-target'),
            controller: _target,
            maxLength: 150,
            decoration: authInputDecoration('Contoh: Data Analyst'),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Isi posisi yang kamu lamar' : null,
          ),
          const SizedBox(height: 12),
          Text(
              _balance == null
                  ? 'Biaya: $cvTailorCost token'
                  : 'Biaya: $cvTailorCost token · Saldo kamu: $_balance token',
              key: const Key('tailor-cost'),
              style:
                  poppins.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text('Sudah termasuk 3 penilaian AI untuk versi ini.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 12),
          if (enough)
            AuthPrimaryButton(label: 'Buat Versi CV', onPressed: _submit)
          else ...[
            Text('Token belum cukup untuk membuat versi ini.',
                style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
            const SizedBox(height: 8),
            AuthPrimaryButton(label: 'Top Up Token', onPressed: _topUp),
          ],
        ],
      ),
    );
  }
}
