import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'membership_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Manfaat tiap paket dari strategi B2C REXTRA Club. Jumlah token tidak
/// ditulis di sini: diambil dari durasi di katalog server.
const _benefits = <String, List<String>>{
  'Basic': [
    'Akses semua fitur utama aplikasi (Persona REXTRA, Kenali Diri, '
        'Eksplorasi Karier, CV Generator)',
    'Cocok untuk pengguna baru yang ingin mulai mengenali arah karier',
  ],
  'Plus': [
    'Akses penuh ke semua fitur aplikasi',
    'Prioritas dalam penggunaan fitur AI dan akses modul karier digital',
    'Ideal bagi pengguna yang ingin bimbingan lebih intensif',
  ],
  'Max': [
    'Akses premium dan tak terbatas ke seluruh fitur aplikasi',
    'Termasuk fitur lanjutan: laporan perkembangan karier adaptif dan sesi '
        'mentoring eksklusif',
    'Direkomendasikan bagi pengguna aktif yang ingin hasil maksimal dari '
        'fitur AI',
  ],
};

/// Pilih paket Rextra Club (Basic, Plus, Max) per bulan atau per tahun,
/// lalu lanjut ke checkout paket dan durasi itu.
class PlanPickerPage extends ConsumerStatefulWidget {
  const PlanPickerPage({super.key});

  @override
  ConsumerState<PlanPickerPage> createState() => _PlanPickerPageState();
}

class _PlanPickerPageState extends ConsumerState<PlanPickerPage> {
  int _months = 1;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(planCatalogProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AuthAppBar(
            title: 'Pilih Paket Rextra Club',
            onBack: () => popOrGo(context, '/club/status')),
        body: switch (async) {
          AsyncData(value: final PlanCatalog c) when c.plans.isNotEmpty =>
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Text(
                    _months == 12
                        ? 'Semua paket membuka fitur utama REXTRA. Pada paket '
                            'tahunan, token AI untuk 12 bulan diberikan '
                            'sekaligus saat pembayaran berhasil.'
                        : 'Semua paket membuka fitur utama REXTRA. Bedanya ada '
                            'di jumlah token AI yang kamu terima setiap bulan.',
                    style: _text.copyWith(
                        fontSize: 13, height: 1.5, color: AuthColors.body)),
                if (c.currentMessage.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _Note(text: c.currentMessage),
                ],
                const SizedBox(height: 16),
                _PeriodToggle(
                    months: _months,
                    onChanged: (m) => setState(() => _months = m)),
                const SizedBox(height: 16),
                for (final p in c.plans) ...[
                  _PlanCard(
                    plan: p,
                    months: _months,
                    current: _currentName(c),
                    onPick: (price) => context.push(Uri(
                        path: '/club/checkout',
                        queryParameters: {
                          'plan': p.id,
                          'duration': price.id
                        }).toString()),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          AsyncData(value: PlanCatalog()) =>
            const _Message(text: 'Paket belum tersedia saat ini.'),
          _ => _Message(
              text: 'Paket gagal dimuat.',
              onRetry: () => ref.invalidate(planCatalogProvider)),
        },
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF1FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 18, color: AuthColors.blue),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text,
                    style: _text.copyWith(fontSize: 13, height: 1.4))),
          ],
        ),
      );
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.months, required this.onChanged});
  final int months;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, int value) {
      final on = months == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          excludeSemantics: true,
          label: label,
          child: Material(
            color: on ? AuthColors.blue : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => onChanged(value),
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Text(label,
                      style: _text.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: on ? Colors.white : AuthColors.body)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AuthColors.line),
      ),
      child: Row(children: [option('Bulanan', 1), option('Tahunan', 12)]),
    );
  }
}

String? _currentName(PlanCatalog c) {
  for (final p in c.plans) {
    if (p.isCurrent) return p.name;
  }
  return null;
}

class _PlanCard extends StatelessWidget {
  const _PlanCard(
      {required this.plan,
      required this.months,
      required this.current,
      required this.onPick});
  final ClubPlan plan;
  final int months;

  /// Nama paket aktif pengguna, kalau ada.
  final String? current;
  final ValueChanged<PlanPrice> onPick;

  @override
  Widget build(BuildContext context) {
    final style = planStyle(plan.name);
    final price = plan.price(months);
    final white = _text.copyWith(color: Colors.white);
    final perMonth = price?.tokensPerMonth ?? plan.monthly?.tokens ?? 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: plan.isCurrent
            ? Border.all(color: style.bar.last, width: 2)
            : Border.all(color: AuthColors.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14102A5C), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(plan.isCurrent ? 18 : 19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: style.bar,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('${plan.name.toUpperCase()} PLAN',
                                style: white.copyWith(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4)),
                            if (plan.isCurrent)
                              const _Pill(text: 'Paket kamu saat ini')
                            else if (plan.label.isNotEmpty)
                              _Pill(text: plan.label),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (price == null)
                          Text(
                              'Belum tersedia untuk ${periodLabel(months).toLowerCase()}',
                              style: white.copyWith(fontSize: 14))
                        else ...[
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.end,
                            children: [
                              Text(rupiah(price.finalPrice),
                                  style: white.copyWith(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      height: 1.1)),
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 2, bottom: 3),
                                child: Text(months == 12 ? '/tahun' : '/bulan',
                                    style: white.copyWith(fontSize: 14)),
                              ),
                            ],
                          ),
                          if (months > 1) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('Setara ${rupiah(price.perMonth)}/bulan',
                                    style: white.copyWith(fontSize: 13)),
                                if (price.savingPercent > 0)
                                  _Pill(text: 'Hemat ${price.savingPercent}%'),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Image.asset(style.emblem,
                      width: 64, height: 64, excludeFromSemantics: true),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const TokenIcon(size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            months > 1 && price != null
                                ? '${price.tokens} token AI untuk $months bulan'
                                : '$perMonth token AI per bulan',
                            style: _text.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  for (final b in _benefits[plan.name] ?? const <String>[])
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 20, color: style.bar.last),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(b,
                                style: _text.copyWith(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: AuthColors.body)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: price == null || plan.isSwitch
                        ? null
                        : () => onPick(price),
                    style: FilledButton.styleFrom(
                      backgroundColor: style.bar.last,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFE4E7EE),
                      disabledForegroundColor: AuthColors.body,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w600),
                    ),
                    child: Text(
                        plan.isSwitch
                            ? 'Bisa dipilih setelah paket ${current ?? 'kamu'} berakhir'
                            : plan.ctaLabel.isEmpty
                                ? 'Pilih ${plan.name} Plan'
                                : plan.ctaLabel,
                        textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: _text.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text,
                  textAlign: TextAlign.center,
                  style: _text.copyWith(fontSize: 14)),
              if (onRetry != null)
                TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
}
