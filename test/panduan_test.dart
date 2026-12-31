import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/phone_back.dart';
import 'package:rextra_app/core/phone_frame.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:rextra_app/features/panduan/guide_pages.dart';
import 'package:rextra_app/features/panduan/guide_spotlight.dart';
import 'package:rextra_app/features/panduan/guide_store.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_missions.dart';
import 'package:rextra_app/features/persona/presentation/persona_welcome_page.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fixed_persona.dart';
import 'support/guide.dart';

/// Halaman dengan tiga bagian Kegiatan; [filter] bisa muncul belakangan.
class _Page extends StatelessWidget {
  const _Page({this.ready = true, this.filter = true, this.onAdd});
  final bool ready;
  final bool filter;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GuideHost(
          GuideId.kegiatan,
          ready: ready,
          child: ListView(children: [
            const Text('HALAMAN'),
            const GuideTarget('kegiatan.jelajah',
                child: SizedBox(height: 80, child: Text('Jelajah'))),
            GuideTarget('kegiatan.tambah',
                child: ElevatedButton(
                    onPressed: onAdd, child: const Text('Tambah'))),
            if (filter) ...[
              const SizedBox(height: 700),
              const GuideTarget('kegiatan.saringan',
                  child: SizedBox(height: 50, child: Text('Saring'))),
            ],
          ]),
        ),
      );
}

Future<ProviderContainer> _pump(WidgetTester tester, Widget page,
    {GuideStore? store,
    PersonaType persona = PersonaType.pathfinder,
    bool framed = false,
    double width = 393}) async {
  tester.view.physicalSize = Size(width, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey<NavigatorState>();
  final c = ProviderContainer(overrides: [
    personaProvider.overrideWith((_) => FixedPersona(personaState(persona))),
    if (store != null) guideStoreProvider.overrideWithValue(store),
  ]);
  addTearDown(c.dispose);
  Widget text(String t) => Scaffold(body: Text(t));
  final router = GoRouter(navigatorKey: key, initialLocation: '/uji', routes: [
    GoRoute(path: '/uji', builder: (_, __) => page),
    GoRoute(path: '/home', builder: (_, __) => text('BERANDA')),
    GoRoute(path: '/splash', builder: (_, __) => text('SPLASH')),
    GoRoute(path: '/cv', builder: (_, __) => text('CV')),
    GoRoute(path: '/persona/intro', builder: (_, __) => text('INTRO')),
    GoRoute(path: '/persona/result', builder: (_, __) => text('MISI')),
    GoRoute(
        path: '/persona/perkenalan',
        builder: (_, s) =>
            GuideIntroPage(replay: s.uri.queryParameters['ulang'] == '1')),
    GoRoute(
        path: '/persona/naik/:to',
        builder: (_, s) => GuideUpgradePage(
            to: PersonaType.values.byName(s.pathParameters['to']!))),
    GoRoute(
        path: '/kenali/fit-check/pick',
        builder: (_, __) => text('UJI KECOCOKAN')),
  ]);
  final app = MaterialApp.router(
    routerConfig: withPhoneBack(router),
    builder: (_, child) =>
        PersonaUpgradeListener(navigatorKey: key, child: child!),
  );
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: framed ? PhoneFrame(enabled: true, child: app) : app,
  ));
  await tester.pumpAndSettle();
  return c;
}

