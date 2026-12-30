import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/external_link.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/portfolio_repository.dart';
import 'activity_quality.dart';
import 'activity_skills.dart';
import 'portfolio_widgets.dart';

/// Detail Kegiatan: ringkasan satu item portofolio.
class ActivityDetailPage extends ConsumerStatefulWidget {
  const ActivityDetailPage({super.key, required this.activityId});
  final String activityId;

  @override
  ConsumerState<ActivityDetailPage> createState() => _ActivityDetailPageState();
}

class _ActivityDetailPageState extends ConsumerState<ActivityDetailPage> {
  late Future<PortfolioActivity> _activity;
  bool deleting = false;

  PortfolioRepository get _repo => ref.read(portfolioRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _activity = _repo.activity(widget.activityId);
  }

  void _reload() {
    final f = _repo.activity(widget.activityId);
    setState(() {
      _activity = f;
    });
  }

  void _edit() =>
      context.push('/portofolio/kegiatan/${widget.activityId}/edit');

  Future<void> _delete(PortfolioActivity a) async {
    final ok = await confirmDelete(context,
        title: 'Hapus kegiatan ini?',
        body: '"${a.name}" akan dihapus dari portofolio dan tidak bisa '
            'dikembalikan.');
    if (!ok || !mounted) return;
    setState(() => deleting = true);
    try {
      await _repo.deleteActivity(a.id);
      if (!mounted) return;
      markPortfolioChanged(ref);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kegiatan dihapus')));
      popOrGo(context, '/portofolio/semester/${a.semesterId}');
    } catch (e) {
      if (!mounted) return;
      setState(() => deleting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(portfolioRevisionProvider, (_, __) => _reload());
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
          title: 'Detail Kegiatan', onBack: () => popOrGo(context, '/home')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<PortfolioActivity>(
          future: _activity,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return PortfolioLoadError(
                title: 'Kegiatan belum bisa dimuat',
                message: '${snap.error}',
                onRetry: _reload,
              );
            }
            final a = snap.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                _DetailCard(activity: a),
                const SizedBox(height: 24),
                AuthPrimaryButton(
                    label: 'Edit Detail Kegiatan',
                    onPressed: deleting ? null : _edit),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: deleting ? null : () => _delete(a),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  label: const Text('Hapus Kegiatan'),
                  style: TextButton.styleFrom(
                    foregroundColor: AuthColors.error,
                    minimumSize: const Size.fromHeight(48),
                    textStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.activity});
  final PortfolioActivity activity;

  static final _label =
      poppins.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
  static final _value = poppins.copyWith(fontSize: 15, height: 1.45);

  Widget _field(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _label),
          const SizedBox(height: 4),
          Text(value, style: _value),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final a = activity;
    final done = a.isDone;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E6EB)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F102A5C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(done ? Icons.check_circle_rounded : Icons.schedule_rounded,
                  size: 18,
                  color:
                      done ? const Color(0xFF17803D) : const Color(0xFFB45309)),
              const SizedBox(width: 6),
              Flexible(
                  child: Text(done ? 'Sudah selesai' : 'Sedang berjalan',
                      style: poppins.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: done
                              ? const Color(0xFF17803D)
                              : const Color(0xFFB45309)))),
            ],
          ),
          const SizedBox(height: 12),
          Text('Nama Kegiatan', style: _label),
          const SizedBox(height: 4),
          Text(a.name,
              style: poppins.copyWith(
                  fontSize: 19, height: 1.35, fontWeight: FontWeight.w700)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFE3E6EB)),
          ),
          _field('Jenis Kegiatan', a.category),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _field('Tanggal Mulai', formatDateId(a.startDate))),
              const SizedBox(width: 12),
              Expanded(
                child: _field(
                    'Tanggal Selesai',
                    a.endDate == null
                        ? 'Belum ditentukan'
                        : formatDateId(a.endDate!)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _field('Peran Kegiatan', a.role),
          if (a.activities.isNotEmpty) ...[
            const SizedBox(height: 16),
            _field('Aktivitas', a.activities),
          ],
          if (a.outcomes.isNotEmpty) ...[
            const SizedBox(height: 16),
            _field('Luaran', a.outcomes),
          ],
          ActivitySkillSummary(activity: a, labelStyle: _label),
          if (a.organization.isNotEmpty) ...[
            const SizedBox(height: 16),
            _field('Organisasi / Penyelenggara', a.organization),
          ],
          if (a.location.isNotEmpty) ...[
            const SizedBox(height: 16),
            _field('Lokasi', a.location),
          ],
          if (a.proofLink.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Tautan Bukti', style: _label),
            const SizedBox(height: 4),
            _ProofLink(a.proofLink),
          ],
          const SizedBox(height: 16),
          Text('Kualitas Item Portofolio', style: _label),
          const SizedBox(height: 4),
          ActivityQualitySummary(activityId: a.id),
        ],
      ),
    );
  }
}

class _ProofLink extends ConsumerWidget {
  const _ProofLink(this.link);
  final String link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () async {
        final opened = await ref
            .read(openExternalProvider)(Uri.parse(link))
            .catchError((_) => false);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Tautan belum bisa dibuka.')));
        }
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(link,
              style: poppins.copyWith(
                  fontSize: 15,
                  color: AuthColors.blue,
                  decoration: TextDecoration.underline,
                  decorationColor: AuthColors.blue)),
        ),
      ),
    );
  }
}
