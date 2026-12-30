/// Model Jelajah Kegiatan: katalog kegiatan dari admin, dengan label yang
/// berlaku per jenis kegiatan (tabel label RFS Eksplorasi, dikirim server).
library;

class CatalogOption {
  final String value;
  final String label;
  const CatalogOption(this.value, this.label);

  static CatalogOption? parse(Object? j) => j is Map && j['value'] is String
      ? CatalogOption(j['value'] as String, '${j['label'] ?? j['value']}')
      : null;
}

/// Label yang berlaku untuk satu jenis. Kunci `city` tidak punya pilihan
/// sendiri: kotanya dari [CatalogFilters.cities].
class CatalogLabel {
  final String key;
  final String title;
  final List<CatalogOption> options;
  const CatalogLabel(this.key, this.title, this.options);

  factory CatalogLabel.fromJson(Map j) => CatalogLabel(
        '${j['key'] ?? ''}',
        '${j['title'] ?? ''}',
        [
          for (final o in (j['options'] as List? ?? const []))
            if (CatalogOption.parse(o) case final o?) o,
        ],
      );
}

class CatalogType {
  final String name;
  final String group;
  final List<CatalogLabel> labels;
  const CatalogType(this.name, this.group, this.labels);
}

class CatalogFilters {
  final List<String> groups;
  final List<CatalogType> types;
  final List<String> cities;
  const CatalogFilters(
      {this.groups = const [], this.types = const [], this.cities = const []});

  factory CatalogFilters.fromJson(Map j) => CatalogFilters(
        groups: [for (final g in (j['groups'] as List? ?? const [])) '$g'],
        types: [
          for (final t in (j['types'] as List? ?? const []))
            if (t is Map)
              CatalogType('${t['name'] ?? ''}', '${t['group'] ?? ''}', [
                for (final l in (t['labels'] as List? ?? const []))
                  if (l is Map) CatalogLabel.fromJson(l),
              ]),
        ],
        cities: [for (final c in (j['cities'] as List? ?? const [])) '$c'],
      );

  List<CatalogType> typesIn(String? group) => [
        for (final t in types)
          if (group == null || t.group == group) t
      ];

  /// Label untuk [type]; tanpa jenis, hanya label yang dimiliki semua jenis
  /// (pilihannya gabungan dari semua jenis).
  List<CatalogLabel> labelsFor(String? type) {
    if (type != null) {
      return types.where((t) => t.name == type).firstOrNull?.labels ?? const [];
    }
    if (types.isEmpty) return const [];
    final out = <CatalogLabel>[];
    for (final l in types.first.labels) {
      if (!types.every((t) => t.labels.any((x) => x.key == l.key))) continue;
      final options = <String, CatalogOption>{};
      for (final t in types) {
        for (final o in t.labels.firstWhere((x) => x.key == l.key).options) {
          options.putIfAbsent(o.value, () => o);
        }
      }
      out.add(CatalogLabel(l.key, l.title, options.values.toList()));
    }
    return out;
  }
}

/// Saringan daftar katalog. [labels] memetakan kunci label (`mode`,
/// `work_scheme`, `cost`, `compensation`, `duration`, `city`) ke nilainya.
class CatalogQuery {
  final String? group;
  final String? type;
  final Map<String, String> labels;
  final String search;
  const CatalogQuery(
      {this.group, this.type, this.labels = const {}, this.search = ''});

  /// Jenis dan label yang dipilih lewat tombol Filter.
  int get filterCount => (type == null ? 0 : 1) + labels.length;

  bool get isEmpty => group == null && filterCount == 0 && search.trim() == '';

  /// Kota tidak berlaku untuk kegiatan daring atau WFH.
  bool get cityApplies =>
      labels['mode'] != 'online' && labels['work_scheme'] != 'remote';

  CatalogQuery copyWith(
          {String? Function()? group,
          String? Function()? type,
          Map<String, String>? labels,
          String? search}) =>
      CatalogQuery(
        group: group == null ? this.group : group(),
        type: type == null ? this.type : type(),
        labels: labels ?? this.labels,
        search: search ?? this.search,
      );

  /// Membuang pilihan yang tidak berlaku lagi: jenis di luar kelompok,
  /// label yang tidak dimiliki jenisnya, dan kota untuk daring/WFH.
  CatalogQuery sanitized(CatalogFilters f) {
    final t = type != null && f.typesIn(group).any((x) => x.name == type)
        ? type
        : null;
    final allowed = {for (final l in f.labelsFor(t)) l.key: l};
    final kept = <String, String>{};
    labels.forEach((k, v) {
      final l = allowed[k];
      if (l == null) return;
      if (k == 'city' || l.options.any((o) => o.value == v)) kept[k] = v;
    });
    final q = CatalogQuery(group: group, type: t, labels: kept, search: search);
    if (!q.cityApplies) kept.remove('city');
    return q;
  }

  Map<String, dynamic> toParams(int page) => {
        if (group != null) 'group': group,
        if (type != null) 'type': type,
        ...labels,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
      };
}

