import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/presentation/widgets/auth_kit.dart';

/// Fitur yang bisa dibatasi per paket. Nilainya kunci hak akses di server
/// (`internal/modules/access`).
enum PlanFeature {
  kenaliDiri('kenali_diri.career_profile.start.execute'),
  cvDraft('cv_generator.draft.create'),
  cvReview('cv_generator.quality.execute'),
  cvJobCheck('cv_generator.job_check.execute'),
  cvTailored('cv_generator.tailored.create'),
  activityReview('portofolio.activity_quality.execute'),
  publicProfile('portofolio.public_profile.publish'),
  careerPlan('rencana_karier.plan.create'),
  activityTrack('eksplorasi.activity.create');

  const PlanFeature(this.key);
  final String key;
}

/// Fitur yang tidak termasuk paket pengguna. [plans] adalah paket dijual yang
/// membukanya, dari yang termurah; kosong bila belum ada.
class PlanBlock {
  const PlanBlock({required this.message, this.plans = const []});
  final String message;
  final List<String> plans;
}

/// Hak akses paket dari `/access`. Server yang memutuskan: tanpa jawaban,
/// fiturnya dianggap terbuka dan server menolak permintaannya bila perlu.
class PlanAccessRepository {
  PlanAccessRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  /// Jawaban yang lambat tidak boleh menahan pengguna di depan formulir.
  static const _patience = Duration(seconds: 4);

  /// Kunci yang sudah dijawab terbuka, supaya tidak ditanyakan berulang.
  final _open = <String>{};

  bool isOpen(PlanFeature f) => _open.contains(f.key);

  /// Null bila fitur boleh dipakai. Yang tertutup selalu ditanyakan lagi,
  /// karena pengguna bisa baru saja membeli paket.
  Future<PlanBlock?> blockOf(PlanFeature f) async {
    if (isOpen(f)) return null;
    final Object? body;
    try {
      body = (await _dio.get('/access').timeout(_patience)).data;
    } catch (_) {
      return null;
    }
    final list = body is Map ? body['data'] : null;
    if (list is! List) return null;
    PlanBlock? block;
    for (final s in list) {
      if (s is! Map) continue;
      if (s['allowed'] != false) {
        _open.add('${s['key']}');
      } else if (s['key'] == f.key) {
        block = PlanBlock(message: '${s['message'] ?? ''}', plans: [
          for (final p in (s['plans'] as List? ?? const [])) '$p',
        ]);
      }
    }
    return block;
  }
}

final planAccessProvider =
    Provider<PlanAccessRepository>((_) => PlanAccessRepository());

/// Membungkus halaman yang membuat sesuatu yang baru: paket dicek sebelum
/// pengguna mengisi apa pun.
class PlanGate extends ConsumerStatefulWidget {
  const PlanGate(
      {super.key,
      required this.feature,
      required this.fallback,
      required this.child});
  final PlanFeature feature;

  /// Tujuan tombol kembali bila tidak ada halaman sebelumnya.
  final String fallback;
  final Widget child;

  @override
  ConsumerState<PlanGate> createState() => _PlanGateState();
}

class _PlanGateState extends ConsumerState<PlanGate> {
  late bool _checked = ref.read(planAccessProvider).isOpen(widget.feature);
  PlanBlock? _block;

  @override
  void initState() {
    super.initState();
    if (!_checked) _check();
  }

  Future<void> _check() async {
    final block = await ref.read(planAccessProvider).blockOf(widget.feature);
    if (mounted) {
      setState(() {
        _block = block;
        _checked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    void back() => popOrGo(context, widget.fallback);
    if (!_checked) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AuthAppBar(onBack: back),
        body: const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Memuat')),
      );
    }
    final block = _block;
    if (block == null) return widget.child;
    return PlanBlockPage(block: block, onBack: back, onReturned: _check);
  }
}

/// Untuk tombol di halaman yang isinya tetap bisa dibaca tanpa paket. True
/// bila permintaan boleh dikirim.
Future<bool> ensurePlan(
    BuildContext context, WidgetRef ref, PlanFeature feature) async {
  final repo = ref.read(planAccessProvider);
  final block = await repo.blockOf(feature);
  if (block == null) return true;
  if (!context.mounted) return false;
  final navigator = Navigator.of(context);
  final ok = await navigator.push<bool>(MaterialPageRoute(
      builder: (_) => _PlanBlockRoute(
          block: block,
          check: () => repo.blockOf(feature),
          onDone: navigator.pop)));
  return ok ?? false;
}

class _PlanBlockRoute extends StatefulWidget {
  const _PlanBlockRoute(
      {required this.block, required this.check, required this.onDone});
  final PlanBlock block;
  final Future<PlanBlock?> Function() check;
  final void Function(bool) onDone;

  @override
  State<_PlanBlockRoute> createState() => _PlanBlockRouteState();
}

class _PlanBlockRouteState extends State<_PlanBlockRoute> {
  late PlanBlock _block = widget.block;

  @override
  Widget build(BuildContext context) => PlanBlockPage(
      block: _block,
      onBack: () => widget.onDone(false),
      onReturned: () async {
        final b = await widget.check();
        if (!mounted) return;
        if (b == null) return widget.onDone(true);
        setState(() => _block = b);
      });
}

/// Menjelaskan paket mana yang membuka fiturnya.
class PlanBlockPage extends StatelessWidget {
  const PlanBlockPage(
      {super.key,
      required this.block,
      required this.onBack,
      required this.onReturned});
  final PlanBlock block;
  final VoidCallback onBack;

  /// Dipanggil sepulang dari halaman paket; mungkin paketnya sudah dibeli.
  final VoidCallback onReturned;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AuthAppBar(title: 'Rextra Club', onBack: onBack),
        body: SafeArea(
          top: false,
          child: AuthStatusView(
            art: const ExcludeSemantics(
                child: Icon(Icons.lock_outline_rounded,
                    size: 72, color: AuthColors.hint)),
            title: 'Belum termasuk paketmu',
            body: Text('${block.message} Data yang sudah kamu buat tetap bisa '
                'kamu buka.'),
            actions: [
              if (block.plans.isEmpty)
                AuthPrimaryButton(label: 'Kembali', onPressed: onBack)
              else ...[
                AuthPrimaryButton(
                    label: 'Lihat Paket',
                    onPressed: () async {
                      await context.push('/club/plans');
                      onReturned();
                    }),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: AuthColors.blue,
                        textStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    onPressed: onBack,
                    child: const Text('Kembali'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}
