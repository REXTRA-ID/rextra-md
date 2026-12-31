import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/live/live_updates.dart';
import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../club/data/club_repository.dart';
import '../../kenalidiri/kenalidiri_controller.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../../kenalidiri/presentation/kenalidiri_home_page.dart'
    show MembershipStatusCard;
import '../data/education_repository.dart';
import '../domain/education_models.dart';
import 'education_detail_page.dart';
import 'providers/jejak_studi_provider.dart';
import 'semester_transition_dialog.dart';
import 'widgets/js_load.dart';
import 'widgets/js_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _img = 'assets/images/jejak_studi';

/// Riwayat yang tampil di beranda; selebihnya lewat "Lihat Semua".
const _historyPreview = 2;

final _linkStyle = TextButton.styleFrom(
  foregroundColor: Brand.blue,
  minimumSize: const Size(48, 48),
  padding: const EdgeInsets.symmetric(horizontal: 8),
  textStyle: Brand.text(13.5, weight: FontWeight.w600),
);

/// Halaman utama Jejak Studi: status, riwayat, dan rencana pendidikan.
class JejakStudiHomePage extends ConsumerWidget {
  const JejakStudiHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(jejakStudiProvider).valueOrNull;
    final balance = ref.watch(kenaliDiriProvider).balance;
    ref.listen(liveBalanceProvider, (_, next) {
      if (next != null) {
        ref.read(kenaliDiriProvider.notifier).balanceChanged(next);
      }
    });

    return GuideHost(GuideId.jejakStudi,
        ready: data != null,
        child: JsPage(
          heading: 'Pendidikan tercatat, karier terarah',
          fallback: '/persona/result',
          bottom: data == null
              ? null
              : GuideTarget('studi.tambah',
                  child: AuthSecondaryButton(
                      label: 'Tambah Data',
                      onPressed: () => _showAdd(context, data))),
          child: data == null
              ? const JsLoadState()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MembershipStatusCard(
                        status: ref.watch(membershipStatusProvider).valueOrNull,
                        tokenOwned: balance),
                    if (data.local.isNotEmpty) _LocalNotice(data.local),
                    const JsSection('Status Pendidikan'),
                    Reveal(
                      order: 1,
                      child: GuideTarget('studi.status',
                          child: data.ongoing == null
                              ? const _EmptyStatusCard()
                              : _OngoingCard(education: data.ongoing!)),
                    ),
                    if (data.completed.isNotEmpty) ...[
                      if (data.completed.length > _historyPreview)
                        Padding(
                          padding: const EdgeInsets.only(top: 18, bottom: 4),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const KdSectionTitle('Riwayat Studi'),
                              TextButton(
                                onPressed: () =>
                                    context.push('/jejak-studi/riwayat'),
                                style: _linkStyle,
                                child: const Text('Lihat Semua'),
                              ),
                            ],
                          ),
                        )
                      else
                        const JsSection('Riwayat Studi'),
                      for (final c in data.completed.take(_historyPreview))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: HistoryCard(education: c),
                        ),
                    ],
                    if (data.planned.isNotEmpty) ...[
                      JsSection('Rencana Pendidikan',
                          top: data.completed.isEmpty ? 28 : 16),
                      for (final p in data.planned)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _PlanCard(
                            plan: p,
                            onStart: () => startPlannedStudy(context, data, p),
                          ),
                        ),
                    ],
                    const SizedBox(height: 24),
                    const _ScholarshipCard(),
                  ],
                ),
        ));
  }

  void _showAdd(BuildContext context, EducationData data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const KdSheetTitle('Pilih Jenis Data Pendidikan'),
              const SizedBox(height: 12),
              _AddOption(
                art: Image.asset('$_img/ic_studi_ditempuh.png'),
                title: 'Tambah Pendidikan Ditempuh',
                subtitle:
                    'Untuk mencatat pendidikan yang saat ini masih berjalan',
                onTap: () {
                  Navigator.pop(sheet);
                  if (data.ongoing != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Kamu sudah punya pendidikan yang sedang ditempuh. Edit atau selesaikan dulu status tersebut.'),
                      ),
                    );
                    return;
                  }
                  context.push('/jejak-studi/ditempuh');
                },
              ),
              const SizedBox(height: 12),
              _AddOption(
                art: Image.asset('$_img/ic_studi_selesai.png'),
                title: 'Tambah Pendidikan Diselesaikan',
                subtitle:
                    'Untuk menambahkan pendidikan yang sudah lulus sebagai bagian dari riwayat pendidikan',
                onTap: () {
                  Navigator.pop(sheet);
                  context.push('/jejak-studi/selesai');
                },
              ),
              const SizedBox(height: 12),
              _AddOption(
                art: Image.asset('assets/images/brand/ikon_kompas.webp'),
                title: 'Tambah Rencana Pendidikan',
                subtitle:
                    'Untuk mencatat studi yang ingin kamu tempuh berikutnya',
                onTap: () {
                  Navigator.pop(sheet);
                  context.push('/jejak-studi/rencana');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Satu-satunya kartu bergradasi di halaman ini, saat belum ada status.
class _EmptyStatusCard extends StatelessWidget {
  const _EmptyStatusCard();

  @override
  Widget build(BuildContext context) => BrandCard(
        gradient: Brand.deep,
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Belum ada status pendidikan aktif',
                      style: Brand.title(18, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text('Isi pendidikan yang sedang kamu jalani',
                      style: Brand.text(13, color: Colors.white)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.push('/jejak-studi/ditempuh'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.blue,
                      minimumSize: const Size(120, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      textStyle: Brand.text(14, weight: FontWeight.w600),
                    ),
                    child: const Text('Isi Status'),
                  ),
                ],
              ),
            ),
            if (brandRoomy(context)) ...[
              const SizedBox(width: 12),
              const Rexi(RexiPose.ide, height: 108),
            ],
          ],
        ),
      );
}

