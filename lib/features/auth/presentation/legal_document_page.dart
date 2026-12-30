import 'package:flutter/material.dart';

import '../../../core/brand/brand_widgets.dart';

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
          RexiMessage(
            pose: RexiPose.menulis,
            title: '$title sedang disiapkan',
            message: 'Dokumen lengkapnya akan tersedia di sini. Jika ada '
                'pertanyaan, hubungi tim REXTRA.',
          ),
        ],
      ),
    );
  }
}
