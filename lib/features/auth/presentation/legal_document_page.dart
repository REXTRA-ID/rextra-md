import 'package:flutter/material.dart';

import '../../../core/brand/brand_widgets.dart';

import 'widgets/auth_kit.dart';

/// Dokumen Syarat dan Ketentuan / Kebijakan Privasi. Teks resminya belum
/// tersedia, jadi halaman ini mengatakannya apa adanya alih-alih
/// menampilkan teks contoh.
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({super.key, required this.title});

  final String title;

  static Future<void> open(BuildContext context, String title) =>
      Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LegalDocumentPage(title: title),
      ));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BrandAppBar(
        title: title,
        backIcon: Icons.close_rounded,
        backTooltip: 'Tutup',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
        children: [
          const Icon(Icons.description_outlined,
              size: 44, color: Color(0xFF9DBBFF)),
          const SizedBox(height: 16),
          Text('$title sedang disiapkan',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.ink)),
          const SizedBox(height: 8),
          const Text(
            'Dokumen lengkapnya akan tersedia di sini. Jika ada pertanyaan, '
            'hubungi tim REXTRA.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                height: 1.6,
                color: AuthColors.body),
          ),
        ],
      ),
    );
  }
}
