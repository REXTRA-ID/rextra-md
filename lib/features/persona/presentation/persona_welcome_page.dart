import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/brand_sky.dart';

/// Perkenalan Rexi sesudah akun jadi, satu suasana dengan onboarding.
class PersonaWelcomePage extends StatelessWidget {
  const PersonaWelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final rexi = size.height * (brandRoomy(context) ? 0.3 : 0.2);
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          // Biru di belakang teks sampai tepat di atas tombol.
          Positioned.fill(
              child: BrandSky(
                  textTop: brandRoomy(context) ? 0.54 : 0.36,
                  textBottom: 1 - 84 / size.height,
                  lowerLoop: false)),
          SafeArea(
            child: Column(children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: BrandLogo(height: 22)),
                          Reveal(
                              order: 1,
                              child: Rexi(RexiPose.wisuda, height: rexi)),
                          const SizedBox(height: 20),
                          Reveal(
                            order: 2,
                            child: Column(children: [
                              Semantics(
                                header: true,
                                child: Text('Selamat Datang,\nSobat REXTRA!',
                                    textAlign: TextAlign.center,
                                    style:
                                        Brand.title(26, color: Colors.white)),
                              ),
                              const SizedBox(height: 14),
                              Text('Kenalin, aku Rexi 👋',
                                  textAlign: TextAlign.center,
                                  style: Brand.text(16,
                                      color: Colors.white,
                                      weight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Text(
                                'Asisten virtual yang siap menemani perjalanan '
                                'kariermu ✨ Yuk, mulai langkah pertama menuju '
                                'karier impianmu!',
                                textAlign: TextAlign.center,
                                style: Brand.text(14, color: Colors.white)
                                    .copyWith(height: 1.6),
                              ),
                            ]),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                child: Pressable(
                  child: ElevatedButton(
                    onPressed: () => context.push('/persona/intro'),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.blue,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(Brand.buttonRadius)),
                      textStyle: Brand.text(15, weight: FontWeight.w600),
                    ),
                    child: const Text('Lanjutkan'),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
