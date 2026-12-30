import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';

/// Penjelasan persona sebelum tes.
class PersonaInfoDetailPage extends StatelessWidget {
  const PersonaInfoDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BrandHeroPage(
      title: 'Persona REXTRA',
      heading: 'Persiapkan karier impian mulai dari sekarang!',
      pose: RexiPose.ide,
      onBack: () => popOrGo(context, '/persona/welcome'),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Section(
            'Tentang Fitur',
            'Persona REXTRA membantu kamu menggunakan aplikasi dengan cara '
                'yang paling sesuai dengan kondisi dan kebutuhanmu dalam '
                'mempersiapkan karier digital di perkuliahan.',
          ),
          _Section(
            'Cara Kerja Fitur',
            'Kamu akan menjawab beberapa pertanyaan singkat yang membantu '
                'kami menentukan persona yang paling sesuai.',
          ),
          _Section(
            'Penjelasan Persona',
            'REXTRA memiliki tiga persona utama yang mewakili kondisi '
                'persiapan karier mahasiswa.',
          ),
          _PersonaCard(
            RexiPose.peta,
            'The Pathfinder',
            'Mahasiswa yang saat ini sedang merencanakan langkah awal karier '
                'impian setelah lulus.',
          ),
          _PersonaCard(
            RexiPose.tangga,
            'The Builder',
            'Mahasiswa yang sudah memiliki rencana karier dan sedang '
                'berproses membangun portofolio.',
          ),
          _PersonaCard(
            RexiPose.laptop,
            'The Achiever',
            'Mahasiswa yang siap mengikuti seleksi rekrutmen kerja dan '
                'memulai perjalanan karier pertama.',
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.body);
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: Brand.title(16))),
            const SizedBox(height: 6),
            Text(body, style: Brand.text(14).copyWith(height: 1.6)),
          ],
        ),
      );
}

class _PersonaCard extends StatelessWidget {
  const _PersonaCard(this.pose, this.title, this.body);
  final RexiPose pose;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: BrandCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            if (brandRoomy(context)) ...[
              Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: Brand.tint, borderRadius: BorderRadius.circular(18)),
                child: Rexi(pose, height: 76 / pose.ratio.clamp(1, 2)),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Brand.title(15)),
                  const SizedBox(height: 4),
                  Text(body, style: Brand.text(13)),
                ],
              ),
            ),
          ]),
        ),
      );
}
