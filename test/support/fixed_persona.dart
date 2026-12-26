import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart'
    show educationMissionKey;
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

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
