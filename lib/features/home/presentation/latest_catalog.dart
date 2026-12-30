import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../eksplorasi/data/catalog_models.dart';
import '../../eksplorasi/data/exploration_repository.dart';
import '../../portfolio/presentation/portfolio_widgets.dart' show formatDateId;

/// Kegiatan Terkini: lima kegiatan katalog dengan tenggat terdekat (backend
/// sudah menyaring yang tutup dan mengurutkan menurut tenggat).
class LatestCatalog extends ConsumerStatefulWidget {
  const LatestCatalog({super.key});

  @override
  ConsumerState<LatestCatalog> createState() => _LatestCatalogState();
}

class _LatestCatalogState extends ConsumerState<LatestCatalog> {
  static const _max = 5;
  late Future<List<CatalogItem>> _items = _fetch();

  Future<List<CatalogItem>> _fetch() async {
    final page = await ref
        .read(explorationRepositoryProvider)
        .catalog(const CatalogQuery());
    return page.items.take(_max).toList();
  }

  void _retry() {
    final next = _fetch();
    setState(() {
      _items = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CatalogItem>>(
      future: _items,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        final failed = !loading && snap.hasError;
        final items =
            loading || failed ? const <CatalogItem>[] : snap.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 20, right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                        header: true,
                        child:
                            Text('Kegiatan Terkini', style: Brand.title(18))),
                  ),
                  if (items.isNotEmpty)
                    TextButton(
                      onPressed: () => context.push('/eksplorasi/jelajah'),
                      style: TextButton.styleFrom(
                          foregroundColor: Brand.blue,
                          minimumSize: const Size(48, 48)),
                      child: Text('Lihat semua',
                          style: Brand.text(13,
                              color: Brand.blue, weight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            if (loading || items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                    loading
                        ? 'Memuat kegiatan…'
                        : 'Magang, lomba, dan pelatihan yang tenggatnya '
                            'terdekat.',
                    style: Brand.text(13)),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(124) + 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: loading ? 2 : items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => loading
                      ? const _CatalogSkeleton()
                      : _LatestCatalogCard(
                          item: items[i],
                          onTap: () => context
                              .push('/eksplorasi/jelajah/${items[i].id}')),
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: BrandCard(
                  padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
                  child: Row(
                    children: [
                      Rexi(failed ? RexiPose.bingung : RexiPose.cari,
                          height: 78),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                failed
                                    ? 'Kegiatan belum bisa dimuat.'
                                    : 'Belum ada kegiatan dari mitra REXTRA '
                                        'saat ini.',
                                style: Brand.text(14, color: Brand.ink)),
                            if (failed)
                              TextButton.icon(
                                onPressed: _retry,
                                style: TextButton.styleFrom(
                                    foregroundColor: Brand.blue,
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(48, 48)),
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Coba lagi'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LatestCatalogCard extends StatelessWidget {
  const _LatestCatalogCard({required this.item, required this.onTap});
  final CatalogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = item.deadline;
    return SizedBox(
      width: 248,
      child: BrandCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                  color: Brand.tint, borderRadius: BorderRadius.circular(99)),
              child: Text(item.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Brand.text(12,
                      color: Brand.blue, weight: FontWeight.w600)),
            ),
            const SizedBox(height: 10),
            Text(item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Brand.text(15, color: Brand.ink, weight: FontWeight.w600)
                    .copyWith(height: 1.3)),
            if (item.organizer.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(item.organizer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Brand.text(13)),
            ],
            const Spacer(),
            if (d != null)
              Row(
                children: [
                  const Icon(Icons.event_rounded, size: 16, color: Brand.body),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Daftar sampai ${formatDateId(d)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Brand.text(12,
                            color: Brand.ink, weight: FontWeight.w600)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CatalogSkeleton extends StatelessWidget {
  const _CatalogSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: Brand.tint, borderRadius: BorderRadius.circular(6)),
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: 248,
        child: BrandCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(72, 18),
              const SizedBox(height: 12),
              bar(196, 14),
              const SizedBox(height: 8),
              bar(140, 14),
              const Spacer(),
              bar(120, 12),
            ],
          ),
        ),
      ),
    );
  }
}