class _OngoingCard extends ConsumerWidget {
  final OngoingEducation education;
  const _OngoingCard({required this.education});

  Future<void> _updateStatus(BuildContext context, WidgetRef ref) async {
    final updated = await showDialog<OngoingEducation>(
      context: context,
      builder: (_) => education.level.isSchool
          ? GradeUpdateDialog(education: education)
          : SemesterTransitionDialog(education: education),
    );
    if (updated == null) return;
    try {
      await ref.read(jejakStudiProvider.notifier).saveOngoing(updated);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Status pendidikan diperbarui.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is EducationException
                ? e.message
                : 'Status belum diperbarui. Coba lagi beberapa saat lagi.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = education;
    final now = MonthYear.now();
    final school = e.level.isSchool;
    final notice = e.needsGraduationUpdate(now)
        ? _Notice(
            school
                ? 'Perkiraan lulusmu sudah lewat. Kalau kamu sudah lulus, ketuk Selesaikan Status.'
                : 'Hai Sobat REXTRA! Ini semester terakhirmu. Jika studimu sudah selesai perbarui status untuk menandai kelulusan.',
            urgent: true,
          )
        : e.needsGradeUpdate(now)
            ? const _Notice(
                'Tahun ajaran sudah berganti. Kalau kamu sudah naik kelas, perbarui kelasmu.')
            : e.needsSemesterUpdate(now)
                ? const _Notice(
                    'Hai Sobat REXTRA! Sepertinya sudah berganti semester. Perbarui status untuk menyesuaikan semester terkini',
                  )
                : null;
    final toGraduation = school || e.isFinalSemester;

    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hanya baris ini yang membuka detail; di bawahnya ada tombol lain.
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push('/jejak-studi/detail/${e.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                const BrandIconTile(icon: Icons.school_rounded, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.title, style: Brand.title(16)),
                      const SizedBox(height: 2),
                      Text(e.university, style: Brand.text(13)),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: Brand.blue),
              ]),
            ),
          ),
          if (e.gpa != null) ...[
            const SizedBox(height: 4),
            Align(
                alignment: Alignment.centerLeft,
                child: KdPill('IPK ${formatGpa(e.gpa!)}')),
          ],
          if (notice != null) ...[const SizedBox(height: 12), notice],
          const SizedBox(height: 14),
          _NowAndNext(
            now: _Stage(
              label: school
                  ? 'Kelas Saat Ini'
                  : e.isFinalSemester
                      ? 'Semester Terakhir'
                      : 'Semester Berjalan',
              value: school
                  ? 'Kelas ${e.grade ?? '-'}'
                  : 'Semester ${e.currentSemester ?? '-'}',
              date: school
                  ? 'Sejak ${e.startDate.label}'
                  : e.currentSemesterStart?.label ?? '-',
              current: true,
            ),
            next: _Stage(
              label: 'Target Berikutnya',
              value: toGraduation
                  ? 'Menuju Lulus!'
                  : 'Semester ${e.nextSemester ?? '-'}',
              date: toGraduation
                  ? e.estimatedGraduation.label
                  : e.nextSemesterStart?.label ?? '-',
            ),
          ),
          const SizedBox(height: 16),
          AuthPrimaryButton(
            label: school ? 'Perbarui Kelas' : 'Perbarui Status',
            onPressed: () => _updateStatus(context, ref),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: _linkStyle,
            onPressed: () => context.push('/jejak-studi/selesai?dari=${e.id}'),
            child: const Text('Selesaikan Status'),
          ),
        ],
      ),
    );
  }
}

