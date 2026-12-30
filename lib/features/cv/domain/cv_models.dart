/// Isi draf CV, sama dengan `cv_documents.content` di backend
/// (docs/superpowers/plans/2026-12-29-cv-ats.md).
library;

import 'cv_tailor.dart';

String _s(Object? v) => v == null ? '' : '$v';
List<String> _strings(Object? v) =>
    v is List ? [for (final e in v) '$e'] : <String>[];
List<Map> _maps(Object? v) =>
    v is List ? v.whereType<Map>().toList() : const [];

/// Biaya satu draf AI (token).
const cvDraftCost = 5;

/// Syarat minimum membuat draf.
const cvMinActivities = 3;

class CvContact {
  final String name, email, phone, city;
  const CvContact(
      {this.name = '', this.email = '', this.phone = '', this.city = ''});
  factory CvContact.fromJson(Map j) => CvContact(
      name: _s(j['name']),
      email: _s(j['email']),
      phone: _s(j['phone']),
      city: _s(j['city']));
  Map<String, dynamic> toJson() =>
      {'name': name, 'email': email, 'phone': phone, 'city': city};
}

class CvLink {
  final String platform, label, url;
  const CvLink(this.platform, this.label, this.url);
  factory CvLink.fromJson(Map j) =>
      CvLink(_s(j['platform']), _s(j['label']), _s(j['url']));
  Map<String, dynamic> toJson() =>
      {'platform': platform, 'label': label, 'url': url};
}

class CvEducation {
  final String level, institution, program, start, end, gpa;
  final bool ongoing;
  const CvEducation({
    required this.level,
    this.institution = '',
    this.program = '',
    this.start = '',
    this.end = '',
    this.ongoing = false,
    this.gpa = '',
  });
  factory CvEducation.fromJson(Map j) => CvEducation(
        level: _s(j['level']),
        institution: _s(j['institution']),
        program: _s(j['program']),
        start: _s(j['start']),
        end: _s(j['end']),
        ongoing: j['ongoing'] == true,
        gpa: _s(j['gpa']),
      );
  Map<String, dynamic> toJson() => {
        'level': level,
        'institution': institution,
        'program': program,
        'start': start,
        'end': end,
        'ongoing': ongoing,
        'gpa': gpa,
      };
}

/// Satu kegiatan Portofolio di CV.
class CvItem {
  final String activityId, category, section, title, name;
  final String organization, location, start, end, proofLink, original;
  final List<String> suggestion;
  final List<String> bullets;
  final bool relevant, included;

  const CvItem({
    required this.activityId,
    this.category = '',
    this.section = 'organization',
    this.title = '',
    this.name = '',
    this.organization = '',
    this.location = '',
    this.start = '',
    this.end = '',
    this.proofLink = '',
    this.original = '',
    this.suggestion = const [],
    this.bullets = const [],
    this.relevant = false,
    this.included = true,
  });

  factory CvItem.fromJson(Map j) => CvItem(
        activityId: _s(j['activity_id']),
        category: _s(j['category']),
        section: _s(j['section']),
        title: _s(j['title']),
        name: _s(j['name']),
        organization: _s(j['organization']),
        location: _s(j['location']),
        start: _s(j['start']),
        end: _s(j['end']),
        proofLink: _s(j['proof_link']),
        original: _s(j['original']),
        suggestion: _strings(j['suggestion']),
        bullets: _strings(j['bullets']),
        relevant: j['relevant'] == true,
        included: j['included'] != false,
      );

  CvItem copyWith(
          {List<String>? bullets, bool? included, String? organization}) =>
      CvItem(
        activityId: activityId,
        category: category,
        section: section,
        title: title,
        name: name,
        organization: organization ?? this.organization,
        location: location,
        start: start,
        end: end,
        proofLink: proofLink,
        original: original,
        suggestion: suggestion,
        bullets: bullets ?? this.bullets,
        relevant: relevant,
        included: included ?? this.included,
      );

  Map<String, dynamic> toJson() => {
        'activity_id': activityId,
        'category': category,
        'section': section,
        'title': title,
        'name': name,
        'organization': organization,
        'location': location,
        'start': start,
        'end': end,
        'proof_link': proofLink,
        'original': original,
        'suggestion': suggestion,
        'bullets': bullets,
        'relevant': relevant,
        'included': included,
      };
}

