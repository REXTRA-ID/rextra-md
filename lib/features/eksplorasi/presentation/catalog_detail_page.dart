import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/external_link.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/catalog_models.dart';
import '../data/exploration_repository.dart';
import 'jelajah_page.dart';

/// Detail satu kegiatan Jelajah Kegiatan, lalu "Pantau kegiatan ini" yang
/// membuka formulir Pantau Kegiatan terisi.
class CatalogDetailPage extends ConsumerStatefulWidget {
  const CatalogDetailPage({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<CatalogDetailPage> createState() => _CatalogDetailPageState();
}

class _CatalogDetailPageState extends ConsumerState<CatalogDetailPage> {
  late Future<CatalogItem> _item = _fetch();

  Future<CatalogItem> _fetch() =>
      ref.read(explorationRepositoryProvider).catalogItem(widget.itemId);

  void _reload() {
    final f = _fetch()..ignore();
    setState(() {
      _item = f;
    });
  }

  Future<void> _openLink(String link) async {
    final uri = Uri.tryParse(link);
    final ok = uri != null && await ref.read(openExternalProvider)(uri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tautan tidak bisa dibuka.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(explorationRevisionProvider, (_, __) => _reload());
    return FutureBuilder<CatalogItem>(
      future: _item,
      builder: (context, snap) {
        final it = snap.data;
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AuthAppBar(
              title: 'Detail Kegiatan',
              onBack: () => popOrGo(context, '/eksplorasi/jelajah')),
          body: SafeArea(
            top: false,
            child: switch (snap) {
              _ when snap.connectionState != ConnectionState.done =>
                const Center(child: CircularProgressIndicator()),
              _ when snap.hasError => PortfolioLoadError(
                  title: 'Kegiatan belum bisa dimuat',
                  message: '${snap.error}',
                  onRetry: _reload),
              _ => _body(it!),
            },
          ),
          bottomNavigationBar: it == null || snap.hasError
              ? null
              : SafeArea(
                  minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: _action(it)),
        );
      },
    );
  }

  Widget _action(CatalogItem it) {
    final tracked = it.trackedActivityId;
    if (tracked != null) {
      return AuthPrimaryButton(
          label: 'Lihat di Pantau Kegiatan',
          onPressed: () => context.push('/eksplorasi/$tracked'));
    }
    if (it.isClosed) {
      return const AuthPrimaryButton(
          label: 'Pendaftaran sudah ditutup', onPressed: null);
    }
    return AuthPrimaryButton(
        label: 'Pantau kegiatan ini',
        onPressed: () => context.push(
            Uri(path: '/eksplorasi/tambah', queryParameters: {'katalog': it.id})
                .toString()));
  }

  Widget _body(CatalogItem it) {
    final place = [it.city, it.province].where((s) => s.isNotEmpty).join(', ');
    final start = it.startDate, end = it.endDate;
    final rows = <(String, String)>[
      ('Jenis Kegiatan', it.type),
      if (it.mode != null) ('Mode Pelaksanaan', it.mode!.label),
      if (it.workScheme != null) ('Skema Kerja', it.workScheme!.label),
      if (place.isNotEmpty) ('Lokasi', place),
      if (it.cost != null) ('Biaya Program', it.cost!.label),
      if (it.compensation != null)
        ('Kompensasi Program', it.compensation!.label),
      if (it.duration != null) ('Durasi', it.duration!.label),
      if (it.deadline != null)
        ('Pendaftaran sampai', formatDateId(it.deadline!)),
      if (start != null || end != null)
        (
          'Pelaksanaan',
          [start, end].whereType<DateTime>().map(formatDateId).join(' – ')
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          CatalogPill(it.group.isEmpty ? it.type : it.group,
              color: AuthColors.blue, background: const Color(0xFFE8F0FF)),
          if (it.isClosed)
            const CatalogPill('Pendaftaran ditutup',
                color: Color(0xFFB42318), background: Color(0xFFFDECEC)),
        ]),
        const SizedBox(height: 10),
        Text(it.title,
            style: poppins.copyWith(
                fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
        if (it.organizer.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(it.organizer,
              style: poppins.copyWith(fontSize: 14, color: AuthColors.body)),
        ],
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7F9FC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE3E6EB)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Column(
            children: [
              for (final (k, v) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(k,
                            style: poppins.copyWith(
                                fontSize: 13, color: AuthColors.body)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 6,
                        child: Text(v,
                            style: poppins.copyWith(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (it.description.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Tentang kegiatan',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(it.description,
              style: poppins.copyWith(
                  fontSize: 14, height: 1.6, color: AuthColors.body)),
        ],
        if (it.link.isNotEmpty) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: PortfolioOutlineButton(
                icon: Icons.open_in_new_rounded,
                label: 'Buka situs penyelenggara',
                onPressed: () => _openLink(it.link)),
          ),
        ],
        if (it.hasSelection &&
            it.trackedActivityId == null &&
            !it.isClosed) ...[
          const SizedBox(height: 16),
          Text(
              it.deadline == null
                  ? 'Kegiatan ini punya proses seleksi. Saat dipantau, tahap '
                      'seleksinya ikut dicatat.'
                  : 'Kegiatan ini punya proses seleksi. Saat dipantau, tahap '
                      'seleksinya ikut dicatat dan tenggat pendaftarannya '
                      'muncul di Tenggat terdekat.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
        ],
      ],
    );
  }
}