/// Pengingat di kartu status.
class _Notice extends StatelessWidget {
  final String text;
  final bool urgent;
  const _Notice(this.text, {this.urgent = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: urgent ? const Color(0xFFFDE8E8) : const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.notifications_active_outlined,
                size: 20,
                color: urgent ? AuthColors.error : const Color(0xFF8A5A00)),
            const SizedBox(width: 10),
            Expanded(
                child: Text(text, style: Brand.text(12.5, color: Brand.ink))),
          ],
        ),
      );
}

/// Posisi sekarang dan tujuan berikutnya; bertumpuk di layar sempit.
class _NowAndNext extends StatelessWidget {
  const _NowAndNext({required this.now, required this.next});
  final Widget now;
  final Widget next;

  @override
  Widget build(BuildContext context) {
    if (!brandRoomy(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [now, const SizedBox(height: 8), next],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: now),
          const SizedBox(
            width: 28,
            child:
                Icon(Icons.arrow_forward_rounded, color: Brand.blue, size: 20),
          ),
          Expanded(child: next),
        ],
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  final String label;
  final String value;
  final String date;
  final bool current;
  const _Stage(
      {required this.label,
      required this.value,
      required this.date,
      this.current = false});

  @override
  Widget build(BuildContext context) {
    final soft = current ? Colors.white : Brand.body;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: current ? null : Brand.tint,
        gradient: current ? Brand.pill : null,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Brand.text(11.5, color: soft)),
          const SizedBox(height: 4),
          Text(value,
              style:
                  Brand.title(15, color: current ? Colors.white : Brand.blue)),
          const SizedBox(height: 2),
          Text(date, style: Brand.text(11.5, color: soft)),
        ],
      ),
    );
  }
}

/// Kartu Riwayat Studi, dipakai di halaman utama & daftar riwayat.
class HistoryCard extends StatelessWidget {
  final CompletedEducation education;
  const HistoryCard({super.key, required this.education});

  @override
  Widget build(BuildContext context) {
    final e = education;
    return BrandCard(
      onTap: () => context.push('/jejak-studi/detail/${e.id}'),
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        children: [
          const BrandIconTile(icon: Icons.workspace_premium_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title,
                    style: Brand.text(14,
                        color: Brand.ink, weight: FontWeight.w600)),
                Text(e.subtitle, style: Brand.text(12.5)),
                Text(e.yearRange, style: Brand.text(12.5)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Brand.blue),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final PlannedEducation plan;
  final VoidCallback onStart;
  const _PlanCard({required this.plan, required this.onStart});

  @override
  Widget build(BuildContext context) => BrandCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/jejak-studi/detail/${plan.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  const BrandIconTile(icon: Icons.flag_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(plan.title,
                            style: Brand.text(14,
                                color: Brand.ink, weight: FontWeight.w600)),
                        Text(
                            plan.university.isEmpty
                                ? 'Kampus belum ditentukan'
                                : plan.university,
                            style: Brand.text(12.5)),
                        Text('${plan.startDate.label} - ${plan.endDate.label}',
                            style: Brand.text(12.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Brand.blue),
                ]),
              ),
            ),
            const Divider(height: 1, color: Brand.line),
            TextButton(
                onPressed: onStart,
                style: _linkStyle,
                child: const Text('Mulai Studi')),
          ],
        ),
      );
}

