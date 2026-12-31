import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/brand.dart';
import '../../core/network/api_client.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../kenalidiri/presentation/kenali_widgets.dart';

/// Fitur yang hasilnya ditulis AI, dengan nama yang dikenal server.
enum AiFeature {
  riasec('riasec'),
  ikigai('ikigai'),
  cvDraft('cv_draft'),
  cvReview('cv_review'),
  activityReview('activity_review'),
  jobCheck('job_check'),
  cvTailor('cv_tailor');

  const AiFeature(this.key);
  final String key;
}

enum AiReportReason {
  harmful('harmful', 'Menyinggung atau berbahaya'),
  wrong('false', 'Salah atau mengada-ada'),
  irrelevant('irrelevant', 'Tidak sesuai dengan dataku'),
  other('other', 'Lainnya');

  const AiReportReason(this.key, this.label);
  final String key;
  final String label;
}

class AiReportException implements Exception {
  const AiReportException(this.message);
  final String message;
}

class AiReportRepository {
  AiReportRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  Future<void> send(
      {required AiFeature feature,
      required String reference,
      required AiReportReason reason,
      required String note,
      required String content}) async {
    final Response res;
    try {
      res = await _dio.post('/ai-reports',
          data: {
            'feature': feature.key,
            'reference': reference,
            'reason': reason.key,
            'note': note,
            'content': content,
          },
          options: Options(validateStatus: (_) => true));
    } on DioException {
      throw const AiReportException('Laporanmu belum terkirim. Periksa koneksi '
          'internetmu, lalu coba lagi.');
    }
    final status = res.statusCode ?? 0;
    if (status >= 200 && status < 300) return;
    final body = res.data;
    // Penolakan 400 ditulis server untuk pengguna.
    final told = status == 400 && body is Map ? body['error'] : null;
    throw AiReportException(told is String && told.isNotEmpty
        ? told
        : 'Laporanmu belum terkirim. Coba lagi sebentar.');
  }
}

final aiReportRepositoryProvider =
    Provider<AiReportRepository>((_) => AiReportRepository());

/// Tombol di bawah setiap hasil AI. [content] adalah teks AI yang tampil,
/// tanpa tulisan pengguna sendiri; tanpa teks, tombolnya tidak tampil.
class AiReportButton extends StatelessWidget {
  const AiReportButton(
      {super.key,
      required this.feature,
      required this.reference,
      required this.content});
  final AiFeature feature;
  final String reference;
  final String content;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ReportSheet(
          feature: feature, reference: reference, content: content),
    );
    if (sent != true) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Laporanmu terkirim. Tim REXTRA akan memeriksanya.')));
  }

  @override
  Widget build(BuildContext context) {
    if (content.trim().isEmpty) return const SizedBox.shrink();
    return Center(
      child: TextButton.icon(
        key: const Key('ai-report'),
        onPressed: () => _open(context),
        style: TextButton.styleFrom(
            foregroundColor: Brand.body,
            minimumSize: const Size(48, 48),
            textStyle: Brand.text(13.5, weight: FontWeight.w600)),
        icon: const Icon(Icons.outlined_flag_rounded, size: 20),
        label: const Text('Laporkan hasil AI'),
      ),
    );
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet(
      {required this.feature, required this.reference, required this.content});
  final AiFeature feature;
  final String reference;
  final String content;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _note = TextEditingController();
  AiReportReason? _reason;
  bool _busy = false;
  String? _reasonError;
  String? _noteError;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    final note = _note.text.trim();
    setState(() {
      _reasonError = reason == null ? 'Pilih alasannya dulu.' : null;
      _noteError = reason == AiReportReason.other && note.isEmpty
          ? 'Tulis dulu apa yang salah.'
          : null;
      _error = null;
    });
    if (reason == null || _noteError != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(aiReportRepositoryProvider).send(
          feature: widget.feature,
          reference: widget.reference,
          reason: reason,
          note: note,
          content: widget.content);
      if (mounted) Navigator.pop(context, true);
    } on AiReportException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  Widget _problem(String text) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Semantics(
            liveRegion: true,
            child: Text(text, style: Brand.text(13, color: AuthColors.error))),
      );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const KdSheetTitle('Laporkan hasil AI'),
            const SizedBox(height: 4),
            Text('Apa yang salah dengan hasil ini?', style: Brand.text(14)),
            const SizedBox(height: 14),
            for (final r in AiReportReason.values) ...[
              KdOption(
                title: r.label,
                selected: _reason == r,
                onTap: _busy
                    ? null
                    : () => setState(() {
                          _reason = r;
                          _reasonError = null;
                          _noteError = null;
                        }),
              ),
              const SizedBox(height: 8),
            ],
            if (_reasonError != null) _problem(_reasonError!),
            const SizedBox(height: 8),
            AuthLabel(_reason == AiReportReason.other
                ? 'Ceritakan yang salah'
                : 'Ceritakan yang salah (opsional)'),
            TextField(
              key: const Key('ai-report-note'),
              controller: _note,
              enabled: !_busy,
              maxLength: 500,
              minLines: 2,
              maxLines: 5,
              style: Brand.text(14.5, color: Brand.ink),
              decoration: authInputDecoration('Tulis bagian yang bermasalah')
                  .copyWith(errorText: _noteError),
              onChanged: (_) {
                if (_noteError != null) setState(() => _noteError = null);
              },
            ),
            const SizedBox(height: 4),
            Text(
                'Teks AI di halaman ini ikut dikirim supaya tim REXTRA bisa '
                'memeriksanya.',
                style: Brand.text(13)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              _problem(_error!),
            ],
            const SizedBox(height: 16),
            AuthPrimaryButton(
                label: 'Kirim laporan', loading: _busy, onPressed: _send),
          ],
        ),
      );
}
