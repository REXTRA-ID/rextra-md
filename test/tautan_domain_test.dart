import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/tautan/domain/link_platforms.dart';

void main() {
  group('kelompok bidang dari Rencana Karier', () {
    test('Teknologi dan posisi developer: IT', () {
      expect(fieldGroupsFor(['Teknologi'], []), {FieldGroup.it});
      expect(fieldGroupsFor([], ['Backend Developer']), {FieldGroup.it});
      expect(fieldGroupsFor(['Data & Analitik'], []), {FieldGroup.it});
    });
    test('Desain & Kreatif dan UI/UX Designer: desain', () {
      expect(fieldGroupsFor(['Desain & Kreatif'], []), {FieldGroup.design});
      expect(fieldGroupsFor([], ['UI/UX Designer']), {FieldGroup.design});
    });
    test('Pemasaran, Bisnis, Pendidikan, HR: sosial/people', () {
      expect(fieldGroupsFor(['Pemasaran Digital'], []), {FieldGroup.people});
      expect(fieldGroupsFor([], ['HR Generalist']), {FieldGroup.people});
      expect(fieldGroupsFor(['Bisnis', 'Pendidikan'], []), {FieldGroup.people});
    });
    test('campuran dan kosong', () {
      expect(fieldGroupsFor(['Teknologi'], ['UI/UX Designer']),
          {FieldGroup.it, FieldGroup.design});
      expect(fieldGroupsFor([], []), isEmpty);
    });
  });

  group('saran tautan', () {
    test('selalu LinkedIn dan Link Portofolio', () {
      expect(suggestedPlatforms({}),
          [LinkPlatform.linkedin, LinkPlatform.portfolio]);
    });
    // Link Portofolio tepat setelah LinkedIn supaya selalu masuk 4 teratas
    // yang dimuat CV.
    test('IT: LinkedIn, Link Portofolio, lalu GitHub', () {
      final s = suggestedPlatforms({FieldGroup.it});
      expect(s.take(3), [
        LinkPlatform.linkedin,
        LinkPlatform.portfolio,
        LinkPlatform.github,
      ]);
      expect(s, containsAll([LinkPlatform.gitlab, LinkPlatform.kaggle]));
    });
    test('desain: Link Portofolio masuk 4 teratas', () {
      expect(suggestedPlatforms({FieldGroup.design}).take(4), [
        LinkPlatform.linkedin,
        LinkPlatform.portfolio,
        LinkPlatform.behance,
        LinkPlatform.dribbble,
      ]);
    });
    test('sosial/people: Instagram, TikTok, X tanpa duplikat', () {
      final s = suggestedPlatforms({FieldGroup.people, FieldGroup.design});
      expect(s, containsAll([LinkPlatform.tiktok, LinkPlatform.x]));
      expect(s.toSet().length, s.length);
    });
  });

  group('cek isian tautan', () {
    test('username atau tautan ke situs platformnya diterima', () {
      expect(linkError(LinkPlatform.github, 'hans-dev'), isNull);
      expect(linkError(LinkPlatform.instagram, '@karya.hans'), isNull);
      expect(linkError(LinkPlatform.linkedin, 'linkedin.com/in/hans'), isNull);
      expect(linkError(LinkPlatform.portfolio, 'notion.so/hans'), isNull);
      expect(
          linkError(LinkPlatform.github, ''), isNull); // kosong = tidak dipakai
    });
    test('situs lain atau username tidak valid ditolak dengan alasan', () {
      expect(linkError(LinkPlatform.github, 'https://gitlab.com/abc'),
          'Tautan harus ke github.com');
      expect(linkError(LinkPlatform.github, 'github.com.evil.io/abc'),
          'Tautan harus ke github.com');
      expect(linkError(LinkPlatform.instagram, 'nama saya'),
          'Isi username atau tautan profil instagram.com');
      expect(linkError(LinkPlatform.github, 'github.com'),
          'Tautkan ke profilmu, bukan halaman utama');
      expect(linkError(LinkPlatform.portfolio, 'bukan tautan'),
          'Tautan tidak valid. Contoh: namakamu.com atau notion.so/...');
    });
    test('akun media sosial diberi peringatan', () {
      expect(LinkPlatform.instagram.isSocial, isTrue);
      expect(LinkPlatform.tiktok.isSocial, isTrue);
      expect(LinkPlatform.github.isSocial, isFalse);
    });
  });
}