class _ScholarshipCard extends StatelessWidget {
  const _ScholarshipCard();

  @override
  Widget build(BuildContext context) => BrandCard(
        flat: true,
        color: Brand.ice,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const KdSectionTitle('Beasiswa Studi Lanjut'),
                  const SizedBox(height: 4),
                  Text('Akan segera hadir',
                      style: Brand.text(13, color: Brand.ink)),
                ],
              ),
            ),
            if (brandRoomy(context)) const Rexi(RexiPose.sapa, height: 72),
          ],
        ),
      );
}

/// Data versi lama yang belum masuk ke akun. Tidak dibuang diam-diam:
/// pengguna bisa mencoba lagi atau menghapusnya sendiri.
class _LocalNotice extends ConsumerWidget {
  final List<LocalEducation> local;
  const _LocalNotice(this.local);

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => JsDialog(
        title: 'Hapus data lama di HP ini?',
        children: [
          Text(
              'Data yang belum masuk ke akunmu akan hilang. Data yang sudah ada '
              'di akunmu tidak berubah.',
              style: Brand.text(14)),
          const SizedBox(height: 18),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: jsDangerStyle,
              child:
                  const Text('Hapus data lama', textAlign: TextAlign.center)),
          const SizedBox(height: 10),
          AuthSecondaryButton(
              label: 'Batal', onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (ok == true) await ref.read(jejakStudiProvider.notifier).discardLocal();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: BrandCard(
          flat: true,
          color: const Color(0xFFFFF4D6),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Data lama di HP ini belum masuk ke akunmu',
                  style: Brand.text(14,
                      color: Brand.ink, weight: FontWeight.w600)),
              for (final l in local)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                      l.problem == null ? l.title : '${l.title}: ${l.problem}',
                      style: Brand.text(12.5, color: Brand.ink)),
                ),
              Wrap(
                children: [
                  TextButton(
                    style: _linkStyle,
                    onPressed: () => ref.invalidate(jejakStudiProvider),
                    child: const Text('Kirim lagi'),
                  ),
                  TextButton(
                    style: _linkStyle,
                    onPressed: () => _discard(context, ref),
                    child: const Text('Hapus data lama'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _AddOption extends StatelessWidget {
  final Widget art;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AddOption({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => BrandCard(
        flat: true,
        color: Brand.canvas,
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ExcludeSemantics(
                child: SizedBox(width: 56, height: 52, child: art)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Brand.text(14,
                          color: Brand.ink, weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Brand.text(12.5)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Daftar semua Riwayat Studi ("Lihat Semua").
class EducationHistoryPage extends ConsumerWidget {
  const EducationHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const heading = 'Riwayat Studi';
    const message = 'Semua pendidikan yang sudah kamu selesaikan.';
    final list = ref.watch(jejakStudiProvider).valueOrNull?.completed;
    if (list == null) return jsLoadPage(heading: heading, message: message);
    return JsPage(
      heading: heading,
      message: message,
      child: list.isEmpty
          ? const RexiMessage(
              pose: RexiPose.kosong,
              title: 'Belum ada riwayat studi',
              message: 'Tambahkan pendidikan yang sudah kamu selesaikan lewat '
                  'Tambah Data di Jejak Studi.')
          : Column(children: [
              for (final (i, e) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Reveal(order: i, child: HistoryCard(education: e)),
                ),
            ]),
    );
  }
}