DateTime? _day(Object? v) => v is String ? DateTime.tryParse(v) : null;

class CatalogItem {
  final String id;
  final String title;
  final String type;
  final String group;
  final bool hasSelection;
  final String organizer;
  final String description;
  final String link;
  final CatalogOption? mode;
  final CatalogOption? workScheme;
  final String city;
  final String province;
  final CatalogOption? compensation;
  final CatalogOption? cost;
  final CatalogOption? duration;
  final DateTime? deadline;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isClosed;
  final String? trackedActivityId;

  const CatalogItem({
    required this.id,
    required this.title,
    required this.type,
    this.group = '',
    this.hasSelection = false,
    this.organizer = '',
    this.description = '',
    this.link = '',
    this.mode,
    this.workScheme,
    this.city = '',
    this.province = '',
    this.compensation,
    this.cost,
    this.duration,
    this.deadline,
    this.startDate,
    this.endDate,
    this.isClosed = false,
    this.trackedActivityId,
  });

  factory CatalogItem.fromJson(Map j) => CatalogItem(
        id: '${j['id'] ?? ''}',
        title: '${j['title'] ?? ''}',
        type: '${j['type'] ?? ''}',
        group: '${j['group'] ?? ''}',
        hasSelection: j['has_selection'] == true,
        organizer: '${j['organizer'] ?? ''}',
        description: '${j['description'] ?? ''}',
        link: '${j['link'] ?? ''}',
        mode: CatalogOption.parse(j['mode']),
        workScheme: CatalogOption.parse(j['work_scheme']),
        city: '${j['city'] ?? ''}',
        province: '${j['province'] ?? ''}',
        compensation: CatalogOption.parse(j['compensation']),
        cost: CatalogOption.parse(j['cost']),
        duration: CatalogOption.parse(j['duration']),
        deadline: _day(j['registration_deadline']),
        startDate: _day(j['start_date']),
        endDate: _day(j['end_date']),
        isClosed: j['is_closed'] == true,
        trackedActivityId: j['tracked_activity_id'] as String?,
      );

  /// Label singkat untuk kartu, urut seperti tabel RFS.
  List<String> get chips => [
        if (mode != null) mode!.label,
        if (workScheme != null) workScheme!.label,
        if (city.isNotEmpty) city,
        if (cost != null) cost!.label,
        if (compensation != null) compensation!.label,
        if (duration != null) duration!.label,
      ];
}

class CatalogPage {
  final List<CatalogItem> items;
  final int page;
  final bool hasMore;
  const CatalogPage(this.items, this.page, this.hasMore);

  factory CatalogPage.fromJson(Map j) => CatalogPage(
        [
          for (final i in (j['items'] as List? ?? const []))
            if (i is Map) CatalogItem.fromJson(i),
        ],
        (j['page'] as num?)?.toInt() ?? 1,
        j['has_more'] == true,
      );
}

List<String> _texts(Object? v) => [
      for (final s in (v as List? ?? const [])) '$s',
    ];

/// Kegiatan katalog yang menyebut skill yang belum terlihat di portofolio,
/// atau menyebut posisi target pengguna.
class CatalogRecommendation {
  final CatalogItem item;
  final List<String> skills;
  final List<String> positions;
  const CatalogRecommendation(this.item,
      {this.skills = const [], this.positions = const []});

  /// Alasan yang tampil di kartu. Skill dibatasi tiga supaya tetap terbaca.
  String get reason => [
        if (skills.isNotEmpty)
          'Menyebut ${joinId(skills, max: 3)}, yang belum terlihat di '
              'portofoliomu.',
        if (positions.isNotEmpty)
          'Menyebut posisi targetmu: ${joinId(positions)}.',
      ].join(' ');
}

/// "A", "A dan B", "A, B, dan C", atau "A, B, C, dan 4 lainnya".
String joinId(List<String> v, {int? max}) {
  final list = max == null || v.length <= max
      ? v
      : [...v.take(max), '${v.length - max} lainnya'];
  return switch (list.length) {
    0 => '',
    1 => list.first,
    2 => '${list.first} dan ${list.last}',
    _ => '${list.take(list.length - 1).join(', ')}, dan ${list.last}',
  };
}

class CatalogRecommendations {
  final bool hasPlan;
  final List<String> positions;
  final List<String> unknownPositions;
  final List<String> missingSkills;
  final List<CatalogRecommendation> items;
  const CatalogRecommendations(
      {this.hasPlan = false,
      this.positions = const [],
      this.unknownPositions = const [],
      this.missingSkills = const [],
      this.items = const []});

  factory CatalogRecommendations.fromJson(Map j) => CatalogRecommendations(
        hasPlan: j['has_plan'] == true,
        positions: _texts(j['positions']),
        unknownPositions: _texts(j['unknown_positions']),
        missingSkills: _texts(j['missing_skills']),
        items: [
          for (final i in (j['items'] as List? ?? const []))
            if (i is Map)
              CatalogRecommendation(CatalogItem.fromJson(i),
                  skills: _texts(i['skills']),
                  positions: _texts(i['positions'])),
        ],
      );
}
