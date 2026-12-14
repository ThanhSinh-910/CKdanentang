import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'cart_badge_icon.dart';

/// Shared Bottom Navigation Widget đồng bộ thiết kế Figma `week-7` (5 tab Người mua).
class SharedBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const SharedBottomNavigation({
    super.key,
    required this.currentIndex,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final primary = cs.primary;

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        border: Border(top: BorderSide(color: context.subtleBorder, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDarkMode ? 0.28 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: 'Trang chủ',
                selected: currentIndex == 0,
                onTap: () => _handleTap(0),
              ),
              _NavItem(
                icon: Icons.soup_kitchen_outlined,
                activeIcon: Icons.soup_kitchen_rounded,
                label: 'Món ăn',
                selected: currentIndex == 1,
                onTap: () => _handleTap(1),
              ),
              // Center raised Emerald Cart FAB matching Figma `011`
              GestureDetector(
                onTap: () => _handleTap(2),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.34),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: IgnorePointer(
                          child: CartBadgeIcon(
                            iconSize: 22,
                            iconColor: Colors.white,
                            badgeBackgroundColor: AppColors.accentOrange,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Giỏ hàng',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: currentIndex == 2
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: currentIndex == 2
                            ? primary
                            : context.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _NavItem(
                icon: Icons.eco_outlined,
                activeIcon: Icons.eco_rounded,
                label: 'Nguyên liệu',
                selected: currentIndex == 3,
                onTap: () => _handleTap(3),
              ),
              _NavItem(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Tài khoản',
                selected: currentIndex == 4,
                onTap: () => _handleTap(4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleTap(int index) {
    if (index == currentIndex) return;
    onTap?.call(index);
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? context.mintPillBg : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                selected ? activeIcon : icon,
                size: 22,
                color: selected ? primary : context.inkSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? primary : context.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
