import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  Timer? _splashTimer;
  late final AnimationController _fillController;

  @override
  void initState() {
    super.initState();

    // Animasi "isi" logo naik dari bawah ke atas, menandakan loading.
    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    // Pastikan navigasi dilakukan setelah frame pertama ter-render
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _splashTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        context.go('/onboarding');
      });
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _fillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const icon = 'assets/images/design2025/logo_icon_white.png';
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          // Desain REXTRA NEW 2025: biru ke cyan, atas ke bawah.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF015DFC), Color(0xFF20D4E2)],
          ),
        ),
        child: Semantics(
          label: 'REXTRA, memuat',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo putih dengan efek "isi naik dari bawah ke atas"
              // sebagai tanda loading.
              SizedBox(
                width: 76,
                height: 88,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.35,
                      child: Image.asset(icon, fit: BoxFit.contain),
                    ),
                    AnimatedBuilder(
                      animation: _fillController,
                      builder: (context, child) => ClipRect(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          heightFactor: _fillController.value,
                          child: child,
                        ),
                      ),
                      child: Image.asset(icon, fit: BoxFit.contain),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Image.asset('assets/images/design2025/rextra_white.png',
                  width: 156, fit: BoxFit.contain),
            ],
          ),
        ),
      ),
    );
  }
}
