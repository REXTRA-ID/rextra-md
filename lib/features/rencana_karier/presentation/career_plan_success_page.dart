import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';

/// "Rencana Berhasil Dibuat!" setelah rencana baru tersimpan.
class CareerPlanSuccessPage extends StatelessWidget {
  const CareerPlanSuccessPage({super.key, this.planId});
  final String? planId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
          child: Column(
            children: [
              const Text('Rencana Berhasil Dibuat! 🎉',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Image.asset(
                            'assets/images/design2025/career_plan_done.png',
                            height: 200,
                            excludeFromSemantics: true),
                        const SizedBox(height: 28),
                        const Text(
                          'Langkah pertamamu menuju karier impian sudah '
                          'dimulai. Terus pantau progresmu dan wujudkan tujuan '
                          'yang sudah kamu rencanakan!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15,
                              height: 1.6,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              AuthPrimaryButton(
                label: 'Lihat Rencana',
                onPressed: planId == null
                    ? null
                    : () => context.go('/rencana-karier/$planId'),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => context.go('/rencana-karier/buat'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AuthColors.ink,
                    side: const BorderSide(color: AuthColors.line),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Buat Rencana Lain'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
