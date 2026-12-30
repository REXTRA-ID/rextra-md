import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';

class PersonaIntroPage extends StatelessWidget {
  const PersonaIntroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return RexiStagePage(
      pose: RexiPose.peta,
      onBack: () => popOrGo(context, '/persona/welcome'),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthPrimaryButton(
            label: 'Mulai Tes Persona Karier',
            onPressed: () => context.push('/persona/quistionnaire'),
          ),
          const SizedBox(height: 10),
          AuthSecondaryButton(
            label: 'Tentang Persona Karier',
            onPressed: () => context.push('/persona/info'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Sebelum itu, Rexi ingin mengenal diri kamu',
                style: Brand.title(24)),
          ),
          const SizedBox(height: 12),
          Text(
            'Eitss, jangan baper! 😉 Rexi cuma perlu memahami kebutuhan '
            'kariermu saat ini kok. Yuk, isi Tes Persona REXTRA biar Rexi '
            'bisa kasih panduan fitur yang lebih tepat.',
            style: Brand.text(14).copyWith(height: 1.65),
          ),
        ],
      ),
    );
  }
}
