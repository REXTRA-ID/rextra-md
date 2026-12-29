import 'package:flutter/material.dart';

import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';

/// Label "Biaya layanan" dengan ikon info; ketuk untuk membaca isinya.
class ServiceFeeLabel extends StatelessWidget {
  const ServiceFeeLabel({super.key, required this.fee});
  final int fee;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          label: 'Biaya layanan, lihat penjelasan',
          excludeSemantics: true,
          onTap: () => showServiceFeeInfo(context, fee),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => showServiceFeeInfo(context, fee),
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text('Biaya layanan',
                          style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: AuthColors.body)),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.info_outline_rounded,
                        size: 18, color: AuthColors.blue),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

Future<void> showServiceFeeInfo(BuildContext context, int fee) {
  const body = TextStyle(
      fontFamily: 'Poppins',
      fontSize: 14,
      height: 1.55,
      color: AuthColors.body);
  Widget item(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: AuthColors.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: body.copyWith(
                          fontWeight: FontWeight.w600, color: AuthColors.ink)),
                  Text(text, style: body.copyWith(fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: const Text('Apa itu biaya layanan?',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
            ),
            const SizedBox(height: 8),
            Text(
                'Biaya layanan ${rupiah(fee)} dikenakan sekali per transaksi. '
                'Jumlahnya sama untuk semua metode pembayaran.',
                style: body),
            item(Icons.credit_card_rounded, 'Pemrosesan pembayaran',
                'Biaya memproses pembayaranmu lewat mitra pembayaran.'),
            item(Icons.settings_rounded, 'Operasional REXTRA',
                'Biaya menjalankan layanan REXTRA.'),
            const SizedBox(height: 22),
            AuthPrimaryButton(
                label: 'Mengerti', onPressed: () => Navigator.pop(context)),
          ],
        ),
      ),
    ),
  );
}
