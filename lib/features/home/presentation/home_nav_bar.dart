import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/brand/brand.dart';
import '../../panduan/guide_spotlight.dart';

typedef _NavItem = ({IconData icon, IconData activeIcon, String label});

const List<_NavItem> _navItems = [
  (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Beranda'),
  (
    icon: Icons.folder_outlined,
    activeIcon: Icons.folder_rounded,
    label: 'Portofolio'
  ),
  (icon: Icons.search_rounded, activeIcon: Icons.search_rounded, label: 'Cari'),
  (
    icon: Icons.insights_outlined,
    activeIcon: Icons.insights_rounded,
    label: 'Kegiatan'
  ),
  (
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    label: 'Profil'
  ),
];

/// Navigasi bawah Beranda: kartu putih mengambang. Tab aktif memakai pil
/// biru di belakang ikonnya; semua label selalu tampil.
class HomeNavBar extends StatelessWidget {
  const HomeNavBar(
      {super.key, required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: Brand.shadow),
        // Label pendek di ruang tetap: pembesaran teks dibatasi hanya di sini.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Row(
            children: [
              for (final (i, item) in _navItems.indexed)
                Expanded(
                  child: _guided(
                      item.label,
                      _NavButton(
                        item: item,
                        selected: i == selectedIndex,
                        onTap: () {
                          if (i == selectedIndex) return;
                          HapticFeedback.selectionClick();
                          onSelected(i);
                        },
                      ),
                      () => onSelected(i)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tab Profil dan Cari punya langkah sendiri di Panduan Rexi.
Widget _guided(String label, Widget tab, VoidCallback open) => switch (label) {
      'Profil' => GuideTarget('beranda.tab_profil', child: tab),
      'Cari' => GuideTarget('beranda.tab_cari', onTap: open, child: tab),
      _ => tab,
    };

class _NavButton extends StatelessWidget {
  const _NavButton(
      {required this.item, required this.selected, required this.onTap});
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 32,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedOpacity(
                        duration: duration,
                        opacity: selected ? 1 : 0,
                        child: AnimatedContainer(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          width: selected ? 52 : 28,
                          height: 32,
                          decoration: BoxDecoration(
                              gradient: Brand.pill,
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                      Icon(selected ? item.activeIcon : item.icon,
                          size: 22,
                          color: selected ? Colors.white : Brand.body),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(item.label,
                          maxLines: 1,
                          style: Brand.text(11,
                                  color: selected ? Brand.blue : Brand.body,
                                  weight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500)
                              .copyWith(height: 1.2)),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
