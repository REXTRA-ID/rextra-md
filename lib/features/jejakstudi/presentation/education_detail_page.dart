import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../../profil_studi/study_profile.dart' show noSmaMajor;
import '../data/education_repository.dart';
import '../domain/education_models.dart';
import 'providers/jejak_studi_provider.dart';
import 'widgets/js_load.dart';
import 'widgets/js_widgets.dart';

/// Kelompok isian di halaman detail: judul, lalu pasangan label dan nilai.
typedef _Group = (String, List<(String, String)>);

/// Detail satu pendidikan, beserta ubah dan hapus.
class EducationDetailPage extends ConsumerWidget {
  final String id;
  const EducationDetailPage({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(jejakStudiProvider).valueOrNull;
    if (data == null) return jsLoadPage(heading: 'Detail Pendidikan');

    final ongoing = data.ongoing?.id == id ? data.ongoing : null;
    final completed = data.completed.where((c) => c.id == id).firstOrNull;
    final planned = data.planned.where((p) => p.id == id).firstOrNull;
    if (ongoing == null && completed == null && planned == null) {
      return JsPage(
        heading: 'Detail Pendidikan',
        child: RexiMessage(
          pose: RexiPose.kosong,
          title: 'Data pendidikan tidak ditemukan.',
          message: 'Mungkin datanya sudah dihapus.',
          action: SizedBox(
            width: 220,
            child: AuthPrimaryButton(
                label: 'Buka Jejak Studi',
                onPressed: () => context.go('/jejak-studi')),
          ),
        ),
      );
    }

    final (title, groups, editRoute, message, badge) =
        switch ((ongoing, planned)) {
      (final o?, _) => (
          o.title,
          _ongoingGroups(o),
          'ditempuh',
          'Pendidikan yang sedang kamu jalani.',
          const KdPill('Ditempuh'),
        ),
      (_, final p?) => (
          p.title,
          _plannedGroups(p),
          'rencana',
          'Studi yang ingin kamu tempuh. Rencana ini tidak tampil di CV.',
          const KdPill('Rencana', fg: Color(0xFF7A4B00), bg: Color(0xFFFFF0C7)),
        ),
      _ => (
          completed!.title,
          _completedGroups(completed),
          'selesai',
          'Bagian dari riwayat pendidikanmu.',
          const KdPill('Selesai', fg: Color(0xFF0B6B43), bg: Color(0xFFDDF6E9)),
        ),
    };
    void edit() => context.push('/jejak-studi/$editRoute?id=$id');

    return JsPage(
      heading: title,
      message: message,
      bottom: planned == null
          ? AuthPrimaryButton(label: 'Edit Data', onPressed: edit)
          : AuthPrimaryButton(
              label: 'Mulai Studi',
              onPressed: () => startPlannedStudy(context, data, planned)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: badge),
          for (final (i, (name, rows)) in groups.indexed) ...[
            JsSection(name, top: i == 0 ? 16 : 22),
            Reveal(order: i + 1, child: _RowsCard(rows)),
          ],
          const SizedBox(height: 20),
          if (planned != null) ...[
            AuthSecondaryButton(label: 'Edit Data', onPressed: edit),
            const SizedBox(height: 4),
          ],
          TextButton.icon(
            onPressed: () => _confirmDelete(context, ref),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: const Text('Hapus Data'),
            style: TextButton.styleFrom(
              foregroundColor: AuthColors.error,
              minimumSize: const Size(48, 48),
              textStyle: Brand.text(14.5, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  List<_Group> _ongoingGroups(OngoingEducation e) => e.level.isSchool
      ? [
          _school(e.level, e.university, e.program),
          (
            'Masa sekolah',
            [
              ('Kelas Saat Ini', 'Kelas ${e.grade ?? '-'}'),
              ('Mulai Sekolah', e.startDate.label),
              ('Estimasi Kelulusan', e.estimatedGraduation.label),
            ]
          ),
        ]
      : [
          (
            'Tempat studi',
            [
              ('Jenjang Pendidikan', e.level.label),
              ('Nama Perguruan Tinggi', e.university),
              ('Nama Fakultas', e.faculty),
              ('Program Studi', e.program),
            ]
          ),
          (
            'Masa studi',
            [
              ('Tanggal Mulai Perkuliahan', e.startDate.label),
              ('Estimasi Kelulusan', e.estimatedGraduation.label),
              ('IPK Saat Ini', e.gpa == null ? 'Belum ada' : formatGpa(e.gpa!)),
            ]
          ),
          (
            'Semester',
            [
              ('Semester Saat Ini', 'Semester ${e.currentSemester ?? '-'}'),
              (
                'Semester Saat Ini Dimulai',
                e.currentSemesterStart?.label ?? '-'
              ),
              ('Semester Berikutnya', 'Semester ${e.nextSemester ?? '-'}'),
              (
                'Perkiraan Semester Berikutnya Dimulai',
                e.nextSemesterStart?.label ?? '-'
              ),
            ]
          ),
        ];

  _Group _school(EducationLevel level, String school, String major) => (
        'Sekolah',
        [
          ('Jenjang Pendidikan', level.label),
          ('Nama Sekolah', school),
          ('Jurusan', major.isEmpty ? noSmaMajor : major),
        ]
      );

  List<_Group> _plannedGroups(PlannedEducation e) {
    String or(String v) => v.isEmpty ? 'Belum ditentukan' : v;
    return [
      (
        'Tujuan studi',
        [
          ('Jenjang Tujuan', e.level.label),
          ('Perguruan Tinggi Tujuan', or(e.university)),
          ('Program Studi Tujuan', or(e.program)),
        ]
      ),
      (
        'Perkiraan waktu',
        [
          ('Perkiraan Mulai', e.startDate.label),
          ('Perkiraan Selesai', e.endDate.label),
        ]
      ),
    ];
  }

  List<_Group> _completedGroups(CompletedEducation e) {
    if (e.level.isSchool) {
      return [
        _school(e.level, e.university, e.program),
        (
          'Waktu dan hasil',
          [
            ('Bulan Mulai Sekolah', e.startDate.label),
            ('Bulan Kelulusan', e.endDate.label),
            ('Nilai Akhir', e.finalScore ?? '-'),
          ]
        ),
      ];
    }
    if (e.isExchange) {
      return [
        (
          'Program exchange',
          [
            ('Jenis Studi', e.type.label),
            ('Nama Program Exchange', e.exchangeProgram ?? '-'),
            ('Perguruan Tinggi Tujuan', e.hostUniversity ?? '-'),
            ('Negara Tujuan', e.hostCountry ?? '-'),
          ]
        ),
        (
          'Studi asal',
          [
            ('Jenjang Pendidikan Asal', e.level.label),
            ('Nama Perguruan Tinggi Asal', e.university),
            ('Program Studi Asal', e.program),
          ]
        ),
        (
          'Waktu dan hasil',
          [
            ('Bulan Mulai Program', e.startDate.label),
            ('Bulan Selesai Program', e.endDate.label),
            ('Nilai Akhir Program', e.finalScore ?? '-'),
          ]
        ),
      ];
    }
    return [
      (
        'Tempat studi',
        [
          if (e.type != CompletedStudyType.reguler)
            ('Jenis Studi', e.type.label),
          ('Jenjang Pendidikan', e.level.label),
          ('Nama Perguruan Tinggi', e.university),
          ('Nama Fakultas', e.faculty ?? '-'),
          ('Program Studi', e.program),
        ]
      ),
      (
        'Waktu dan hasil',
        [
          ('Bulan Mulai Perkuliahan', e.startDate.label),
          ('Bulan Kelulusan Perkuliahan', e.endDate.label),
          ('Total Semester Ditempuh', '${e.totalSemesters ?? '-'}'),
          ('IPK Final', e.finalGpa == null ? '-' : formatGpa(e.finalGpa!)),
        ]
      ),
    ];
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const DeleteEducationDialog(),
    );
    if (ok != true) return;
    final notifier = ref.read(jejakStudiProvider.notifier);
    try {
      await notifier.delete(id);
      if (context.mounted) context.go('/jejak-studi/berhasil?aksi=hapus');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is EducationException
                ? e.message
                : 'Data belum terhapus. Coba lagi beberapa saat lagi.')));
      }
    }
  }
}

/// Membuka form "Mulai Studi" dari sebuah rencana, atau memberi tahu bila
/// masih ada studi lain yang berjalan.
void startPlannedStudy(
    BuildContext context, EducationData data, PlannedEducation plan) {
  if (data.ongoing != null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Selesaikan dulu pendidikan yang sedang kamu tempuh, '
            'baru mulai studi ini.')));
    return;
  }
  context.push('/jejak-studi/ditempuh?rencana=${plan.id}');
}

