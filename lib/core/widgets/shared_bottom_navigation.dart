import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../config/route_name.dart';

/// Shared Bottom Navigation Widget
/// Dùng chung cho tất cả các màn hình trong app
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
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
          _buildNavItem(
            context,
            icon: 'assets/img/add_home.svg',
            label: 'Trang chủ',
            index: 0,
            currentIndex: currentIndex,
            route: RouteName.home,
            isImage: false,
          ),
          _buildNavItem(
            context,
            icon: 'assets/img/mon_an_icon.png',
            label: 'Món ăn',
            index: 1,
            currentIndex: currentIndex,
            route: RouteName.productList,
            isImage: true,
          ),
          // Logo App ở giữa (không điều hướng)
          _buildNavItem(
            context,
            icon: 'assets/img/user_personas_presentation-26cd3a.png',
            label: '',
            index: 2,
            currentIndex: currentIndex,
            isCenter: true,
          ),
          _buildNavItem(
            context,
            icon: 'assets/img/ingredient.png',
            label: 'Nguyên liệu',
            index: 3,
            currentIndex: currentIndex,
            route: RouteName.ingredient,
            isImage: true,
          ),
          _buildNavItem(
            context,
            icon: 'assets/img/account_circle.svg',
            label: 'Tài khoản',
            index: 4,
            currentIndex: currentIndex,
            route: RouteName.user,
            isImage: false,
          ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bottom Navigation Item
  Widget _buildNavItem(
    BuildContext context, {
    required String icon,
    required String label,
    required int index,
    required int currentIndex,
    String? route,
    bool isImage = false,
    bool isCenter = false,
  }) {
    final isSelected = index == currentIndex;
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () {
        // Nếu đã được chọn, không làm gì
        if (isSelected) return;

        // Gọi callback để thay đổi tab
        onTap?.call(index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (!isCenter && isSelected)
              ? cs.primaryContainer.withValues(alpha: 0.6)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCenter)
              Container(
                width: 48,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  image: DecorationImage(
                    image: AssetImage(icon),
                    fit: BoxFit.cover,
                  ),
                ),
              )
            else ...[
              isImage
                  ? Image.asset(
                      icon,
                      width: 24,
                      height: 24,
                      color: isSelected ? cs.primary : null,
                    )
                  : SvgPicture.asset(
                      icon,
                      width: 24,
                      height: 24,
                      colorFilter: ColorFilter.mode(
                        isSelected ? cs.primary : cs.onSurfaceVariant,
                        BlendMode.srcIn,
                      ),
                    ),
              if (label.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 11,
                    height: 1.25,
                    color: isSelected ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
