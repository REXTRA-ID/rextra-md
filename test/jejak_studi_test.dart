import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/jejakstudi/data/education_repository.dart';
import 'package:rextra_app/features/jejakstudi/domain/education_models.dart';
import 'package:rextra_app/features/jejakstudi/presentation/education_detail_page.dart';
import 'package:rextra_app/features/jejakstudi/presentation/education_form_pages.dart';
import 'package:rextra_app/features/jejakstudi/presentation/jejak_studi_home_page.dart';
import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';
import 'package:rextra_app/features/profil_studi/study_profile.dart';

import 'support/phone_form.dart';
import 'support/guide.dart';

class _MemoryRepo extends EducationRepository {
  EducationData data;

  /// Dilempar oleh [load] / simpan berikutnya bila terisi.
  Object? loadError;
  Object? saveError;
  String? planId;
  String? finishedId;
  PlannedEducation? savedPlan;
  CompletedEducation? savedCompleted;
  final clientIds = <String>[];
  _MemoryRepo([this.data = const EducationData()]);

  @override
  Future<EducationData> load() async =>
      loadError == null ? data : throw loadError!;

  @override
  Future<void> saveOngoing(OngoingEducation e, {String? planId}) async {
    clientIds.add(e.clientId);
    if (saveError != null) throw saveError!;
    this.planId = planId;
    data = EducationData(ongoing: e, completed: data.completed);
  }

  @override
  Future<void> saveCompleted(CompletedEducation e, {String? ongoingId}) async {
    finishedId = ongoingId;
    savedCompleted = e;
  }

  @override
  Future<void> savePlanned(PlannedEducation e) async => savedPlan = e;

  @override
  Future<void> discardLocal() async => data = data.withLocal(const []);
}

class _FakePersonaRepo extends PersonaRepository {
  final completed = <String>[];

  @override
  Future<PersonaTransition?> completeMission(String missionKey) async {
    completed.add(missionKey);
    return null;
  }
}

class _FakePersonaNotifier extends PersonaNotifier {
  @override
  Future<Null> fetchExistingPersona() async => null;
}

OngoingEducation _ongoing({
  MonthYear next = const MonthYear(2099, 2),
  bool isFinal = false,
  MonthYear grad = const MonthYear(2099, 8),
}) =>
    OngoingEducation(
      id: 'o1',
      level: EducationLevel.s1,
      university: 'Institut Teknologi Sepuluh Nopember',
      faculty: 'FTEIC',
      program: 'Sistem Informasi',
      startDate: const MonthYear(2021, 8),
      estimatedGraduation: grad,
      currentSemester: 7,
      currentSemesterStart: const MonthYear(2026, 6),
      nextSemester: 8,
      nextSemesterStart: next,
      gpa: 3.6,
      isFinalSemester: isFinal,
    );

