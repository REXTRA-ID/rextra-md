import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'membership_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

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
        appBar: AuthAppBar(
            title: 'Pilih Paket Rextra Club',
            onBack: () => popOrGo(context, '/club/status')),
        body: switch (async) {
          AsyncData(value: final PlanCatalog c) when c.plans.isNotEmpty =>
            GuideHost(GuideId.paket,
                child: ListView(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    Text(
                        _months == 12
                            ? 'Pada paket tahunan, Token Rextra untuk 12 bulan '
                                'diberikan sekaligus di awal. Token masuk ke '
                                'saldo tokenmu dan tidak punya batas waktu.'
                            : 'Token Rextra dari paket masuk ke saldo tokenmu dan '
                                'tidak punya batas waktu.',
                        style: _text.copyWith(
                            fontSize: 13, height: 1.5, color: AuthColors.body)),
                    if (c.currentMessage.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _Note(
                          text: c.plans.any((p) => p.isSwitch)
                              ? '${c.currentMessage} Kalau pindah paket, sisa '
                                  'hari paketmu dihitung sebagai potongan harga.'
                              : c.currentMessage),
                    ],
                    const SizedBox(height: 16),
                    GuideTarget('paket.durasi',
                        child: _PeriodToggle(
                            months: _months,
                            onChanged: (m) => setState(() => _months = m))),
                    const SizedBox(height: 16),
                    for (final (i, p) in c.plans.indexed) ...[
                      _PlanCard(
                        guided: i == 0,
                        plan: p,
                        months: _months,
                        onPick: (price) => context.push(Uri(
                            path: '/club/checkout',
                            queryParameters: {
                              'plan': p.id,
                              'duration': price.id
                            }).toString()),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                )),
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

class _PlanCard extends StatelessWidget {
  const _PlanCard(
      {required this.plan,
      required this.months,
      required this.onPick,
      this.guided = false});

  /// Kartu yang dijelaskan Panduan Rexi.
  final bool guided;
  final ClubPlan plan;
  final int months;
  final ValueChanged<PlanPrice> onPick;

  @override
  Widget build(BuildContext context) {
    final price = plan.price(months);
    final white = _text.copyWith(color: Colors.white);
    final other = months == 12 ? null : plan.yearly;
    Widget mark(String id, Widget child) =>
        guided ? GuideTarget(id, child: child) : child;
    return mark(
        'paket.kartu',
        PlanSlideCard(
          plan: plan.name,
          highlight: plan.isCurrent,
          tag: plan.isCurrent ? 'Paket kamu saat ini' : plan.label,
          benefits: benefitsForPeriod(
              plan.benefits.isNotEmpty
                  ? plan.benefits
                  : planBenefits[plan.name] ?? const [],
              months),
          header: Column(
            children: [
              if (price == null)
                Text(
                    'Belum tersedia untuk ${periodLabel(months).toLowerCase()}',
                    textAlign: TextAlign.center,
                    style: white.copyWith(fontSize: 14))
              else ...[
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(rupiah(price.finalPrice),
                        style: white.copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            height: 1.1)),
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 4),
                      child: Text(months == 12 ? '/tahun' : '/bulan',
                          style: white.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (months > 1)
                      Text('Setara ${rupiah(price.perMonth)}/bulan',
                          style: white.copyWith(fontSize: 14))
                    else if (other != null)
                      Text('atau ${rupiah(other.finalPrice)}/tahun',
                          style: white.copyWith(fontSize: 14)),
                    if (months > 1 && price.savingPercent > 0)
                      _Pill(text: 'Hemat ${price.savingPercent}%'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const TokenIcon(size: 20),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(tokenLine(price.tokens, months),
                          textAlign: TextAlign.center,
                          style: white.copyWith(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ],
          ),
          footer: mark(
              'paket.pilih',
              FilledButton(
                onPressed: price == null ? null : () => onPick(price),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: slideInk,
                  disabledBackgroundColor: Colors.white.withValues(alpha: .6),
                  disabledForegroundColor: AuthColors.body,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w700),
                ),
                child: Text(
                    plan.ctaLabel.isEmpty
                        ? 'Pilih ${plan.name} Plan'
                        : plan.ctaLabel,
                    textAlign: TextAlign.center),
              )),
        ));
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
