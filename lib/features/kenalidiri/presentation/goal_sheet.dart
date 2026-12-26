import 'package:flutter/material.dart';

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
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Apa tujuan tesmu?',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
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
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kdBlue, width: 1.5),
            ),
            child: Row(
              children: [
                Icon(icon, color: kdBlue, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: kdInk)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: const TextStyle(fontSize: 13, color: kdBody)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: kdMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
