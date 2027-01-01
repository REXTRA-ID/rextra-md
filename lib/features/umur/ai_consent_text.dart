import 'package:flutter/material.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';

/// Yang dikirim ke penyedia AI dan yang tidak. Isinya mengikuti data yang
/// benar-benar dikirim: internal/modules/cv/ai.go di backend dan prompt Ikigai
/// di REXTRA-AI. Ubah keduanya bersamaan, juga kebijakan privasi bagian 4.
class AiConsentText extends StatelessWidget {
  const AiConsentText({super.key});

  @override
  Widget build(BuildContext context) => BrandCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Yang dikirim', style: Brand.title(16)),
          const SizedBox(height: 8),
          const _Point('Kode RIASEC dan jawaban Ikigai-mu'),
          const _Point('Posisi tujuan, jenjang, dan jurusan'),
          const _Point('Kegiatan dan isi CV yang sedang diproses, termasuk '
              'nama organisasinya'),
          const _Point('Teks lowongan yang kamu tempel'),
          const SizedBox(height: 14),
          Text('Yang tidak dikirim', style: Brand.title(16)),
          const SizedBox(height: 8),
          const _Point('Nama, email, nomor HP, kota, foto, dan tautan dari '
              'akun atau CV-mu'),
          const SizedBox(height: 10),
          Text(
              'Data pribadi yang kamu tulis sendiri di cerita atau uraian '
              'kegiatan ikut terkirim. Hindari menulis hal yang tidak ingin '
              'kamu bagikan.',
              style: Brand.text(13.5)),
        ]),
      );
}

/// Nama yang tampil adalah Rextra AI (keputusan pemilik, 1-1-2027). Bahwa
/// tulisan pengguna keluar ke pihak ketiga tetap harus disebut di sini; nama
/// penyedianya ada di kebijakan privasi.
const aiConsentIntro =
    'Fitur AI di REXTRA bernama Rextra AI. Saat kamu memakainya, tulisanmu '
    'dikirim ke penyedia AI pihak ketiga untuk diproses.';

class _Point extends StatelessWidget {
  const _Point(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 10),
            child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                    color: Brand.body, shape: BoxShape.circle)),
          ),
          Expanded(child: Text(text, style: Brand.text(14))),
        ]),
      );
}