class CvSkills {
  final List<String> hard, tools, soft;
  const CvSkills(
      {this.hard = const [], this.tools = const [], this.soft = const []});
  factory CvSkills.fromJson(Map j) => CvSkills(
      hard: _strings(j['hard']),
      tools: _strings(j['tools']),
      soft: _strings(j['soft']));
  Map<String, dynamic> toJson() => {'hard': hard, 'tools': tools, 'soft': soft};
  bool get isEmpty => hard.isEmpty && tools.isEmpty && soft.isEmpty;
}

class CvSpokenLanguage {
  final String name, level;
  const CvSpokenLanguage(this.name, this.level);
  factory CvSpokenLanguage.fromJson(Map j) =>
      CvSpokenLanguage(_s(j['name']), _s(j['level']));
  Map<String, dynamic> toJson() => {'name': name, 'level': level};
}

class CvQuestion {
  /// Id kegiatan, atau `summary` untuk ringkasan.
  final String activityId;
  final String question;
  const CvQuestion(this.activityId, this.question);
  factory CvQuestion.fromJson(Map j) =>
      CvQuestion(_s(j['activity_id']), _s(j['question']));
  Map<String, dynamic> toJson() =>
      {'activity_id': activityId, 'question': question};
}

class CvContent {
  final CvContact contact;
  final List<CvLink> links;
  final String summarySuggestion;
  final String summary;
  final List<CvEducation> education;
  final List<CvItem> items;
  final CvSkills skills;
  final List<CvSpokenLanguage> languages;
  final List<CvQuestion> questions;

  const CvContent({
    this.contact = const CvContact(),
    this.links = const [],
    this.summarySuggestion = '',
    this.summary = '',
    this.education = const [],
    this.items = const [],
    this.skills = const CvSkills(),
    this.languages = const [],
    this.questions = const [],
  });

  CvContent copyWith(
          {String? summary, List<CvItem>? items, CvSkills? skills}) =>
      CvContent(
        contact: contact,
        links: links,
        summarySuggestion: summarySuggestion,
        summary: summary ?? this.summary,
        education: education,
        items: items ?? this.items,
        skills: skills ?? this.skills,
        languages: languages,
        questions: questions,
      );

