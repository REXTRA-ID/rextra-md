import '../../../core/utils/web_link.dart';

/// Jenis tautan profesional. [id] sama dengan `platform` di backend
/// (`internal/modules/profile_link`).
enum LinkPlatform {
  linkedin('linkedin', 'LinkedIn', ['linkedin.com']),
  github('github', 'GitHub', ['github.com']),
  gitlab('gitlab', 'GitLab', ['gitlab.com']),
  kaggle('kaggle', 'Kaggle', ['kaggle.com']),
  behance('behance', 'Behance', ['behance.net']),
  dribbble('dribbble', 'Dribbble', ['dribbble.com']),
  instagram('instagram', 'Instagram', ['instagram.com']),
  tiktok('tiktok', 'TikTok', ['tiktok.com']),
  x('x', 'X (Twitter)', ['x.com', 'twitter.com']),
  youtube('youtube', 'YouTube', ['youtube.com']),
  medium('medium', 'Medium', ['medium.com']),
  portfolio('portfolio', 'Link Portofolio', []),
  other('other', 'Tautan Lainnya', []);

  const LinkPlatform(this.id, this.label, this.domains);
  final String id;
  final String label;

  /// Kosong: situs apa saja.
  final List<String> domains;

  /// Akun pribadi yang isinya perlu pantas dilihat HRD.
  bool get isSocial =>
      const {'instagram', 'tiktok', 'x', 'youtube'}.contains(id);

  String get hint => domains.isEmpty
      ? (this == portfolio
          ? 'Situs, Notion, Google Drive, Canva, atau Figma'
          : 'Tautan lengkap')
      : 'Username atau tautan ${domains.first}';

  static LinkPlatform? byId(String id) =>
      LinkPlatform.values.where((p) => p.id == id).firstOrNull;
}

enum FieldGroup {
  it('IT'),
  design('Desain'),
  people('Sosial / People');

  const FieldGroup(this.label);
  final String label;
}

bool _has(String text, String pattern) =>
    RegExp('\\b($pattern)\\b', caseSensitive: false).hasMatch(text);

const _itWords =
    'developer|engineer|programmer|software|data|devops|cyber|security|'
    'qa|machine learning|cloud|backend|frontend|mobile|web|it';
const _designWords =
    'designer|desainer|design|desain|ui|ux|ilustrator|illustrator|animator|'
    'kreatif|creative|fotografer|photographer|videografer|videographer';
const _peopleWords =
    'marketing|marketer|pemasaran|hr|human resources?|sdm|people|recruiter|'
    'rekruter|public relations?|humas|komunikasi|communications?|content|'
    'konten|community|komunitas|social media|sosial|guru|pengajar|teacher|sales';

/// Kelompok bidang dari Rencana Karier: bidang karier dan posisi target.
Set<FieldGroup> fieldGroupsFor(
    List<String> careerFields, List<String> targetPositions) {
  final groups = <FieldGroup>{};
  for (final f in careerFields) {
    switch (f) {
      case 'Teknologi' || 'Data & Analitik':
        groups.add(FieldGroup.it);
      case 'Desain & Kreatif':
        groups.add(FieldGroup.design);
      case 'Pemasaran Digital' || 'Bisnis' || 'Pendidikan':
        groups.add(FieldGroup.people);
    }
  }
  for (final p in targetPositions) {
    if (_has(p, _designWords)) groups.add(FieldGroup.design);
    if (_has(p, _peopleWords)) groups.add(FieldGroup.people);
    if (_has(p, _itWords) && !_has(p, _designWords)) groups.add(FieldGroup.it);
  }
  return groups;
}

const _primary = {
  FieldGroup.it: [LinkPlatform.github],
  FieldGroup.design: [
    LinkPlatform.behance,
    LinkPlatform.dribbble,
    LinkPlatform.instagram
  ],
  FieldGroup.people: [
    LinkPlatform.instagram,
    LinkPlatform.tiktok,
    LinkPlatform.x
  ],
};
const _secondary = {
  FieldGroup.it: [LinkPlatform.gitlab, LinkPlatform.kaggle],
  FieldGroup.design: <LinkPlatform>[],
  FieldGroup.people: [LinkPlatform.youtube, LinkPlatform.medium],
};

/// Urutan kolom yang disarankan. LinkedIn dan Link Portofolio selalu ada
/// dan paling atas, supaya masuk 4 tautan yang dimuat CV; lalu tautan utama
/// bidang, lalu sisanya.
List<LinkPlatform> suggestedPlatforms(Set<FieldGroup> groups) {
  final ordered = FieldGroup.values.where(groups.contains);
  final out = <LinkPlatform>[
    LinkPlatform.linkedin,
    LinkPlatform.portfolio,
    for (final g in ordered) ..._primary[g]!,
    for (final g in ordered) ..._secondary[g]!,
  ];
  final seen = <LinkPlatform>{};
  return [
    for (final p in out)
      if (seen.add(p)) p
  ];
}

final _username = RegExp(r'^@?[A-Za-z0-9._-]{1,100}$');

bool _onDomain(String host, List<String> domains) =>
    domains.any((d) => host == d || host.endsWith('.$d'));

/// Pesan kesalahan untuk isian [raw], atau null bila boleh disimpan.
/// Kosong berarti tautan itu tidak dipakai.
String? linkError(LinkPlatform p, String raw) {
  final v = raw.trim();
  if (v.isEmpty) return null;
  if (p.domains.isEmpty) {
    return normalizeWebLink(v) == null
        ? 'Tautan tidak valid. Contoh: namakamu.com atau notion.so/...'
        : null;
  }
  if (!v.contains('/') && !_onDomain(v.toLowerCase(), p.domains)) {
    return _username.hasMatch(v)
        ? null
        : 'Isi username atau tautan profil ${p.domains.first}';
  }
  final link = normalizeWebLink(v);
  if (link == null) return 'Isi username atau tautan profil ${p.domains.first}';
  final u = Uri.parse(link);
  if (!_onDomain(u.host.toLowerCase().replaceFirst('www.', ''), p.domains)) {
    return 'Tautan harus ke ${p.domains.first}';
  }
  // Hanya halaman utama platform yang ditolak; profil bisa di subdomain
  // tanpa path (nama.medium.com).
  final host = u.host.toLowerCase().replaceFirst('www.', '');
  if (p.domains.contains(host) && u.path.replaceAll('/', '').isEmpty) {
    return 'Tautkan ke profilmu, bukan halaman utama';
  }
  return null;
}
