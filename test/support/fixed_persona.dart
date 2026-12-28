import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart'
    show educationMissionKey;
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'fake_adapter.dart';

/// A persona notifier with a fixed state that never calls the backend.
class FixedPersona extends PersonaNotifier {
  FixedPersona(PersonaState initial) {
    state = initial;
  }

  void set(PersonaState next) => state = next;

  @override
  Future<PersonaStatus?> fetchExistingPersona() async => null;
}

PersonaState personaState(PersonaType? type, {bool education = false}) =>
    PersonaState(
      finalPersona: type,
      missionStatus: {educationMissionKey: education},
    );

/// Overrides so pages that record persona missions talk to [adapter]
/// (`PUT /persona/mission/complete`) instead of the network.
List<Override> missionOverrides(FakeAdapter adapter, {PersonaState? state}) => [
      personaRepositoryProvider
          .overrideWithValue(PersonaRepository(dio: fakeDio(adapter))),
      personaProvider.overrideWith(
          (_) => FixedPersona(state ?? personaState(PersonaType.pathfinder))),
    ];

/// Mission keys the app sent, in order.
List<Object?> sentMissions(FakeAdapter a) => [
      for (var i = 0; i < a.requests.length; i++)
        if (a.requests[i].method == 'PUT' &&
            a.requests[i].path == '/persona/mission/complete')
          (a.bodies[i] as Map)['mission_key']
    ];
