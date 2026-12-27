import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'persona_outcome_page.dart' show outcomeButtonStyle;

/// Sementara sampai desain Rencana Karier tersedia: tujuan tombol "Buat
/// Rencana Karier" di hasil persona Builder, dengan jalan keluar ke misi.
class RencanaKarierPlaceholderPage extends StatelessWidget {
  const RencanaKarierPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Rencana Karier',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(30, 0, 30, 24),
          child: Column(
            children: [
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_calendar_outlined,
                          size: 56, color: Color(0xFF0057FF)),
                      SizedBox(height: 16),
                      Text('Fitur Rencana Karier sedang disiapkan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      SizedBox(height: 8),
                      Text(
                          'Sambil menunggu, selesaikan misi persona Builder-mu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13, color: Color(0xFF55555C))),
                    ],
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => context.go('/persona/result'),
                style: outcomeButtonStyle,
                child: const Text('Lihat Misi Persona'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