void main() {
  group('model', () {
    test('JSON roundtrip ongoing + completed', () {
      final data = EducationData(
        ongoing: _ongoing(),
        completed: const [
          CompletedEducation(
            id: 'c1',
            type: CompletedStudyType.studentExchange,
            level: EducationLevel.s1,
            university: 'Universitas Airlangga',
            program: 'Manajemen',
            startDate: MonthYear(2023, 2),
            endDate: MonthYear(2023, 7),
            exchangeProgram: 'IISMA',
            hostUniversity: 'Universitas C',
            hostCountry: 'Taiwan',
          ),
        ],
      );
      final back = EducationData.fromJson(jsonDecode(jsonEncode({
        'ongoing': data.ongoing!.toJson(),
        'completed': [for (final c in data.completed) c.toJson()],
      })));
      expect(back.ongoing!.program, 'Sistem Informasi');
      expect(back.ongoing!.nextSemesterStart, const MonthYear(2099, 2));
      expect(back.completed.single.hostCountry, 'Taiwan');
      expect(back.completed.single.title, 'Exchange - IISMA');
      expect(back.completed.single.yearRange, '2023');
    });

    test('data rusak -> kosong, bukan crash', () {
      expect(EducationData.fromJson('x').isEmpty, isTrue);
      expect(
          EducationData.fromJson({
            'ongoing': {'level': 'zz'}
          }).isEmpty,
          isTrue);
    });

    test('parseGpa', () {
      expect(parseGpa('3,75'), 3.75);
      expect(parseGpa('4'), 4);
      expect(parseGpa('4.1'), isNull);
      expect(parseGpa('abc'), isNull);
    });

    test('pengingat transisi semester & kelulusan', () {
      const now = MonthYear(2026, 12);
      expect(_ongoing(next: const MonthYear(2026, 12)).needsSemesterUpdate(now),
          isTrue);
      expect(_ongoing(next: const MonthYear(2027, 1)).needsSemesterUpdate(now),
          isFalse);
      final last = _ongoing(isFinal: true, grad: const MonthYear(2026, 11));
      expect(last.needsSemesterUpdate(now), isFalse);
      expect(last.needsGraduationUpdate(now), isTrue);
    });

    test('pengingat naik kelas dan lulus untuk sekolah', () {
      OngoingEducation at(int grade) => OngoingEducation(
          id: 'o',
          level: EducationLevel.sma,
          university: 'SMAN 3',
          program: 'IPA',
          startDate: const MonthYear(2025, 7),
          estimatedGraduation: const MonthYear(2028, 5),
          grade: grade);
      expect(at(10).needsGradeUpdate(const MonthYear(2026, 6)), isFalse);
      expect(at(10).needsGradeUpdate(const MonthYear(2026, 7)), isTrue);
      expect(at(11).needsGradeUpdate(const MonthYear(2026, 12)), isFalse);
      expect(at(12).needsGradeUpdate(const MonthYear(2030, 1)), isFalse);
      expect(at(12).needsGraduationUpdate(const MonthYear(2028, 5)), isTrue);
      expect(at(12).needsSemesterUpdate(const MonthYear(2028, 5)), isFalse);
    });

    test('userIdFromToken baca claim user_id', () {
      String b64(Map m) =>
          base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
      final token = '${b64({'alg': 'HS256'})}.${b64({'user_id': 'u-123'})}.sig';
      expect(userIdFromToken(token), 'u-123');
      expect(userIdFromToken('bukan-jwt'), isNull);
      expect(userIdFromToken(null), isNull);
    });
  });

  group('halaman', () {
    late _MemoryRepo repo;
    late _FakePersonaRepo personaRepo;
    late StudyProfile profile;

    Future<void> pump(WidgetTester tester, String location) async {
      tester.view.physicalSize = const Size(393 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final router = GoRouter(initialLocation: location, routes: [
        GoRoute(
            path: '/jejak-studi',
            builder: (_, __) => const JejakStudiHomePage()),
        GoRoute(
            path: '/jejak-studi/ditempuh',
            builder: (_, s) => OngoingEducationFormPage(
                editId: s.uri.queryParameters['id'],
                planId: s.uri.queryParameters['rencana'])),
        GoRoute(
            path: '/jejak-studi/selesai',
            builder: (_, s) => CompletedEducationFormPage(
                fromOngoingId: s.uri.queryParameters['dari'])),
        GoRoute(
            path: '/jejak-studi/rencana',
            builder: (_, __) => const PlannedEducationFormPage()),
        GoRoute(
            path: '/jejak-studi/detail/:id',
            builder: (_, s) =>
                EducationDetailPage(id: s.pathParameters['id']!)),
        GoRoute(
            path: '/jejak-studi/berhasil',
            builder: (_, __) => const Text('BERHASIL')),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          educationRepositoryProvider.overrideWithValue(repo),
          studyProfileProvider.overrideWith((_) async => profile),
          jejakPersonaRepositoryProvider.overrideWithValue(personaRepo),
          personaProvider.overrideWith((_) => _FakePersonaNotifier()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    setUp(() {
      repo = _MemoryRepo();
      personaRepo = _FakePersonaRepo();
      profile = const StudyProfile();
    });

    testWidgets('status kosong -> tombol Isi Status buka form ditempuh',
        (tester) async {
      await pump(tester, '/jejak-studi');
      expect(find.text('Belum ada status pendidikan aktif'), findsOneWidget);
      expect(find.text('Riwayat Studi'), findsNothing);

      await tester.tap(find.text('Isi Status'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Studi Ditempuh'), findsOneWidget);
    });

    for (final size in const [Size(393, 852), Size(320, 640)]) {
      testWidgets('Panduan Rexi di layar ${size.width.toInt()}',
          (tester) async {
        signInForGuide();
        await pump(tester, '/jejak-studi');
        expect(await walkGuide(tester, GuideId.jejakStudi, size: size),
            ['studi.status', 'studi.tambah']);
      });
    }

    testWidgets('status normal + riwayat tampil, pengingat semester muncul',
        (tester) async {
      repo = _MemoryRepo(EducationData(
        ongoing: _ongoing(next: const MonthYear(2020, 1)),
        completed: const [
          CompletedEducation(
            id: 'c1',
            type: CompletedStudyType.reguler,
            level: EducationLevel.d3,
            university: 'Universitas Brawijaya',
            program: 'Ilmu Komputer',
            startDate: MonthYear(2018, 8),
            endDate: MonthYear(2022, 6),
            totalSemesters: 6,
            finalGpa: 3.5,
          ),
        ],
      ));
      await pump(tester, '/jejak-studi');
      expect(find.text('S1 - Sistem Informasi'), findsOneWidget);
      expect(find.text('IPK 3.60'), findsOneWidget);
      expect(find.text('Semester 7'), findsOneWidget);
      expect(find.textContaining('Sepertinya sudah berganti semester'),
          findsOneWidget);
      expect(find.text('D3 - Ilmu Komputer'), findsOneWidget);
      expect(find.text('2018-2022'), findsOneWidget);
    });

    testWidgets('form ditempuh kosong -> semua pesan error Figma',
        (tester) async {
      await pump(tester, '/jejak-studi/ditempuh');
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      for (final msg in [
        'Jenjang pendidikan wajib dipilih',
        'Nama perguruan tinggi wajib diisi',
        'Nama fakultas wajib diisi',
        'Program studi wajib diisi',
        'Tanggal mulai perkuliahan wajib diisi',
        'Estimasi kelulusan wajib diisi',
        'Semester saat ini wajib diisi',
        'Periode mulai semester saat ini wajib diisi',
        'Semester berikutnya wajib diisi',
        'Perkiraan semester berikutnya wajib diisi',
        'IPK saat ini wajib diisi',
      ]) {
        expect(find.text(msg), findsOneWidget, reason: msg);
      }
      expect(repo.data.isEmpty, isTrue);
    });

    testWidgets('isian salah di luar layar digulir sampai terlihat',
        (tester) async {
      for (final (path, message) in [
        ('/jejak-studi/ditempuh', 'Jenjang pendidikan wajib dipilih'),
        ('/jejak-studi/selesai', 'Jenjang pendidikan wajib dipilih'),
        ('/jejak-studi/rencana', 'Jenjang tujuan wajib dipilih'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pump(tester, path);
        tester.view.physicalSize = const Size(393 * 3, 640 * 3);
        await tester.pumpAndSettle();
        await tester.drag(
            find.byType(SingleChildScrollView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Simpan Data'));
        await tester.pumpAndSettle();
        expectOnScreen(tester, message, height: 640);
      }
    });

    testWidgets('edit ditempuh -> simpan & tandai misi education_saved',
        (tester) async {
      repo = _MemoryRepo(EducationData(ongoing: _ongoing()));
      await pump(tester, '/jejak-studi/ditempuh?id=o1');
      expect(find.text('Edit Studi Ditempuh'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, '3.60'), '3.80');
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();

      expect(repo.data.ongoing!.gpa, 3.8);
      expect(personaRepo.completed, ['education_saved']);
    });

    testWidgets('form diselesaikan: Student Exchange ganti field',
        (tester) async {
      await pump(tester, '/jejak-studi/selesai');
      expect(find.text('Total Semester Ditempuh'), findsOneWidget);
      expect(find.text('Nama Program Exchange'), findsNothing);

      await tester.tap(find.text('Reguler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Exchange'));
      await tester.pumpAndSettle();

      expect(find.text('Nama Program Exchange'), findsOneWidget);
      expect(find.text('Negara Tujuan'), findsOneWidget);
      expect(find.text('Total Semester Ditempuh'), findsNothing);
    });

    testWidgets('gagal memuat: penjelasan dan Coba lagi di semua halaman',
        (tester) async {
      for (final path in [
        '/jejak-studi',
        '/jejak-studi/ditempuh',
        '/jejak-studi/selesai',
        '/jejak-studi/rencana',
        '/jejak-studi/detail/o1',
      ]) {
        repo = _MemoryRepo()
          ..loadError = const EducationException('Tidak terhubung.');
        await tester.pumpWidget(const SizedBox());
        await pump(tester, path);
        expect(find.text('Tidak terhubung.'), findsOneWidget, reason: path);
        repo.loadError = null;
        await tester.tap(find.text('Coba lagi'));
        await tester.pumpAndSettle();
        expect(find.text('Coba lagi'), findsNothing, reason: path);
      }
    });

    testWidgets('gagal menyimpan: isian tetap ada dan id percobaan sama',
        (tester) async {
      repo = _MemoryRepo(EducationData(ongoing: _ongoing()))
        ..saveError = const EducationException('Tidak terhubung.');
      await pump(tester, '/jejak-studi/ditempuh?id=o1');
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(find.text('Tidak terhubung.'), findsOneWidget);
      expect(find.text('Sistem Informasi'), findsOneWidget);
      expect(personaRepo.completed, isEmpty);
      repo.saveError = null;
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(repo.clientIds.toSet(), hasLength(1));
    });

    testWidgets('siswa SMA: form terisi dari profil, tanpa kolom kuliah',
        (tester) async {
      profile = const StudyProfile(
          kind: StudyKind.sma,
          institution: 'SMAN 3',
          grade: 11,
          major: noSmaMajor);
      await pump(tester, '/jejak-studi/ditempuh');
      expect(find.text('SMAN 3'), findsOneWidget);
      expect(find.text('Kelas 11'), findsOneWidget);
      expect(find.text(noSmaMajor), findsOneWidget);
      expect(find.text('Nama Fakultas'), findsNothing);
      expect(find.text('IPK Saat Ini'), findsNothing);

      Future<void> month(String hint) async {
        await tester.tap(find.text(hint));
        await tester.pumpAndSettle();
      }

      await month('Pilih bulan dan tahun mulai');
      await tester.tap(find.text('Jul'));
      await tester.pumpAndSettle();
      await month('Pilih bulan dan tahun estimasi lulus');
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mei'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      final saved = repo.data.ongoing!;
      expect(saved.grade, 11);
      expect(saved.program, isEmpty, reason: 'tidak boleh tercetak di CV');
      expect(saved.clientId, isNotEmpty);
      expect(personaRepo.completed, ['education_saved']);
    });

    testWidgets('kartu sekolah menampilkan kelas dan bisa diperbarui',
        (tester) async {
      repo = _MemoryRepo(const EducationData(
          ongoing: OngoingEducation(
              id: 'o1',
              level: EducationLevel.smk,
              university: 'SMKN 1',
              program: 'RPL',
              startDate: MonthYear(2020, 7),
              estimatedGraduation: MonthYear(2099, 5),
              grade: 10)));
      await pump(tester, '/jejak-studi');
      expect(find.text('SMK - RPL'), findsOneWidget);
      expect(find.text('Kelas 10'), findsOneWidget);
      expect(find.textContaining('IPK'), findsNothing);
      expect(find.textContaining('naik kelas'), findsOneWidget);
      await tester.tap(find.text('Perbarui Kelas'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(Dialog), matching: find.text('Kelas 10')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kelas 13'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Kelas'));
      await tester.pumpAndSettle();
      expect(repo.data.ongoing!.grade, 13);
    });

    testWidgets('menyelesaikan sekolah meminta data sekolah, bukan IPK',
        (tester) async {
      repo = _MemoryRepo(const EducationData(
          ongoing: OngoingEducation(
              id: 'o1',
              level: EducationLevel.sma,
              university: 'SMAN 3',
              program: '',
              startDate: MonthYear(2023, 7),
              estimatedGraduation: MonthYear(2026, 5),
              grade: 12)));
      await pump(tester, '/jejak-studi/selesai?dari=o1');
      expect(find.text('IPK Final'), findsNothing);
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(repo.finishedId, 'o1');
      expect(repo.savedCompleted!.program, isEmpty);
      expect(repo.savedCompleted!.faculty, isNull);
    });

    testWidgets('rencana disimpan tanpa menyelesaikan misi', (tester) async {
      await pump(tester, '/jejak-studi/rencana');
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(find.text('Jenjang tujuan wajib dipilih'), findsOneWidget);
      await tester.tap(find.text('Pilih jenjang tujuan'));
      await tester.pumpAndSettle();
      expect(find.text('SMK'), findsNothing);
      await tester.tap(find.text('Magister S2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih bulan dan tahun mulai'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sep'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih bulan dan tahun selesai'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(repo.savedPlan!.level, EducationLevel.s2);
      expect(personaRepo.completed, isEmpty);
    });

    const plan = PlannedEducation(
        id: 'p1',
        level: EducationLevel.s2,
        startDate: MonthYear(2027, 9),
        endDate: MonthYear(2029, 8));

    testWidgets('Mulai Studi membuka form berisi rencana', (tester) async {
      repo = _MemoryRepo(const EducationData(planned: [plan]));
      await pump(tester, '/jejak-studi');
      expect(find.text('Kampus belum ditentukan'), findsOneWidget);
      await tester.tap(find.text('Mulai Studi'));
      await tester.pumpAndSettle();
      expect(find.text('Magister S2'), findsOneWidget);
      expect(find.text('September 2027'), findsNWidgets(2));
      for (final (hint, value) in [
        ('Masukkan nama perguruan tinggi', 'UGM'),
        ('Masukkan nama fakultas', 'Teknik'),
        ('Masukkan nama program studi', 'Informatika'),
      ]) {
        await tester.enterText(find.widgetWithText(TextField, hint), value);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih bulan dan tahun dimulai'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Feb'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(repo.planId, 'p1');
      expect(repo.data.ongoing!.gpa, isNull,
          reason: 'semester 1 belum ada IPK');
    });

    testWidgets('rencana tidak bisa dimulai selama ada studi berjalan',
        (tester) async {
      repo = _MemoryRepo(
          EducationData(ongoing: _ongoing(), planned: const [plan]));
      await pump(tester, '/jejak-studi/detail/p1');
      expect(find.text('Belum ditentukan'), findsNWidgets(2));
      await tester.tap(find.text('Mulai Studi'));
      await tester.pump();
      expect(find.textContaining('Selesaikan dulu'), findsOneWidget);
    });

    testWidgets('data lama yang ditolak terlihat dan bisa dihapus',
        (tester) async {
      repo = _MemoryRepo(const EducationData(local: [
        LocalEducation('S1 - Informatika', 'nama institusi wajib diisi')
      ]));
      await pump(tester, '/jejak-studi');
      expect(find.text('S1 - Informatika: nama institusi wajib diisi'),
          findsOneWidget);
      await tester.tap(find.text('Hapus data lama'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus data lama'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Data lama di HP ini'), findsNothing);
    });
  });
}
