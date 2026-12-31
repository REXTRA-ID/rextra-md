import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/persona_repository.dart';
import '../domain/persona_models.dart';
import 'persona_outcome_page.dart' show outcomeFor;
import 'providers/persona_provider.dart';

/// Kunci misi yang dicatat dari fitur di luar Persona.
const missionCareerDictionary = 'career_dictionary_accessed';
const missionCareerPlan = 'career_plan_created';
const missionFitCheck = 'profession_fit_checked';
const missionPortfolio = 'portfolio_recorded';

/// Jumlah kegiatan Portofolio untuk misi Portofolio (Builder -> Achiever).
/// Backend menghitung ulang dan menolak bila kurang.
const portfolioActivitiesForMission = 5;

/// Kenaikan persona yang belum diumumkan ke pengguna.
final personaTransitionProvider =
    StateProvider<PersonaTransition?>((_) => null);

/// True selama pengumuman naik persona tampil, supaya Panduan Rexi menunggu.
final personaUpgradeOpenProvider = StateProvider<bool>((_) => false);

final personaMissionsProvider =
    Provider<PersonaMissions>((ref) => PersonaMissions(ref));

/// Satu jalur untuk mencatat misi persona selesai dari fitur mana pun.
class PersonaMissions {
  PersonaMissions(this._ref);
  final Ref _ref;

  /// Catat misi [key] selesai (sekali saja), muat ulang persona, dan simpan
  /// kenaikan persona supaya diumumkan [PersonaUpgradeListener]. Gagal
  /// (mis. offline) diabaikan; pemicunya mencoba lagi lain kali.
  Future<void> complete(String key) async {
    if (_ref.read(personaProvider).missionStatus[key] == true) return;
    try {
      final t = await _ref.read(personaRepositoryProvider).completeMission(key);
      await _ref.read(personaProvider.notifier).fetchExistingPersona();
      if (t != null) _ref.read(personaTransitionProvider.notifier).state = t;
    } catch (_) {}
  }

  /// Misi Portofolio: hitung kegiatan lewat [countActivities] hanya bila
  /// misinya belum selesai, lalu catat begitu ada minimal 5 kegiatan.
  Future<void> completePortfolio(Future<int> Function() countActivities) async {
    if (_ref.read(personaProvider).missionStatus[missionPortfolio] == true) {
      return;
    }
    try {
      if (await countActivities() < portfolioActivitiesForMission) return;
    } catch (_) {
      return;
    }
    await complete(missionPortfolio);
  }
}

String personaName(PersonaType t) => switch (t) {
      PersonaType.pathfinder => 'Pathfinder',
      PersonaType.builder => 'Builder',
      PersonaType.achiever => 'Achiever',
    };

/// Di atas seluruh aplikasi: mengumumkan kenaikan persona begitu terjadi,
/// di halaman mana pun pengguna berada. Ditampilkan sebagai lapisan, bukan
/// rute dialog, supaya tidak ikut terbuang saat halaman berganti (mis.
/// formulir rencana yang langsung pindah ke layar berhasil).
class PersonaUpgradeListener extends ConsumerStatefulWidget {
  const PersonaUpgradeListener(
      {super.key, required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<PersonaUpgradeListener> createState() =>
      _PersonaUpgradeListenerState();
}

class _PersonaUpgradeListenerState
    extends ConsumerState<PersonaUpgradeListener> {
  PersonaTransition? _shown;

  void _close() {
    ref.read(personaUpgradeOpenProvider.notifier).state = false;
    setState(() => _shown = null);
  }

  /// Rexi menjelaskan fitur yang baru terbuka, lalu misi barunya.
  void _openGuide(PersonaType to) {
    _close();
    final ctx = widget.navigatorKey.currentContext;
    if (ctx != null) GoRouter.of(ctx).go('/persona/naik/${to.name}');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PersonaTransition?>(personaTransitionProvider, (_, t) {
      if (t == null) return;
      ref.read(personaTransitionProvider.notifier).state = null;
      ref.read(personaUpgradeOpenProvider.notifier).state = true;
      setState(() => _shown = t);
    });
    final t = _shown;
    return Stack(
      children: [
        // Halaman di bawahnya tidak dibacakan selama pengumuman tampil.
        ExcludeSemantics(excluding: t != null, child: widget.child),
        if (t != null) ...[
          const ModalBarrier(dismissible: false, color: Color(0x8A000000)),
          Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: 'Kamu naik ke ${personaName(t.to)}',
            child: Center(
              child: _UpgradeDialog(
                  transition: t,
                  onOpen: () => _openGuide(t.to),
                  onLater: _close),
            ),
          ),
        ],
      ],
    );
  }
}

class _UpgradeDialog extends StatelessWidget {
  const _UpgradeDialog(
      {required this.transition, required this.onOpen, required this.onLater});
  final PersonaTransition transition;
  final VoidCallback onOpen;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final name = personaName(transition.to);
    final message = transition.message.isNotEmpty
        ? transition.message
        : 'Persona barumu sekarang $name.';
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Rexi(outcomeFor(transition.to).pose, height: 120),
            const SizedBox(height: 16),
            Text('Kamu naik ke $name',
                textAlign: TextAlign.center, style: Brand.title(20)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: Brand.text(14)),
            const SizedBox(height: 20),
            AuthPrimaryButton(
              label: 'Lihat yang Baru',
              onPressed: onOpen,
            ),
            TextButton(
              onPressed: onLater,
              child: const Text('Nanti'),
            ),
          ],
        ),
      ),
    );
  }
}
