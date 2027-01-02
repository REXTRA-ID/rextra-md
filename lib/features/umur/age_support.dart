import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/external_link.dart';
import '../club/data/transaction_models.dart';

/// Chat bantuan untuk tanggal lahir yang salah; hanya bantuan yang bisa
/// memperbaikinya.
Future<void> askBirthDateSupport(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final opened = await ref.read(openExternalProvider)(supportWhatsApp(
      message: 'Halo REXTRA, tanggal lahir di akun saya salah.'));
  if (!opened) {
    messenger.showSnackBar(const SnackBar(
        content: Text(
            'WhatsApp tidak bisa dibuka. Hubungi REXTRA di $supportPhone.')));
  }
}
