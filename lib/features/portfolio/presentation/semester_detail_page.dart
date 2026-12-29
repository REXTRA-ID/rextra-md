import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/portfolio_repository.dart';
import 'portfolio_widgets.dart';

/// Isi satu portofolio semester: daftar kegiatan dalam bentuk tabel.
class SemesterDetailPage extends ConsumerStatefulWidget {
  const SemesterDetailPage({super.key, required this.semesterId});
  final String semesterId;

  @override
  ConsumerState<SemesterDetailPage> createState() => _SemesterDetailPageState();
}

enum _Menu { status, delete }

class _SemesterDetailPageState extends ConsumerState<SemesterDetailPage> {
  late Future<PortfolioSemester> _semester;
  bool busy = false;

  PortfolioRepository get _repo => ref.read(portfolioRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _semester = _repo.semester(widget.semesterId);
  }

  void _reload() {
    final f = _repo.semester(widget.semesterId);
    setState(() {
      _semester = f;
    });
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _open(String location) => context.push(location);

  Future<void> _changeStatus(PortfolioSemester s) async {
    final picked = await showModalBottomSheet<SemesterStatus>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text('Ubah Status Portofolio',
                style: poppins.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (final v in SemesterStatus.values)
              ListTile(
                title: Text(v.label, style: poppins),
                trailing: v == s.status
                    ? const Icon(Icons.check_rounded, color: AuthColors.blue)
                    : null,
                onTap: () => Navigator.pop(ctx, v),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || picked == s.status || !mounted) return;
    setState(() => busy = true);
    try {
      await _repo.updateSemester(s.id, s.semester, picked);
      markPortfolioChanged(ref);
      if (mounted) showSavedToast(context, 'Status diperbarui');
    } catch (e) {
      if (mounted) _toast('Gagal mengubah status: $e');
    }
    if (mounted) {
      setState(() => busy = false);
      _reload();
    }
  }

  Future<void> _delete(PortfolioSemester s) async {
    final ok = await confirmDelete(context,
        title: 'Hapus Semester ${s.semester}?',
        body: 'Semua kegiatan di semester ini ikut terhapus dan tidak bisa '
            'dikembalikan.');
    if (!ok || !mounted) return;
    setState(() => busy = true);
    try {
      await _repo.deleteSemester(s.id);
      if (!mounted) return;
      markPortfolioChanged(ref);
      _toast('Portofolio Semester ${s.semester} dihapus');
      popOrGo(context, '/home');
    } catch (e) {
      if (mounted) {
        _toast('Gagal menghapus: $e');
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(portfolioRevisionProvider, (_, __) => _reload());
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/home')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<PortfolioSemester>(
          future: _semester,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return PortfolioLoadError(
                title: 'Portofolio belum bisa dimuat',
                message: '${snap.error}',
                onRetry: _reload,
              );
            }
            final s = snap.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Text('Nama Portofolio',
                    style:
                        poppins.copyWith(fontSize: 13, color: AuthColors.body)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('Semester ${s.semester}',
                            maxLines: 1,
                            style: poppins.copyWith(
                                fontSize: 24, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PortfolioOutlineButton(
                      icon: Icons.create_new_folder_outlined,
                      label: 'Tambah',
                      onPressed: busy
                          ? null
                          : () => _open(
                              '/portofolio/semester/${s.id}/kegiatan/baru'),
                    ),
                    PopupMenuButton<_Menu>(
                      tooltip: 'Opsi portofolio',
                      enabled: !busy,
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (m) => switch (m) {
                        _Menu.status => _changeStatus(s),
                        _Menu.delete => _delete(s),
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: _Menu.status, child: Text('Ubah status')),
                        PopupMenuItem(
                            value: _Menu.delete,
                            child: Text('Hapus semester',
                                style: TextStyle(color: AuthColors.error))),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                    alignment: Alignment.centerLeft,
                    child: SemesterStatusChip(s.status)),
                const SizedBox(height: 20),
                if (s.activities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: PortfolioEmpty(
                      body: 'Tambahkan kegiatan ekstrakurikuler yang kamu '
                          'ikuti untuk karier masa depan.',
                    ),
                  )
                else
                  _ActivityTable(
                    activities: s.activities,
                    onDetail: (a) => _open('/portofolio/kegiatan/${a.id}'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActivityTable extends StatelessWidget {
  const _ActivityTable({required this.activities, required this.onDetail});
  final List<PortfolioActivity> activities;
  final ValueChanged<PortfolioActivity> onDetail;

  @override
  Widget build(BuildContext context) {
    final head = poppins.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
    final cell = poppins.copyWith(fontSize: 13, height: 1.4);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E6EB)),
      ),
      child: Column(
        children: [
          Container(
            color: const Color(0xFFF3F5F8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 6, child: Text('Nama Kegiatan', style: head)),
                const SizedBox(width: 8),
                Expanded(flex: 5, child: Text('Kategori', style: head)),
                const SizedBox(width: 8),
                SizedBox(
                    width: 64,
                    child:
                        Text('Aksi', textAlign: TextAlign.center, style: head)),
              ],
            ),
          ),
          for (final (i, a) in activities.indexed)
            Container(
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(top: BorderSide(color: Color(0xFFEDEFF2))),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(flex: 6, child: Text(a.name, style: cell)),
                  const SizedBox(width: 8),
                  Expanded(
                      flex: 5,
                      child: Text(a.category,
                          style: cell.copyWith(color: AuthColors.body))),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 64,
                    child: FilledButton(
                      onPressed: () => onDetail(a),
                      style: FilledButton.styleFrom(
                        backgroundColor: AuthColors.blue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 36),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        textStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Detail'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
