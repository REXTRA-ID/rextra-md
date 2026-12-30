/// Versi CV untuk satu lowongan: apa yang diubah AI dan cara membatalkannya.
library;

import 'cv_models.dart';

String _s(Object? v) => v == null ? '' : '$v';
List<Map> _maps(Object? v) =>
    v is List ? v.whereType<Map>().toList() : const [];

/// Biaya satu versi CV untuk satu lowongan (token).
const cvTailorCost = 4;

/// Batas poin per kegiatan, sama dengan editor dan backend.
const cvMaxBullets = 6;

class CvJobChange {
  /// Id kegiatan, atau `summary` untuk ringkasan.
  final String activityId;
  final String title;

  /// Kosong berarti poin baru (kecuali untuk ringkasan).
  final String before;
  final String after;
  const CvJobChange(
      {required this.activityId,
      this.title = '',
      this.before = '',
      required this.after});

  bool get isSummary => activityId == 'summary';
  bool get isNew => !isSummary && before.trim().isEmpty;

  factory CvJobChange.fromJson(Map j) => CvJobChange(
        activityId: _s(j['activity_id']),
        title: _s(j['title']),
        before: _s(j['before']),
        after: _s(j['after']),
      );
}

/// Lowongan yang menjadi dasar satu versi CV.
class CvJob {
  final String checkId, company;
  final List<CvJobChange> changes;

  /// Id kegiatan yang tidak ditampilkan lagi, dan yang baru ditampilkan.
  final List<String> turnedOff, turnedOn;

  /// Usulan AI yang ditolak pemeriksaan fakta.
  final int rejected;
  const CvJob({
    this.checkId = '',
    this.company = '',
    this.changes = const [],
    this.turnedOff = const [],
    this.turnedOn = const [],
    this.rejected = 0,
  });

  factory CvJob.fromJson(Map j) => CvJob(
        checkId: _s(j['check_id']),
        company: _s(j['company']),
        changes: _maps(j['changes']).map(CvJobChange.fromJson).toList(),
        turnedOff: [
          for (final i in _maps(j['turned_off'])) _s(i['activity_id'])
        ],
        turnedOn: [for (final i in _maps(j['turned_on'])) _s(i['activity_id'])],
        rejected: (j['rejected'] as num?)?.toInt() ?? 0,
      );
}

/// Teks yang sekarang dipakai CV untuk satu perubahan.
enum CvChangeState {
  /// Teks dari AI.
  tailored,

  /// Teks sebelum diubah AI.
  original,

  /// Sudah disunting pengguna, jadi tidak ditimpa.
  edited,
}

CvChangeState cvChangeState(CvContent c, CvJobChange ch) {
  bool has(String text) {
    final t = text.trim();
    if (ch.isSummary) return c.summary.trim() == t;
    return c.items.any((i) =>
        i.activityId == ch.activityId && i.bullets.any((b) => b.trim() == t));
  }

  if (has(ch.after)) return CvChangeState.tailored;
  if (!ch.isNew && has(ch.before)) return CvChangeState.original;
  return CvChangeState.edited;
}

/// Isi CV tanpa poin baru [ch]. null bila poinnya sudah berubah.
CvContent? removeCvBullet(CvContent c, CvJobChange ch) =>
    _bullets(c, ch.activityId, (list) {
      final i = list.indexWhere((b) => b.trim() == ch.after.trim());
      return i < 0 ? null : ([...list]..removeAt(i));
    });

/// Mengembalikan poin baru [ch] yang tadi dihapus.
CvContent? restoreCvBullet(CvContent c, CvJobChange ch) => _bullets(
    c,
    ch.activityId,
    (list) => list.length >= cvMaxBullets ||
            list.any((b) => b.trim() == ch.after.trim())
        ? null
        : [ch.after, ...list]);

CvContent? _bullets(
    CvContent c, String activityId, List<String>? Function(List<String>) edit) {
  final i = c.items.indexWhere((it) => it.activityId == activityId);
  final next = i < 0 ? null : edit(c.items[i].bullets);
  if (next == null) return null;
  return c.copyWith(
      items: [...c.items]..[i] = c.items[i].copyWith(bullets: next));
}

/// Menampilkan atau menyembunyikan satu kegiatan di CV.
CvContent showCvItem(CvContent c, String activityId, bool included) =>
    c.copyWith(items: [
      for (final i in c.items)
        i.activityId == activityId ? i.copyWith(included: included) : i
    ]);
