import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/external_link.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../laporan_ai/ai_report.dart';
import '../../laporan_ai/ai_report_text.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_education.dart';
import '../domain/cv_models.dart';
import '../domain/cv_tailor.dart';
import 'cv_format.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

/// Meninjau dan mengedit draf CV. Teks AI hanya saran: pengguna bisa
/// memakai teks asli, mengubah poin, atau mengeluarkan kegiatan dari CV.
class CvEditorPage extends ConsumerStatefulWidget {
  const CvEditorPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CvEditorPage> createState() => _CvEditorPageState();
}

class _CvEditorPageState extends ConsumerState<CvEditorPage> {
  CvDocument? _doc;
  String? _loadError;
  bool _dirty = false;
  bool _saving = false;
  bool _downloading = false;

  /// null = belum diketahui (gagal dimuat); server tetap memeriksa.
  CvPhotoInfo? _photo;

  final _title = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _summary = TextEditingController();
  List<CvItem> _items = [];
  List<List<TextEditingController>> _bullets = [];
  List<CvLink> _links = [];
  CvSkills _skills = const CvSkills();
  final _skill = TextEditingController();

  /// Kolom organisasi untuk kegiatan yang organisasinya kosong. Tetap ada
  /// setelah disimpan, supaya salah ketik masih bisa diperbaiki.
  final _organizations = <String, TextEditingController>{};
  final _showOriginal = <String>{};

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _name, _email, _phone, _city, _summary]) {
      c.addListener(_markDirty);
    }
    _load();
    _loadPhoto();
  }

  Future<void> _loadPhoto() async {
    try {
      final info = await ref.read(cvRepositoryProvider).photoInfo();
      if (mounted) setState(() => _photo = info);
    } on CvException {
      if (mounted) setState(() => _photo = null);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _name, _email, _phone, _city, _summary]) {
      c.dispose();
    }
    _skill.dispose();
    for (final c in _organizations.values) {
      c.dispose();
    }
    _disposeBullets();
    super.dispose();
  }

  void _disposeBullets() {
    for (final list in _bullets) {
      for (final c in list) {
        c.dispose();
      }
    }
  }

  void _markDirty() {
    if (!_dirty && _doc != null) setState(() => _dirty = true);
  }

  TextEditingController _bulletController(String text) =>
      TextEditingController(text: text)..addListener(_markDirty);

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      _fill(await ref.read(cvRepositoryProvider).get(widget.id));
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  void _fill(CvDocument doc) {
    final c = doc.content;
    _doc = null; // listeners must not mark the form dirty while filling
    _title.text = doc.title;
    _name.text = c.contact.name;
    _email.text = c.contact.email;
    _phone.text = c.contact.phone;
    _city.text = c.contact.city;
    _summary.text = c.summary;
    _disposeBullets();
    _items = [...c.items];
    _bullets = [
      for (final it in _items)
        [for (final b in it.bullets) _bulletController(b)]
    ];
    _links = [...c.links];
    _skills = c.skills;
    for (final it in _items) {
      final field = _organizations[it.activityId];
      if (field != null) {
        field.text = it.organization;
      } else if (it.organization.isEmpty &&
          (it.section == 'experience' || it.section == 'organization')) {
        _organizations[it.activityId] = _bulletController('');
      }
    }
    setState(() {
      _doc = doc;
      _dirty = false;
    });
  }

  CvContent _content() {
    final c = _doc!.content;
    return CvContent(
      contact: CvContact(
          name: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
          city: _city.text.trim()),
      links: _links,
      summarySuggestion: c.summarySuggestion,
      summary: _summary.text.trim(),
      education: c.education,
      items: [
        for (var i = 0; i < _items.length; i++)
          _items[i].copyWith(
              organization: _organizations[_items[i].activityId]?.text.trim(),
              bullets: [
                for (final b in _bullets[i])
                  if (b.text.trim().isNotEmpty) b.text.trim()
              ]),
      ],
      skills: _skills,
      languages: c.languages,
      questions: c.questions,
    );
  }

  Future<bool> _save({bool toast = true}) async {
    if (_title.text.trim().isEmpty) {
      _snack('Judul CV wajib diisi.');
      return false;
    }
    setState(() => _saving = true);
    try {
      final doc = await ref
          .read(cvRepositoryProvider)
          .update(widget.id, _title.text.trim(), _content());
      if (!mounted) return true;
      _fill(doc);
      if (toast) showSavedToast(context, 'CV tersimpan');
      return true;
    } on CvException catch (e) {
      _snack(e.message);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Membuka halaman yang menilai draf tersimpan, jadi simpan dulu.
  Future<void> _openCheck(String page) async {
    if (_dirty && !await _save(toast: false)) return;
    if (!mounted) return;
    final changed = await context.push<bool>('/cv/${widget.id}/$page');
    if (changed != true || !mounted) return;
    // A stale form must not overwrite the applied suggestions.
    setState(() => _doc = null);
    await _load();
  }

  void _addSkill() {
    final v = _skill.text.trim();
    if (v.isEmpty) return;
    final added = addCvSkill(_skills, v);
    if (added.skills == null) {
      _snack(added.problem!);
      return;
    }
    setState(() {
      _skills = added.skills!;
      _skill.clear();
      _dirty = true;
    });
  }

  void _removeSkill(String s) => setState(() {
        List<String> without(List<String> l) => [
              for (final v in l)
                if (v != s) v
            ];
        _skills = CvSkills(
            hard: without(_skills.hard),
            tools: without(_skills.tools),
            soft: without(_skills.soft));
        _dirty = true;
      });

  Future<void> _download() async {
    final variant = await _chooseVariant();
    if (variant == null || !mounted) return;
    if (variant == cvVariantProfessional &&
        _photo?.hasPhoto == false &&
        !await _addPhoto()) {
      return;
    }
    setState(() => _downloading = true);
    try {
      if (_dirty && !await _save(toast: false)) return;
      final repo = ref.read(cvRepositoryProvider);
      String url;
      try {
        url = await repo.pdfLink(widget.id, variant: variant);
      } on CvException catch (e) {
        if (!e.photoRequired) rethrow;
        // The photo was removed elsewhere: ask for one, then try again.
        if (!await _addPhoto()) return;
        url = await repo.pdfLink(widget.id, variant: variant);
      }
      final opened = await ref.read(openExternalProvider)(Uri.parse(url));
      if (!opened) _snack('PDF belum bisa dibuka. Coba lagi.');
    } on CvException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  /// Membuka halaman foto. true bila foto tersimpan.
  Future<bool> _addPhoto() async {
    final saved = await context.push<bool>('/cv/foto');
    if (!mounted) return false;
    if (saved == true) {
      setState(() => _photo = const CvPhotoInfo(hasPhoto: true));
      return true;
    }
    _loadPhoto();
    return false;
  }

  Future<String?> _chooseVariant() {
    final doc = _doc!;
    String pages(CvLayout l) => [
          '${l.pages} halaman',
          if (l.trimmed.isNotEmpty) '${l.trimmed.length} kegiatan tidak muat',
        ].join(' · ');
    final photo = switch (_photo?.hasPhoto) {
      true => 'Memakai foto tersimpan',
      false => 'Perlu foto: kamu diminta menambahkannya dulu',
      null => null,
    };
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Unduh sebagai',
                  style: poppins.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Isinya sama. Mengganti varian dan mengunduh ulang gratis.',
                  style: poppins.copyWith(
                      fontSize: 13, height: 1.45, color: AuthColors.body)),
              const SizedBox(height: 14),
              _VariantOption(
                key: const Key('cv-variant-ats'),
                icon: Icons.description_outlined,
                title: 'CV ATS',
                message:
                    'Pakai untuk melamar lewat portal atau situs lowongan.',
                notes: [pages(doc.layoutFor(cvVariantAts))],
                onTap: () => Navigator.pop(ctx, cvVariantAts),
              ),
              const SizedBox(height: 10),
              _VariantOption(
                key: const Key('cv-variant-professional'),
                icon: Icons.portrait_outlined,
                title: 'CV Profesional',
                message:
                    'Pakai jika lowongan meminta foto atau untuk dikirim langsung lewat email.',
                notes: [
                  pages(doc.layoutFor(cvVariantProfessional)),
                  if (photo != null) photo,
                ],
                onTap: () => Navigator.pop(ctx, cvVariantProfessional),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _leave() async {
    if (!_dirty) {
      popOrGo(context, '/cv');
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan perubahan?'),
        content: const Text('Perubahan pada CV ini belum disimpan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('Buang')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'save' && !await _save()) return;
    if (mounted) popOrGo(context, '/cv');
  }

  void _setItem(int i, CvItem item) => setState(() {
        _items[i] = item;
        _dirty = true;
      });

  void _useSuggestion(int i) {
    setState(() {
      for (final c in _bullets[i]) {
        c.dispose();
      }
      _bullets[i] = [
        for (final b in _items[i].suggestion) _bulletController(b)
      ];
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: GuideHost(GuideId.cvEdit,
          ready: _doc != null,
          child: Scaffold(
            appBar: AuthAppBar(title: 'Edit CV', onBack: _leave),
            body: _doc == null
                ? (_loadError == null
                    ? const Center(child: CircularProgressIndicator())
                    : PortfolioLoadError(
                        title: 'CV belum bisa dimuat',
                        message: _loadError!,
                        onRetry: _load))
                : _body(),
            bottomNavigationBar: _doc == null
                ? null
                : GuideTarget('cvedit.unduh', child: _actions()),
          )),
    );
  }

  Widget _actions() {
    final save = OutlinedButton(
      key: const Key('cv-save'),
      onPressed: _saving || !_dirty ? null : () => _save(),
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8)),
      child:
          Text(_saving ? 'Menyimpan…' : 'Simpan', textAlign: TextAlign.center),
    );
    final download = AuthPrimaryButton(
        label: 'Unduh PDF',
        loading: _downloading,
        onPressed: _saving ? null : _download);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE3E6EB))),
        ),
        child: LayoutBuilder(builder: (context, box) {
          // Side by side only when each half still fits its label.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (box.maxWidth / scale < 300) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [download, const SizedBox(height: 8), save],
            );
          }
          return Row(children: [
            Expanded(child: save),
            const SizedBox(width: 10),
            Expanded(child: download),
          ]);
        }),
      ),
    );
  }

  Widget _body() {
    final doc = _doc!;
    final layout = doc.layout;
    final questions = doc.content.questions;
    String? questionFor(String id) => questions
        .where((q) => q.activityId == id)
        .map((q) => q.question)
        .firstOrNull;
    return ListView(
      // Kegiatan pertama ikut dibangun, untuk Panduan Rexi.
      scrollCacheExtent: const ScrollCacheExtent.pixels(2400),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Notice(
          key: const Key('cv-layout'),
          text: _layoutText(layout),
          warn: layout.trimmed.isNotEmpty || layout.bulletsCut,
        ),
        const SizedBox(height: 14),
        if (doc.job case final job?)
          _Card(title: 'Versi untuk lowongan', children: [
            Text(
                [doc.targetPosition, if (job.company.isNotEmpty) job.company]
                    .join(' · '),
                style: poppins.copyWith(
                    fontSize: 13, height: 1.5, color: AuthColors.body)),
            const SizedBox(height: 10),
            PortfolioOutlineButton(
                key: const Key('cv-changes-entry'),
                icon: Icons.compare_arrows_rounded,
                label: 'Lihat perubahan',
                onPressed: _saving || _downloading
                    ? null
                    : () => _openCheck('perubahan')),
            const SizedBox(height: 6),
          ]),
        GuideTarget('cvedit.kualitas',
            child: _Card(title: 'Kualitas CV', children: [
              Text(
                  'Lihat bagian yang sudah baik dan yang perlu diperbaiki sebelum melamar. Gratis untuk draf ini.',
                  style: poppins.copyWith(
                      fontSize: 13, height: 1.5, color: AuthColors.body)),
              const SizedBox(height: 10),
              PortfolioOutlineButton(
                  key: const Key('cv-quality-entry'),
                  icon: Icons.fact_check_outlined,
                  label: 'Cek kualitas CV',
                  onPressed: _saving || _downloading
                      ? null
                      : () => _openCheck('kualitas')),
              const SizedBox(height: 6),
            ])),
        GuideTarget('cvedit.lowongan',
            child: _Card(title: 'Cocokkan dengan lowongan', children: [
              Text(
                  'Tempel teks lowongan untuk melihat syarat yang sudah dan belum terlihat di CV ini. Gratis untuk 3 lowongan per draf.',
                  style: poppins.copyWith(
                      fontSize: 13, height: 1.5, color: AuthColors.body)),
              const SizedBox(height: 10),
              PortfolioOutlineButton(
                  key: const Key('cv-job-entry'),
                  icon: Icons.work_outline_rounded,
                  label: 'Cek kecocokan',
                  onPressed: _saving || _downloading
                      ? null
                      : () => _openCheck('lowongan')),
              const SizedBox(height: 6),
            ])),
        _Card(title: 'Judul CV', children: [
          _field(_title, 'cv-title', 'Contoh: CV Data Analyst', max: 150),
          Text('Hanya untuk riwayatmu; tidak tercetak di CV.',
              style: poppins.copyWith(fontSize: 12, color: AuthColors.body)),
        ]),
        _Card(title: 'Kontak', children: [
          _field(_name, 'cv-name', 'Nama lengkap', max: 100),
          _field(_email, 'cv-email', 'Email', max: 150),
          _field(_phone, 'cv-phone', 'Nomor HP', max: 30),
          _field(_city, 'cv-city', 'Kota domisili', max: 100),
          if (_links.isNotEmpty) ...[
            const SizedBox(height: 4),
            for (final l in [..._links])
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 48,
                title: Text('${l.label}: ${l.url}',
                    style: poppins.copyWith(fontSize: 13)),
                trailing: IconButton(
                  tooltip: 'Keluarkan ${l.label} dari CV',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() {
                    _links.remove(l);
                    _dirty = true;
                  }),
                ),
              ),
          ],
          Text(
              'Tautan diambil dari Profil > Tautan Profesional saat draf dibuat.',
              style: poppins.copyWith(fontSize: 12, color: AuthColors.body)),
        ]),
        GuideTarget('cvedit.ringkasan',
            child: _Card(title: 'Ringkasan', children: [
              if (questionFor('summary') case final q?) _Question(q),
              _field(_summary, 'cv-summary', 'Ringkasan 2–4 kalimat',
                  max: 1200, lines: 5),
              if (doc.content.summarySuggestion.isNotEmpty &&
                  _summary.text.trim() != doc.content.summarySuggestion)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                      onPressed: () =>
                          _summary.text = doc.content.summarySuggestion,
                      child: const Text('Pakai saran AI')),
                ),
            ])),
        if (doc.content.education.isNotEmpty)
          _Card(title: 'Pendidikan', children: [
            for (final e in doc.content.education)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                    '${e.level} ${e.program} — ${e.institution}'
                    '${e.gpa.isEmpty ? '' : ' · IPK ${e.gpa}'}',
                    style: poppins.copyWith(fontSize: 13, height: 1.4)),
              ),
            Text('Diambil dari Jejak Studi saat draf dibuat.',
                style: poppins.copyWith(fontSize: 12, color: AuthColors.body)),
          ]),
        for (var i = 0; i < _items.length; i++)
          if (i == 0)
            GuideTarget('cvedit.kegiatan',
                child: _item(i, questionFor(_items[i].activityId)))
          else
            _item(i, questionFor(_items[i].activityId)),
        _Card(title: 'Skill & Bahasa', children: [
          Text('Tulis hanya skill yang benar-benar kamu kuasai.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 10),
          for (final (label, list) in [
            ('Hard skill', _skills.hard),
            ('Tools', _skills.tools),
            ('Soft skill', _skills.soft),
          ])
            if (list.isNotEmpty) ...[
              Text(label,
                  style: poppins.copyWith(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final s in list)
                  InputChip(
                    // Up to 60 characters: wrap instead of cutting.
                    label: Text(s, softWrap: true, maxLines: 4),
                    backgroundColor: Colors.white,
                    deleteButtonTooltipMessage: 'Hapus $s',
                    onDeleted: () => _removeSkill(s),
                  ),
              ]),
              const SizedBox(height: 8),
            ],
          TextField(
            key: const Key('cv-add-skill'),
            controller: _skill,
            maxLength: 60,
            decoration: authInputDecoration('Contoh: Python'),
            onSubmitted: (_) => _addSkill(),
          ),
          PortfolioOutlineButton(
              icon: Icons.add_rounded,
              label: 'Tambah skill',
              onPressed: _addSkill),
          if (doc.content.languages.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
                'Bahasa: ${doc.content.languages.map((l) => '${l.name} (${l.level})').join(', ')}',
                style: poppins.copyWith(fontSize: 13, height: 1.5)),
          ],
          const SizedBox(height: 6),
        ]),
        AiReportButton(
            feature: AiFeature.cvDraft,
            reference: widget.id,
            content: draftReportText(doc.content)),
      ],
    );
  }

  String _layoutText(CvLayout l) {
    final base = l.pagesAllowed == 2
        ? 'CV-mu boleh 2 halaman karena ada minimal 4 magang, studi independen, proyek, atau lomba yang relevan.'
        : 'CV-mu dibatasi 1 halaman. Batas 2 halaman terbuka bila ada minimal 4 magang, studi independen, proyek, atau lomba yang relevan.';
    final parts = <String>[base];
    if (l.trimmed.isNotEmpty) {
      parts.add('Agar muat, kegiatan ini tidak masuk PDF: '
          '${l.trimmed.map((t) => t.title).join(', ')}. '
          'Matikan kegiatan lain atau persingkat poin untuk memilih sendiri.');
    }
    if (l.bulletsCut) {
      parts.add('Setiap kegiatan dicetak maksimal 2 poin agar muat.');
    }
    return parts.join(' ');
  }

  Widget _item(int i, String? question) {
    final it = _items[i];
    final original = _showOriginal.contains(it.activityId);
    final period =
        '${cvMonth(it.start)} – ${it.end.isEmpty ? 'Sekarang' : cvMonth(it.end)}';
    return _Card(
      key: Key('cv-item-${it.activityId}'),
      title: [it.title, if (it.organization.isNotEmpty) it.organization]
          .join(' — '),
      subtitle: '${cvSectionLabels[it.section] ?? it.category} · $period',
      badge: it.relevant ? 'Relevan' : null,
      children: [
        SwitchListTile(
          key: Key('cv-include-${it.activityId}'),
          contentPadding: EdgeInsets.zero,
          title: Text('Masukkan ke CV', style: poppins.copyWith(fontSize: 14)),
          value: it.included,
          onChanged: (v) => _setItem(i, it.copyWith(included: v)),
        ),
        if (it.included) ...[
          if (_organizations[it.activityId] case final org?)
            _field(org, 'cv-org-${it.activityId}',
                'Nama organisasi atau perusahaan'),
          if (question != null) _Question(question),
          for (var j = 0; j < _bullets[i].length; j++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextField(
                    key: Key('cv-bullet-$i-$j'),
                    controller: _bullets[i][j],
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 4,
                    decoration: authInputDecoration('Poin'),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus poin ${j + 1}',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => setState(() {
                    _bullets[i].removeAt(j).dispose();
                    _dirty = true;
                  }),
                ),
              ]),
            ),
          Wrap(spacing: 4, runSpacing: 4, children: [
            if (_bullets[i].length < cvMaxBullets)
              TextButton.icon(
                onPressed: () => setState(() {
                  _bullets[i].add(_bulletController(''));
                  _dirty = true;
                }),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah poin'),
              ),
            if (it.suggestion.isNotEmpty)
              TextButton(
                  onPressed: () => _useSuggestion(i),
                  child: const Text('Pakai saran AI')),
            if (it.original.isNotEmpty)
              TextButton(
                  onPressed: () => setState(() => original
                      ? _showOriginal.remove(it.activityId)
                      : _showOriginal.add(it.activityId)),
                  child:
                      Text(original ? 'Tutup teks asli' : 'Lihat teks asli')),
          ]),
          if (original)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(it.original,
                  style: poppins.copyWith(fontSize: 13, height: 1.5)),
            ),
        ],
      ],
    );
  }

  Widget _field(TextEditingController c, String key, String hint,
          {int max = 150, int lines = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: TextField(
          key: Key(key),
          controller: c,
          maxLength: max,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 3,
          decoration: authInputDecoration(hint),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card(
      {super.key,
      required this.title,
      this.subtitle,
      this.badge,
      required this.children});
  final String title;
  final String? subtitle;
  final String? badge;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE3E6EB)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(title,
                        style: poppins.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  if (badge != null)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7F6EC),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(badge!,
                          style: poppins.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF17803D))),
                    ),
                ]),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!,
                      style: poppins.copyWith(
                          fontSize: 12.5, color: AuthColors.body)),
                ],
                const SizedBox(height: 10),
                ...children,
              ],
            ),
          ),
        ),
      );
}