Future<void> _tapGuide(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: guideCard, matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  test('panduan ringkas, id tidak berulang, pindah halaman paling akhir', () {
    final ids = [
      for (final steps in guideSteps.values)
        for (final s in steps) s.id
    ];
    expect(guideSteps.keys, containsAll(GuideId.values));
    expect(ids.toSet().length, ids.length);
    for (final e in guideSteps.entries) {
      expect(e.value.length, lessThanOrEqualTo(8), reason: '${e.key}');
      for (final s in e.value) {
        expect(s.tap == GuideTap.away, s.tap != null && s == e.value.last,
            reason: s.id);
      }
      // Membeli tidak pernah dipaksa.
      if (skippableGuides.contains(e.key)) {
        expect(e.value.every((s) => s.tap == null), isTrue);
      }
    }
  });

  test('catatan terpisah antarakun dan bertahan sesudah masuk lagi', () async {
    signInForGuide();
    var user = 'akun-1';
    GuideStore open() => GuideStore(token: () async => fakeToken(user));
    final store = open();
    expect(await store.load(), isEmpty);
    await store.mark(['cv.buat']);
    user = 'akun-2';
    expect(await store.load(), isEmpty);
    user = 'akun-1';
    expect(await store.load(), {'cv.buat'});
    expect(await open().load(), {'cv.buat'});
    expect(await GuideStore(token: () async => null).load(), isNull);
    expect(await GuideStore(token: () async => 'rusak').load(), isNull);
  });

  testWidgets('tanpa akun, panduan tidak muncul', (tester) async {
    await _pump(tester, const _Page());
    await waitGuide(tester);
    expect(guideCard, findsNothing);
  });

  testWidgets('semua langkah sekali jalan, halaman kembali ke posisi semula',
      (tester) async {
    signInForGuide();
    await _pump(tester, const _Page());
    expect(await walkGuide(tester, GuideId.kegiatan),
        ['kegiatan.jelajah', 'kegiatan.tambah', 'kegiatan.saringan']);
    expect(find.text('HALAMAN'), findsOneWidget);
    expect(tester.getTopLeft(find.text('HALAMAN')).dy, 0);
    await waitGuide(tester);
    expect(guideCard, findsNothing);
  });

  testWidgets('mengetuk sorotan sama dengan Lanjut, tombol asli tidak tertekan',
      (tester) async {
    signInForGuide();
    var added = 0;
    await _pump(tester, _Page(onAdd: () => added++));
    await waitGuide(tester);
    await tester.tap(find.byKey(const Key('panduan-sorotan')));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('panduan-sorotan')));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(added, 0);
  });

  testWidgets('Lewati hanya di halaman pembelian, menandai semuanya',
      (tester) async {
    signInForGuide();
    final c = await _pump(
        tester,
        const Scaffold(
            body: GuideHost(GuideId.token,
                child: Column(children: [
                  GuideTarget('token.saldo',
                      child: SizedBox(height: 80, child: Text('Saldo'))),
                  GuideTarget('token.paket',
                      child: SizedBox(height: 80, child: Text('Paket'))),
                ]))));
    await waitGuide(tester);
    await _tapGuide(tester, 'Lewati');
    expect(guideCard, findsNothing);
    expect(await c.read(guideStoreProvider).load(),
        {for (final s in guideSteps[GuideId.token]!) s.id});
  });

  testWidgets(
      'kembali menutup panduan; sisanya lanjut saat halaman dibuka lagi',
      (tester) async {
    signInForGuide();
    final c = await _pump(tester, const Scaffold(body: Text('BAWAH')));
    void open() => Navigator.of(tester.element(find.text('BAWAH')))
        .push(MaterialPageRoute<void>(builder: (_) => const _Page()))
        .ignore();
    open();
    await tester.pumpAndSettle();
    await waitGuide(tester);
    await _tapGuide(tester, 'Lanjut');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(guideCard, findsNothing);
    expect(find.text('HALAMAN'), findsOneWidget);
    expect(await c.read(guideStoreProvider).load(), {'kegiatan.jelajah'});
    // Pengguna tidak dikurung: panduannya tidak langsung muncul lagi.
    await waitGuide(tester);
    expect(guideCard, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('HALAMAN'), findsNothing);
    open();
    await tester.pumpAndSettle();
    expect(await walkGuide(tester, GuideId.kegiatan),
        ['kegiatan.tambah', 'kegiatan.saringan']);
  });

  testWidgets('langkah wajib ketuk: fiturnya benar-benar tertekan',
      (tester) async {
    signInForGuide();
    final semantics = tester.ensureSemantics();
    final tab = ValueNotifier('PROFIL');
    addTearDown(tab.dispose);
    var opened = 0;
    final c = await _pump(
        tester,
        Scaffold(
            body: GuideHost(GuideId.profesi,
                child: Column(children: [
                  GuideTarget('profesi.tab_kualifikasi',
                      onTap: () => tab.value = 'KUALIFIKASI',
                      child: const SizedBox(height: 60, child: Text('Tab'))),
                  GuideTarget('profesi.isi',
                      child: ValueListenableBuilder(
                          valueListenable: tab,
                          builder: (_, v, __) =>
                              SizedBox(height: 60, child: Text(v)))),
                  GuideTarget('profesi.kecocokan',
                      onTap: () => opened++,
                      child: const SizedBox(height: 60, child: Text('Cek'))),
                ]))));
    await waitGuide(tester);
    await _tapGuide(tester, 'Lanjut');
    // Mengetuk di luar sorotan tidak berpengaruh.
    expect(find.text('Ketuk yang menyala'), findsOneWidget);
    await tester.tapAt(const Offset(200, 800));
    await tester.pumpAndSettle();
    expect(tab.value, 'PROFIL');
    expect(find.bySemanticsLabel('Ketuk di sini untuk lanjut'), findsOneWidget);
    final hole = find.byKey(const Key('panduan-sorotan'));
    await tester.tap(hole);
    await tester.pumpAndSettle();
    expect(tab.value, 'KUALIFIKASI');
    // Keluar sebelum penjelasannya dibaca: ganti tabnya belum selesai.
    expect(find.text('Bekal yang dibutuhkan'), findsOneWidget);
    expect(await c.read(guideStoreProvider).load(), isEmpty);
    await _tapGuide(tester, 'Lanjut'); // kualifikasi
    await _tapGuide(tester, 'Lanjut'); // prospek
    expect(opened, 0);
    await tester.tap(hole);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(guideCard, findsNothing);
    expect(
        await c.read(guideStoreProvider).load(),
        containsAll([
          'profesi.tab_kualifikasi',
          'profesi.kualifikasi',
          'profesi.kecocokan'
        ]));
    semantics.dispose();
  });

  testWidgets('bagian hilang di tengah cerita: layar tidak tertinggal redup',
      (tester) async {
    signInForGuide();
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    await _pump(
        tester,
        Scaffold(
            body: GuideHost(GuideId.kegiatan,
                child: ValueListenableBuilder(
                    valueListenable: there,
                    builder: (_, v, __) => v
                        ? const GuideTarget('kegiatan.jelajah',
                            child: SizedBox(height: 80, child: Text('ADA')))
                        : const Text('KOSONG')))));
    await waitGuide(tester);
    expect(guideCard, findsOneWidget);
    there.value = false;
    await tester.pumpAndSettle();
    expect(guideCard, findsNothing);
    expect(find.byKey(const Key('panduan-sorotan')), findsNothing);
    expect(
        ModalRoute.of(tester.element(find.text('KOSONG')))!.isCurrent, isTrue);
  });

  testWidgets('bagian yang belum ada dijelaskan nanti saat muncul',
      (tester) async {
    signInForGuide();
    final filter = ValueNotifier(false);
    addTearDown(filter.dispose);
    await _pump(
        tester,
        ValueListenableBuilder(
            valueListenable: filter, builder: (_, v, __) => _Page(filter: v)));
    expect(await walkGuide(tester, GuideId.kegiatan),
        ['kegiatan.jelajah', 'kegiatan.tambah']);
    filter.value = true;
    await tester.pumpAndSettle();
    expect(await walkGuide(tester, GuideId.kegiatan), ['kegiatan.saringan']);
  });

  testWidgets('menunggu isi halaman dimuat', (tester) async {
    signInForGuide();
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    await _pump(
        tester,
        ValueListenableBuilder(
            valueListenable: ready, builder: (_, v, __) => _Page(ready: v)));
    await waitGuide(tester);
    expect(guideCard, findsNothing);
    ready.value = true;
    await tester.pump();
    await waitGuide(tester);
    expect(guideCard, findsOneWidget);
  });

  testWidgets('tidak muncul di atas dialog, muncul setelah dialog ditutup',
      (tester) async {
    signInForGuide();
    await _pump(tester, const _Page());
    final nav = Navigator.of(tester.element(find.text('HALAMAN')));
    showDialog<void>(
        context: nav.context,
        builder: (_) => const AlertDialog(title: Text('DIALOG'))).ignore();
    await waitGuide(tester);
    expect(guideCard, findsNothing);
    nav.pop();
    await tester.pumpAndSettle();
    await waitGuide(tester);
    expect(guideCard, findsOneWidget);
  });

  testWidgets('ketuk ganda di langkah terakhir hanya menutup panduan',
      (tester) async {
    signInForGuide(seen: {'kegiatan.jelajah', 'kegiatan.tambah'});
    await _pump(tester, const Scaffold(body: Text('BAWAH')));
    // Halaman uji ditumpuk di atas halaman lain.
    Navigator.of(tester.element(find.text('BAWAH')))
        .push(MaterialPageRoute<void>(builder: (_) => const _Page()))
        .ignore();
    await tester.pumpAndSettle();
    await waitGuide(tester);
    expect(find.text('Siap!'), findsOneWidget);
    final at = tester.getCenter(find.text('Siap!'));
    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(guideCard, findsNothing);
    expect(tester.getTopLeft(find.text('HALAMAN')).dy, 0);
    expect(find.text('HALAMAN'), findsOneWidget);
  });

  testWidgets('pengumuman naik persona menutup panduan tanpa menandainya',
      (tester) async {
    signInForGuide();
    final c = await _pump(tester, const _Page());
    await waitGuide(tester);
    expect(guideCard, findsOneWidget);
    c.read(personaTransitionProvider.notifier).state = const PersonaTransition(
        from: PersonaType.pathfinder, to: PersonaType.builder, message: '');
    await tester.pumpAndSettle();
    expect(guideCard, findsNothing);
    expect(find.text('Kamu naik ke Builder'), findsOneWidget);
    await waitGuide(tester);
    expect(guideCard, findsNothing);
    await tester.tap(find.text('Nanti'));
    await tester.pumpAndSettle();
    await waitGuide(tester);
    expect(guideCard, findsOneWidget);
  });

  testWidgets('sesi berakhir di tengah panduan: panduan ikut hilang',
      (tester) async {
    signInForGuide();
    await _pump(tester, const _Page());
    await waitGuide(tester);
    GoRouter.of(tester.element(find.text('HALAMAN'))).go('/splash');
    await tester.pumpAndSettle();
    expect(guideCard, findsNothing);
    expect(find.text('SPLASH'), findsOneWidget);
  });

  testWidgets('di bingkai HP versi browser, sorotan tepat di bagiannya',
      (tester) async {
    signInForGuide();
    await _pump(tester, const _Page(), framed: true, width: 1200);
    await waitGuide(tester);
    final target = tester.getRect(find.text('Jelajah'));
    final hole = tester.getRect(find.byKey(const Key('panduan-sorotan')));
    expect(hole.top <= target.top && hole.bottom >= target.bottom, isTrue);
    expect(hole.left, greaterThan(380));
  });

  testWidgets('isi di belakang panduan tidak dibacakan', (tester) async {
    signInForGuide();
    final semantics = tester.ensureSemantics();
    await _pump(tester, const _Page());
    await waitGuide(tester);
    final labels = <String>[];
    void walk(SemanticsNode n) {
      labels.add(n.label);
      n.visitChildren((c) {
        walk(c);
        return true;
      });
    }

    walk(tester
        .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    final read = labels.join('|');
    expect(read, isNot(contains('HALAMAN')));
    expect(read, contains(guideSteps[GuideId.kegiatan]!.first.title));
    expect(read, contains('Langkah 1 dari 3'));
    semantics.dispose();
  });

  group('gambaran singkat', () {
    testWidgets('perkenalan Rexi, tiga layar, lalu tes persona',
        (tester) async {
      signInForGuide();
      final c = await _pump(tester, const PersonaWelcomePage());
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      for (final s in introSlides) {
        expect(find.text(s.title), findsOneWidget);
        await tester.tap(find.text(s == introSlides.last ? 'Mulai' : 'Lanjut'));
        await tester.pumpAndSettle();
      }
      expect(find.text('INTRO'), findsOneWidget);
      expect(await c.read(guideStoreProvider).load(), contains(introSeenId));
    });

    testWidgets('sudah pernah dilihat: langsung ke tes persona',
        (tester) async {
      signInForGuide(seen: {introSeenId});
      await _pump(tester, const PersonaWelcomePage());
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      expect(find.text('INTRO'), findsOneWidget);
    });

    testWidgets('Lewati langsung ke tes persona', (tester) async {
      signInForGuide();
      await _pump(tester, const PersonaWelcomePage());
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      expect(find.text('INTRO'), findsOneWidget);
    });
  });

  group('naik persona', () {
    for (final (to, action, page) in [
      (PersonaType.builder, 'Coba Uji Kecocokan', 'UJI KECOCOKAN'),
      (PersonaType.achiever, 'Buka CV Generator', 'CV'),
    ]) {
      testWidgets('ke ${to.name}: yang baru terbuka, lalu mencobanya',
          (tester) async {
        final c = await _pump(tester, const Scaffold(body: Text('HALAMAN')));
        c.read(personaTransitionProvider.notifier).state = PersonaTransition(
            from: PersonaType.pathfinder, to: to, message: '');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat yang Baru'));
        await tester.pumpAndSettle();
        final slides = upgradeGuide(to)!.slides;
        for (final s in slides) {
          expect(find.text(s.title), findsOneWidget);
          if (s == slides.last) break;
          await tester.tap(find.text('Lanjut'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(find.text(page), findsOneWidget);
      });
    }

    testWidgets('daftar misi baru tetap bisa dibuka', (tester) async {
      await _pump(tester, const GuideUpgradePage(to: PersonaType.builder));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Misi Baru'));
      await tester.pumpAndSettle();
      expect(find.text('MISI'), findsOneWidget);
    });
  });

  group('daftar Panduan Rexi', () {
    testWidgets(
        'Pathfinder: syarat tampil, baris terkunci tidak membuka apa pun',
        (tester) async {
      signInForGuide();
      await _pump(tester, const GuideListPage());
      expect(find.text('Terbuka saat kamu menjadi Builder'), findsOneWidget);
      expect(find.text('Terbuka saat kamu menjadi Achiever'), findsNWidgets(2));
      await tester.ensureVisible(find.text('CV Generator'));
      await tester.tap(find.text('CV Generator'));
      await tester.pumpAndSettle();
      expect(find.text('Panduan Rexi'), findsOneWidget);
    });

    testWidgets('Achiever: membuka CV dan panduannya diulang', (tester) async {
      signInForGuide(seen: {'cv.buat', 'cv.foto', 'kalender.bulan'});
      final c = await _pump(tester, const GuideListPage(),
          persona: PersonaType.achiever);
      await tester.ensureVisible(find.text('CV Generator'));
      await tester.tap(find.text('CV Generator'));
      await tester.pumpAndSettle();
      expect(find.text('CV'), findsOneWidget);
      expect(await c.read(guideStoreProvider).load(), {'kalender.bulan'});
    });

    testWidgets('pembayaran dibaca di tempat; Tampilkan semua lagi mengulang',
        (tester) async {
      signInForGuide(seen: {'cv.buat', introSeenId});
      final c = await _pump(tester, const GuideListPage());
      await tester.ensureVisible(find.text('Ringkasan dan pembayaran'));
      await tester.tap(find.text('Ringkasan dan pembayaran'));
      await tester.pumpAndSettle();
      expect(find.text('Kita cek bareng dulu'), findsOneWidget);
      expect(find.textContaining('Cek status pembayaran'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tampilkan semua lagi'));
      await tester.tap(find.text('Tampilkan semua lagi'));
      await tester.pumpAndSettle();
      expect(await c.read(guideStoreProvider).load(), isEmpty);
    });
  });
}