  factory CvContent.fromJson(Map j) {
    final summary = j['summary'] is Map ? j['summary'] as Map : const {};
    return CvContent(
      contact: CvContact.fromJson(j['contact'] is Map ? j['contact'] : {}),
      links: _maps(j['links']).map(CvLink.fromJson).toList(),
      summarySuggestion: _s(summary['suggestion']),
      summary: _s(summary['text']),
      education: _maps(j['education']).map(CvEducation.fromJson).toList(),
      items: _maps(j['items']).map(CvItem.fromJson).toList(),
      skills: CvSkills.fromJson(j['skills'] is Map ? j['skills'] : {}),
      languages: _maps(j['languages']).map(CvSpokenLanguage.fromJson).toList(),
      questions: _maps(j['questions']).map(CvQuestion.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'contact': contact.toJson(),
        'links': [for (final l in links) l.toJson()],
        'summary': {'suggestion': summarySuggestion, 'text': summary},
        'education': [for (final e in education) e.toJson()],
        'items': [for (final i in items) i.toJson()],
        'skills': skills.toJson(),
        'languages': [for (final l in languages) l.toJson()],
        'questions': [for (final q in questions) q.toJson()],
      };
}

class CvTrimmed {
  final String activityId, title, reason;
  const CvTrimmed(this.activityId, this.title, this.reason);
}

/// Cara PDF memenuhi batas halaman (1, atau 2 bila kegiatan relevan ≥4).
class CvLayout {
  final int pagesAllowed, pages;
  final bool bulletsCut;
  final List<CvTrimmed> trimmed;
  const CvLayout(
      {this.pagesAllowed = 1,
      this.pages = 1,
      this.bulletsCut = false,
      this.trimmed = const []});
  factory CvLayout.fromJson(Map j) => CvLayout(
        pagesAllowed: (j['pages_allowed'] as num?)?.toInt() ?? 1,
        pages: (j['pages'] as num?)?.toInt() ?? 1,
        bulletsCut: j['bullets_cut'] == true,
        trimmed: [
          for (final t in _maps(j['trimmed']))
            CvTrimmed(_s(t['activity_id']), _s(t['title']), _s(t['reason']))
        ],
      );
}

/// Varian unduhan dari draf yang sama (spec 5.1).
const cvVariantAts = 'ats';
const cvVariantProfessional = 'professional';

class CvDocument {
  final String id, title, language, targetPosition;
  final DateTime? updatedAt;
  final CvContent content;

  /// Tata letak CV ATS.
  final CvLayout layout;

  /// Tata letak CV Profesional; sama dengan [layout] bila server lama.
  final CvLayout layoutProfessional;

  /// Diisi bila CV ini versi untuk satu lowongan.
  final CvJob? job;
  const CvDocument({
    required this.id,
    required this.title,
    required this.language,
    required this.targetPosition,
    required this.content,
    this.layout = const CvLayout(),
    this.layoutProfessional = const CvLayout(),
    this.updatedAt,
    this.job,
  });

  CvLayout layoutFor(String variant) =>
      variant == cvVariantProfessional ? layoutProfessional : layout;
  factory CvDocument.fromJson(Map j) => CvDocument(
        id: _s(j['id']),
        title: _s(j['title']),
        language: _s(j['language']),
        targetPosition: _s(j['target_position']),
        updatedAt: DateTime.tryParse(_s(j['updated_at']))?.toLocal(),
        content: CvContent.fromJson(j['content'] is Map ? j['content'] : {}),
        layout: CvLayout.fromJson(j['layout'] is Map ? j['layout'] : {}),
        layoutProfessional: CvLayout.fromJson(
            _map(_map(j['layouts'])[cvVariantProfessional] ?? j['layout'])),
        job: j['job'] is Map ? CvJob.fromJson(j['job']) : null,
      );
}

Map _map(Object? v) => v is Map ? v : const {};

/// Daftar centang foto (spec 5.2): jawaban pengguna sendiri.
class CvPhotoChecks {
  final bool formal, plainBackground, notSelfie;
  const CvPhotoChecks(
      {this.formal = false,
      this.plainBackground = false,
      this.notSelfie = false});
  bool get all => formal && plainBackground && notSelfie;
  factory CvPhotoChecks.fromJson(Map j) => CvPhotoChecks(
        formal: j['formal'] == true,
        plainBackground: j['plain_background'] == true,
        notSelfie: j['not_selfie'] == true,
      );
  Map<String, String> toFields() => {
        'formal': '$formal',
        'plain_background': '$plainBackground',
        'not_selfie': '$notSelfie',
      };
}

class CvPhotoInfo {
  final bool hasPhoto;
  final CvPhotoChecks checks;
  const CvPhotoInfo(
      {this.hasPhoto = false, this.checks = const CvPhotoChecks()});
  factory CvPhotoInfo.fromJson(Map j) => CvPhotoInfo(
        hasPhoto: j['has_photo'] == true,
        checks: CvPhotoChecks.fromJson(_map(j['checks'])),
      );
}

class CvSummary {
  final String id, title, language, targetPosition;
  final DateTime? updatedAt;

  /// Versi untuk satu lowongan; [company] kosong bila iklan tidak menyebutnya.
  final bool forJob;
  final String company;
  const CvSummary(
      this.id, this.title, this.language, this.targetPosition, this.updatedAt,
      {this.forJob = false, this.company = ''});
  factory CvSummary.fromJson(Map j) => CvSummary(
        _s(j['id']),
        _s(j['title']),
        _s(j['language']),
        _s(j['target_position']),
        DateTime.tryParse(_s(j['updated_at']))?.toLocal(),
        forJob: j['for_job'] == true,
        company: _s(j['company']),
      );
}

/// Data yang dikirim saat membuat draf.
class CvCreateInput {
  final String requestId, language, targetPosition, city;
  final List<CvEducation> education;
  final CvSkills skills;
  final List<CvSpokenLanguage> languages;
  const CvCreateInput({
    required this.requestId,
    required this.language,
    required this.targetPosition,
    required this.city,
    required this.education,
    required this.skills,
    required this.languages,
  });
  Map<String, dynamic> toJson() => {
        'request_id': requestId,
        'language': language,
        'target_position': targetPosition,
        'city': city,
        'education': [for (final e in education) e.toJson()],
        'skills': skills.toJson(),
        'languages': [for (final l in languages) l.toJson()],
      };
}