class _Question extends StatelessWidget {
  const _Question(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F0FF),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: 'Pertanyaan AI: ',
                  style: poppins.copyWith(fontWeight: FontWeight.w600)),
              TextSpan(text: '$text '),
              const TextSpan(
                  text: 'Jawab dengan menambahkan detail yang benar di poin. '
                      'Jangan menulis angka yang tidak pernah terjadi.'),
            ]),
            style: poppins.copyWith(fontSize: 13, height: 1.5)),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text, required this.warn});
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: warn ? const Color(0xFFFFF4E5) : const Color(0xFFE8F0FF),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: warn ? const Color(0xFFF5C77E) : const Color(0xFFC9DAFF)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(warn ? Icons.content_cut_rounded : Icons.info_outline_rounded,
              size: 18, color: AuthColors.ink),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: poppins.copyWith(fontSize: 13, height: 1.5))),
        ]),
      );
}

class _VariantOption extends StatelessWidget {
  const _VariantOption({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.notes,
    required this.onTap,
  });
  final IconData icon;
  final String title, message;
  final List<String> notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFD5DAE1)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: AuthColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: poppins.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(message,
                        style: poppins.copyWith(
                            fontSize: 13,
                            height: 1.45,
                            color: AuthColors.body)),
                    for (final n in notes) ...[
                      const SizedBox(height: 4),
                      Text(n,
                          style: poppins.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AuthColors.body),
            ]),
          ),
        ),
      );
}
