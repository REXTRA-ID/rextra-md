import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';
import '../domain/persona_models.dart';
import 'providers/persona_provider.dart';

/// Hasil kuesioner persona (desain REXTRA NEW 2025 "Hasil Persona").
class PersonaOutcomePage extends ConsumerWidget {
  const PersonaOutcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(personaProvider).finalPersona;
    if (type == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final o = outcomeFor(type);
    return RexiStagePage(
      pose: o.pose,
      bottom: AuthPrimaryButton(
        label: o.cta,
        // RFS Rextra Club: tawaran Free Trial tampil sesudah hasil
        // persona, lalu user lanjut ke tujuan persona.
        onPressed: () => context.go(
            Uri(path: '/club/free-trial', queryParameters: {'next': o.route})
                .toString()),
      ),
      child: Column(
        children: [
          Semantics(
            header: true,
            child: Text('Sobat Rexi,\nkamu adalah ${o.name}!',
                textAlign: TextAlign.center, style: Brand.title(24)),
          ),
          const SizedBox(height: 16),
          BrandCard(
            padding: const EdgeInsets.all(18),
            child: Text(o.description,
                style: Brand.text(14).copyWith(height: 1.65)),
          ),
        ],
      ),
    );
  }
}

class PersonaOutcome {
  final String name, description, cta, route;
  final RexiPose pose;
  const PersonaOutcome(
      this.name, this.description, this.cta, this.route, this.pose);
}

/// Teks mengikuti desain. Tujuan tombol: Pathfinder ke Kenali Diri, Builder
/// ke Rencana Karier, Achiever ke misi persona (Karir Lab belum ada).
PersonaOutcome outcomeFor(PersonaType type) => switch (type) {
      PersonaType.pathfinder => const PersonaOutcome(
          'Pathfinder',
          'Sebagai Pathfinder, kamu sedang dalam proses mencari dan merencanakan karier digital impian. Kamu perlu mengeksplorasi dan mengenali potensi diri terlebih dahulu. Sobat Rexi, mulai perjalananmu dengan fitur KENALI DIRI, untuk membantu kamu menemukan profesi yang sesuai dengan minat dan bakat.',
          'Mulai dengan KENALI DIRI',
          '/kenali',
          RexiPose.peta),
      PersonaType.builder => const PersonaOutcome(
          'Builder',
          'Selamat! Kamu sudah memiliki rencana karier yang jelas. Sekarang waktunya untuk mewujudkannya! Langkah pertama, buat rencana karier yang lebih terstruktur, lalu bangun portofolio kamu dengan mengikuti kursus, pelatihan, sertifikasi, organisasi, magang, dan pengalaman lainnya yang akan memperkuat aspirasi karier digitalmu.',
          'Buat Rencana Karier',
          '/rencana-karier',
          RexiPose.tangga),
      PersonaType.achiever => const PersonaOutcome(
          'Achiever',
          'Wow, kamu semakin dekat dengan karier impian! Namun, ingat, proses seleksi adalah tahap yang sangat penting. Jangan santai dulu! Di Karir Lab, kamu bisa persiapkan dirimu dengan maksimal melalui konten edukasi seleksi karier dan CV Generator untuk membuat CV yang sesuai dengan role yang kamu lamar.',
          'Lihat Misi Persona',
          '/persona/result',
          RexiPose.laptop),
    };
