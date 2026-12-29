/// Tautan yang diketik pengguna ("github.com/abc" sama lazimnya dengan
/// tautan lengkap). Aturannya sama dengan backend (`internal/pkg/weblink`).
library;

/// Merapikan [raw]: https:// ditambahkan bila belum ada skema. Kosong tetap
/// kosong; null bila bukan tautan http(s) dengan host bertitik.
String? normalizeWebLink(String raw) {
  var v = raw.trim();
  if (v.isEmpty) return '';
  if (v.length > 500 || RegExp(r'\s').hasMatch(v)) return null;
  if (!v.contains('://')) {
    if (v.split('/').first.contains(':')) return null;
    v = 'https://$v';
  }
  final u = Uri.tryParse(v);
  if (u == null || (u.scheme != 'http' && u.scheme != 'https')) return null;
  final host = u.host;
  if (!host.contains('.') || host.startsWith('.') || host.endsWith('.')) {
    return null;
  }
  return v;
}

const _sharedDocHosts = [
  'drive.google.com',
  'docs.google.com',
  'notion.so',
  'notion.site',
  'canva.com',
  'figma.com',
];

/// Tautan dokumen bersama yang aksesnya perlu dibuka agar HRD bisa melihat.
bool isSharedDocLink(String raw) {
  final v = normalizeWebLink(raw);
  if (v == null || v.isEmpty) return false;
  final host = Uri.parse(v).host.toLowerCase().replaceFirst('www.', '');
  return _sharedDocHosts.any((h) => host == h || host.endsWith('.$h'));
}

const sharedDocReminder =
    'Pastikan akses tautan diatur "Siapa saja yang memiliki link dapat '
    'melihat", supaya HRD bisa membukanya.';
