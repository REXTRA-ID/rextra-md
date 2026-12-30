import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_job.dart';
import 'cv_format.dart';
import 'job_widgets.dart';
import '../../umur/ai_gate.dart';

/// Menempel teks lowongan untuk dicocokkan dengan satu draf CV. Ditutup
/// dengan `true` bila draf CV berubah.
class JobCheckPage extends ConsumerStatefulWidget {
  const JobCheckPage({super.key, required this.cvId});
  final String cvId;

  @override
  ConsumerState<JobCheckPage> createState() => _JobCheckPageState();
}

class _JobCheckPageState extends ConsumerState<JobCheckPage> {
  final _text = TextEditingController();
  CvJobChecks? _checks;
  String? _loadError;
  String? _error;
  bool _sending = false;
  bool _changed = false;

  /// Dipakai ulang saat mencoba lagi, supaya jatah tidak terpakai dua kali
  /// untuk teks yang sama.
  String? _requestId;
  String _requestText = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final c = await ref.read(cvRepositoryProvider).jobChecks(widget.cvId);
      if (mounted) setState(() => _checks = c);
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    // Counted like the backend: characters, not UTF-16 units.
    if (text.runes.length < cvJobMinText) {
      setState(() => _error =
          'Teksnya terlalu pendek. Tempel bagian kualifikasi dan tugasnya, minimal $cvJobMinText karakter.');
      return;
    }
    FocusScope.of(context).unfocus();
    if (_requestId == null || _requestText != text) {
      _requestId = newRequestId();
      _requestText = text;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    if (!await ensureAiAccess(context, ref) ||
        !mounted ||
        !await ensurePlan(context, ref, PlanFeature.cvJobCheck)) {
      if (mounted) setState(() => _sending = false);
      return;
    }
    try {
      final fit = await ref
          .read(cvRepositoryProvider)
          .checkJob(widget.cvId, _requestId!, text);
      if (!mounted) return;
      _requestId = null;
      _text.clear();
      setState(() => _sending = false);
      await _open(fit.id);
    } on CvException catch (e) {
      if (!mounted) return;
      if (!e.uncertain) _requestId = null;
      setState(() {
        _sending = false;
        _error = e.message;
      });
      if (e.status == 409) await _load();
    }
  }

  Future<void> _open(String checkId) async {
    final exit =
        await context.push<JobFitExit>('/cv/${widget.cvId}/lowongan/$checkId');
    if (!mounted) return;
    _changed = _changed || (exit?.changed ?? false);
    if (exit?.toEditor ?? false) return _leave();
    await _load();
  }

  void _leave() {
    if (GoRouter.of(context).canPop()) {
      context.pop(_changed);
    } else {
      context.go('/cv/${widget.cvId}');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF7F8FA),
          appBar: AuthAppBar(title: 'Cocokkan Lowongan', onBack: _leave),
          body: _loadError != null
              ? PortfolioLoadError(
                  title: 'Cek lowongan belum bisa dimuat',
                  message: _loadError!,
                  onRetry: _load)
              : _checks == null
                  ? const Center(child: CircularProgressIndicator())
                  : _body(_checks!),
        ),
      );

  Widget _body(CvJobChecks c) {
    final small =
        poppins.copyWith(fontSize: 13, height: 1.5, color: AuthColors.body);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        if (c.left > 0) ...[
          const AuthLabel('Teks lowongan'),
          TextField(
            key: const Key('job-text'),
            controller: _text,
            enabled: !_sending,
            minLines: 8,
            maxLines: 14,
            maxLength: cvJobMaxText,
            keyboardType: TextInputType.multiline,
            style: poppins.copyWith(fontSize: 14, height: 1.5),
            decoration: authInputDecoration(
                'Tempel bagian kualifikasi dan tugas dari iklan lowongan.'),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 4),
          Text(
              'Teks ini dibaca REXTRA AI. Alamat email dan nomor telepon di dalamnya disamarkan dulu.',
              style: small),
          if (_error != null) ...[
            const SizedBox(height: 12),
            JobNotice(key: const Key('job-error'), text: _error!, error: true),
          ],
          const SizedBox(height: 16),
          Text(
              'Gratis. Sisa ${c.left} dari ${c.limit} lowongan untuk draf ini.',
              style:
                  poppins.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          AuthPrimaryButton(
              label: 'Cek kecocokan',
              loading: _sending,
              onPressed: _sending ? null : _submit),
          if (_sending) ...[
            const SizedBox(height: 8),
            Semantics(
                liveRegion: true,
                child: Text('Membaca lowongan. Biasanya kurang dari 30 detik.',
                    style: small)),
          ],
        ] else
          const JobNotice(
              text:
                  'Jatah cek lowongan untuk draf ini sudah habis. Hasil di bawah tetap diperbarui setiap kali CV disimpan. Draf CV baru mendapat jatah baru.'),
        if (c.checks.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text('Lowongan yang sudah dicek',
              style:
                  poppins.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (final j in c.checks)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE3E6EB)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: Key('job-${j.id}'),
                  enabled: !_sending,
                  title: Text(j.title,
                      style: poppins.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      [if (j.company.isNotEmpty) j.company, cvDate(j.createdAt)]
                          .join(' · '),
                      style: small),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _open(j.id),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
