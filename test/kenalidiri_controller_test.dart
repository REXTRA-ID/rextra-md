import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/data/models/career_profile_models.dart';
import 'package:rextra_app/features/kenalidiri/kenalidiri_controller.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

ProviderContainer _container(
  PersonaState persona, {
  Map<String, FakeReply> replies = const {},
  FixedPersona? notifier,
}) {
  final fake = FakeAdapter(Map.of(replies));
  final c = ProviderContainer(overrides: [
    personaProvider.overrideWith((ref) => notifier ?? FixedPersona(persona)),
    careerProfileApiProvider
        .overrideWithValue(CareerProfileApi(fakeDio(fake))),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('gate', () {
    test('tanpa persona -> needsPersona', () {
      final c = _container(personaState(null));
      expect(c.read(kenaliDiriProvider).gate, KenaliGate.needsPersona);
    });

    test('persona tanpa education_saved -> needsEducation', () {
      final c = _container(personaState(PersonaType.builder));
      expect(c.read(kenaliDiriProvider).gate, KenaliGate.needsEducation);
    });

    test('persona dan pendidikan lengkap -> open', () {
      final c = _container(personaState(PersonaType.builder, education: true));
      expect(c.read(kenaliDiriProvider).gate, KenaliGate.open);
    });

    test('gerbang ikut berubah saat persona diperbarui', () {
      final notifier = FixedPersona(personaState(null));
      final c = _container(personaState(null), notifier: notifier);
      expect(c.read(kenaliDiriProvider).gate, KenaliGate.needsPersona);
      notifier.set(personaState(PersonaType.achiever, education: true));
      expect(c.read(kenaliDiriProvider).gate, KenaliGate.open);
    });
  });

  group('badge Tes Profil Karier', () {
    test('Pathfinder -> wajib', () {
      final c = _container(personaState(PersonaType.pathfinder, education: true));
      expect(c.read(kenaliDiriProvider).careerProfileBadge,
          AssessmentBadgeType.wajib);
    });

    test('Builder dan Achiever -> disarankan', () {
      for (final t in [PersonaType.builder, PersonaType.achiever]) {
        final c = _container(personaState(t, education: true));
        expect(c.read(kenaliDiriProvider).careerProfileBadge,
            AssessmentBadgeType.disarankan);
      }
    });
  });

  test('state awal: riwayat kosong, saldo belum diketahui', () {
    final c = _container(personaState(PersonaType.builder, education: true));
    final s = c.read(kenaliDiriProvider);
    expect(s.history, isEmpty);
    expect(s.balance, isNull);
  });

  test('load mengisi saldo dan riwayat dari server', () async {
    final c = _container(
      personaState(PersonaType.builder, education: true),
      replies: {
        'GET /token/wallet/balance': FakeReply(200, fixture('wallet_balance.json')),
        'GET /kenali-diri/history': FakeReply(200, fixture('history.json')),
      },
    );
    await c.read(kenaliDiriProvider.notifier).load();
    final s = c.read(kenaliDiriProvider);
    expect(s.balance, 0);
    expect(s.history, isNotEmpty);
    expect(s.loading, isFalse);
    expect(s.error, isNull);
  });

  test('load gagal: error terisi, loading selesai', () async {
    final c = _container(
      personaState(PersonaType.builder, education: true),
      replies: {
        'GET /token/wallet/balance':
            const FakeReply(500, {'success': false, 'message': 'boom'}),
        'GET /kenali-diri/history': FakeReply(200, fixture('history.json')),
      },
    );
    await c.read(kenaliDiriProvider.notifier).load();
    final s = c.read(kenaliDiriProvider);
    expect(s.loading, isFalse);
    expect(s.error, isNotNull);
  });

  group('redeem', () {
    test('sukses memperbarui saldo', () async {
      final c = _container(
        personaState(PersonaType.builder, education: true),
        replies: {
          'POST /vouchers/redeem': FakeReply(200, fixture('redeem.json')),
        },
      );
      final r =
          await c.read(kenaliDiriProvider.notifier).redeem('rextra-bvcn');
      expect(r.tokensAdded, 5);
      expect(c.read(kenaliDiriProvider).balance, 5);
    });

    test('404 -> "Kode akses tidak ditemukan."', () async {
      final c = _container(
        personaState(PersonaType.builder, education: true),
        replies: {
          'POST /vouchers/redeem': FakeReply(404, fixture('error_404_code.json')),
        },
      );
      await expectLater(
        c.read(kenaliDiriProvider.notifier).redeem('X'),
        throwsA(isA<KenaliError>().having(
            (e) => e.message, 'message', 'Kode akses tidak ditemukan.')),
      );
      expect(c.read(kenaliDiriProvider).balance, isNull);
    });

    test('409 -> "Kode akses sudah dipakai."', () async {
      final c = _container(
        personaState(PersonaType.builder, education: true),
        replies: {
          'POST /vouchers/redeem':
              FakeReply(409, fixture('error_409_redeemed.json')),
        },
      );
      await expectLater(
        c.read(kenaliDiriProvider.notifier).redeem('X'),
        throwsA(isA<KenaliError>().having(
            (e) => e.message, 'message', 'Kode akses sudah dipakai.')),
      );
    });
  });

  test('pesan sukses redeem', () {
    expect(
      redeemSuccessMessage(
          const RedeemResult(code: 'A', tokensAdded: 3, balance: 8)),
      '+3 token masuk. Saldo sekarang 8.',
    );
  });

  test('historyTabOf memetakan status riwayat ke tab', () {
    HistoryEntry e(String s) =>
        HistoryEntry(id: 1, historyStatus: s, startedAt: DateTime(2026));
    expect(historyTabOf(e('completed')), HistoryTabType.selesai);
    expect(historyTabOf(e('ongoing')), HistoryTabType.berlangsung);
    expect(historyTabOf(e('abandoned')), HistoryTabType.dibatalkan);
  });
}