class _RowsCard extends StatelessWidget {
  const _RowsCard(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => BrandCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (label, value)) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1, color: Brand.line),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: Brand.text(12.5)),
                      const SizedBox(height: 2),
                      Text(value,
                          style: Brand.text(14.5,
                              color: Brand.ink, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Tombol hapus aktif setelah konfirmasi dicentang. Pop `true` kalau
/// pengguna setuju menghapus.
class DeleteEducationDialog extends StatefulWidget {
  const DeleteEducationDialog({super.key});

  @override
  State<DeleteEducationDialog> createState() => _DeleteEducationDialogState();
}

class _DeleteEducationDialogState extends State<DeleteEducationDialog> {
  bool _agree = false;

  @override
  Widget build(BuildContext context) => JsDialog(
        title: 'Hapus Data Pendidikan',
        children: [
          Text(
              'Data pendidikan ini akan dihapus secara permanen dan tidak dapat dikembalikan',
              style: Brand.text(14)),
          const SizedBox(height: 14),
          CheckboxListTile(
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            horizontalTitleGap: 4,
            activeColor: AuthColors.error,
            tileColor: const Color(0xFFFDE8E8),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Brand.fieldRadius)),
            title: Text('Saya mengerti bahwa data ini akan dihapus permanen',
                style: Brand.text(13, color: Brand.ink)),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _agree ? () => Navigator.of(context).pop(true) : null,
            style: jsDangerStyle,
            child: const Text('Hapus Data'),
          ),
          const SizedBox(height: 10),
          AuthSecondaryButton(
              label: 'Batal',
              onPressed: () => Navigator.of(context).pop(false)),
        ],
      );
}
