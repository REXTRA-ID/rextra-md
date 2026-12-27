import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      children: [
                        Image.asset(o.image,
                            // Layar pendek: gambar mengecil, teks tetap muat.
                            height: o.imageHeight.clamp(
                                0, MediaQuery.sizeOf(context).height * 0.2),
                            fit: BoxFit.contain,
                            excludeFromSemantics: true),
                        const SizedBox(height: 28),
                        Text('Sobat Rexi,\nkamu adalah ${o.name}!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                height: 1.6,
                                color: Color(0xFF0B0B3B))),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFA5E9FE),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF0057FF)),
                          ),
                          child: Text(o.description,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.6,
                                  color: Color(0xFF1B1B1F))),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ElevatedButton(
                // RFS Rextra Club: tawaran Free Trial tampil sesudah hasil
                // persona, lalu user lanjut ke tujuan persona.
                onPressed: () => context.go(Uri(
                    path: '/club/free-trial',
                    queryParameters: {'next': o.route}).toString()),
                style: outcomeButtonStyle,
                child: Text(o.cta),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

final outcomeButtonStyle = ElevatedButton.styleFrom(
  backgroundColor: const Color(0xFF0057FF),
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(44),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
  textStyle: const TextStyle(
      fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w500),
);

class PersonaOutcome {
  final String name, description, cta, route, image;
  final double imageHeight;
  const PersonaOutcome(this.name, this.description, this.cta, this.route,
      this.image, this.imageHeight);
}

/// Teks mengikuti desain. Tujuan tombol: Pathfinder ke Kenali Diri, Builder
/// ke Rencana Karier, Achiever ke misi persona (Karir Lab belum ada).
PersonaOutcome outcomeFor(PersonaType type) => switch (type) {
      PersonaType.pathfinder => const PersonaOutcome(
          'Pathfinder',
          'Sebagai Pathfinder, kamu sedang dalam proses mencari dan merencanakan karier digital impian. Kamu perlu mengeksplorasi dan mengenali potensi diri terlebih dahulu. Sobat Rexi, mulai perjalananmu dengan fitur KENALI DIRI, untuk membantu kamu menemukan profesi yang sesuai dengan minat dan bakat.',
          'Mulai dengan KENALI DIRI',
          '/kenali',
          'assets/images/design2025/persona_pathfinder.png',
          170),
      PersonaType.builder => const PersonaOutcome(
          'Builder',
          'Selamat! Kamu sudah memiliki rencana karier yang jelas. Sekarang waktunya untuk mewujudkannya! Langkah pertama, buat rencana karier yang lebih terstruktur, lalu bangun portofolio kamu dengan mengikuti kursus, pelatihan, sertifikasi, organisasi, magang, dan pengalaman lainnya yang akan memperkuat aspirasi karier digitalmu.',
          'Buat Rencana Karier',
          '/rencana-karier',
          'assets/images/design2025/onboarding_hero.png',
          220),
      PersonaType.achiever => const PersonaOutcome(
          'Achiever',
          'Wow, kamu semakin dekat dengan karir impian! Namun, ingat, proses seleksi adalah tahap yang sangat penting. Jangan santai dulu! Di Karir Lab, kamu bisa persiapkan dirimu dengan maksimal melalui konten edukasi seleksi karier dan CV Generator untuk membuat CV yang sesuai dengan role yang kamu lamar.',
          'Lihat Misi Persona',
          '/persona/result',
          'assets/images/design2025/persona_achiever.png',
          130),
    };
