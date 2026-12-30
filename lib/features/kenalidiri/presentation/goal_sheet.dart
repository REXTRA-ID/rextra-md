import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import 'kenali_widgets.dart';

enum TestGoal { recommendation, fitCheck }

/// Builder and Achiever choose what the test is for.
Future<TestGoal?> showGoalSheet(BuildContext context) {
  return showModalBottomSheet<TestGoal>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KdSheetTitle('Apa tujuan tesmu?'),
            const SizedBox(height: 8),
            _GoalOption(
              icon: Icons.auto_awesome,
              title: 'Dapatkan rekomendasi profesi',
              subtitle: 'RIASEC + Ikigai',
              onTap: () => Navigator.pop(c, TestGoal.recommendation),
            ),
            const SizedBox(height: 12),
            _GoalOption(
              icon: Icons.track_changes,
              title: 'Cek kecocokan dengan profesi targetku',
              subtitle: 'RIASEC saja, gratis',
              onTap: () => Navigator.pop(c, TestGoal.fitCheck),
            ),
          ],
        ),
      ),
    ),
  );
}

class _GoalOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _GoalOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: BrandCard(
        flat: true,
        color: Brand.tint,
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: Brand.blue, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Brand.text(15,
                          color: Brand.ink, weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Brand.text(13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Brand.blue),
          ],
        ),
      ),
    );
  }
}
