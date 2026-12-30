/// Hasil mencocokkan satu lowongan dengan draf CV. Sengaja tanpa persentase:
/// ini yang terlihat di CV, bukan peluang dipanggil.
library;

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
List<Map> _maps(Object? v) =>
    v is List ? v.whereType<Map>().toList() : const [];
List<String> _strings(Object? v) =>
    v is List ? [for (final e in v) '$e'] : const [];

/// Batas panjang teks lowongan, sama dengan backend.
const cvJobMinText = 100;
const cvJobMaxText = 8000;

enum CvJobStatus { inCv, inPortfolio, missing, self }

class CvJobItem {
  final String label, quote, kind, evidence, source, hint;
  final bool preferred;
  final CvJobStatus status;
  const CvJobItem({
    required this.label,
    required this.status,
    this.quote = '',
    this.kind = '',
    this.evidence = '',
    this.source = '',
    this.hint = '',
    this.preferred = false,
  });

  /// Bisa ditambahkan ke daftar skill CV.
  bool get isSkill => kind == 'skill' || kind == 'tool';

  factory CvJobItem.fromJson(Map j) => CvJobItem(
        label: _s(j['label']),
        quote: _s(j['quote']),
        kind: _s(j['kind']),
        evidence: _s(j['evidence']),
        source: _s(j['source']),
        hint: _s(j['hint']),
        preferred: j['preferred'] == true,
        status: switch (j['status']) {
          'in_cv' => CvJobStatus.inCv,
          'in_portfolio' => CvJobStatus.inPortfolio,
          'missing' => CvJobStatus.missing,
          _ => CvJobStatus.self,
        },
      );
}

/// Bisa tidaknya versi CV dibuat untuk lowongan ini.
enum CvTailorState {
  ready,

  /// Belum ada kegiatan yang menunjukkan skill yang diminta.
  noEvidence,

  /// CV ini sendiri sudah versi untuk lowongan ini.
  version,

  /// Server belum mendukung.
  unavailable,
}

class CvJobFit {
  final String id, company, language, adText;

  /// Versi yang sudah dibuat dari hasil ini, atau kosong.
  final String versionId;
  final CvTailorState tailor;
  final List<String> positions;
  final int position, met, total;
  final bool enough, asksPayment, languageDiffers;
  final List<CvJobItem> requirements;
  const CvJobFit({
    required this.id,
    this.company = '',
    this.language = '',
    this.adText = '',
    this.positions = const [],
    this.position = 0,
    this.met = 0,
    this.total = 0,
    this.enough = false,
    this.asksPayment = false,
    this.languageDiffers = false,
    this.requirements = const [],
    this.versionId = '',
    this.tailor = CvTailorState.unavailable,
  });

  String get title => cvJobPosition(positions, position);

  List<CvJobItem> of(CvJobStatus s) => [
        for (final r in requirements)
          if (r.status == s) r
      ];

  factory CvJobFit.fromJson(Map j) => CvJobFit(
        id: _s(j['id']),
        company: _s(j['company']),
        language: _s(j['language']),
        adText: _s(j['ad_text']),
        positions: _strings(j['positions']),
        position: _i(j['position']),
        met: _i(j['met']),
        total: _i(j['total']),
        enough: j['enough'] == true,
        asksPayment: j['asks_payment'] == true,
        languageDiffers: j['language_differs'] == true,
        requirements: _maps(j['requirements']).map(CvJobItem.fromJson).toList(),
        versionId: _s(j['version_id']),
        tailor: switch (j['tailor']) {
          'ready' => CvTailorState.ready,
          'no_evidence' => CvTailorState.noEvidence,
          'version' => CvTailorState.version,
          _ => CvTailorState.unavailable,
        },
      );
}

/// Nama posisi, atau pengganti bila iklannya tidak menyebutkan.
String cvJobPosition(List<String> positions, int i) {
  final name = i < positions.length ? positions[i].trim() : '';
  if (name.isNotEmpty) return name;
  return positions.length > 1
      ? 'Posisi ${i + 1}'
      : 'Lowongan tanpa nama posisi';
}

class CvJobSummary {
  final String id, company;
  final List<String> positions;
  final DateTime? createdAt;
  const CvJobSummary(this.id, this.company, this.positions, this.createdAt);
  factory CvJobSummary.fromJson(Map j) => CvJobSummary(
      _s(j['id']),
      _s(j['company']),
      _strings(j['positions']),
      DateTime.tryParse(_s(j['created_at']))?.toLocal());

  String get title => [
        for (var i = 0; i < positions.length; i++) cvJobPosition(positions, i)
      ].join(', ');
}

class CvJobChecks {
  final List<CvJobSummary> checks;
  final int left, limit;
  const CvJobChecks({this.checks = const [], this.left = 0, this.limit = 3});
  factory CvJobChecks.fromJson(Map j) => CvJobChecks(
      checks: _maps(j['checks']).map(CvJobSummary.fromJson).toList(),
      left: _i(j['checks_left']),
      limit: _i(j['check_limit']));
}
