import 'package:flutter/material.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/router/app_router.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/notification_bell_button.dart';
import '../../../../../core/widgets/theme_mode_selector.dart';
import '../cubit/home_state.dart';

/// Header tiểu thương đồng bộ Figma `041 • Gia cầm cô Lan / Tiểu thương`.
class HomeHeader extends StatelessWidget {
  final SellerHomeState state;

  const HomeHeader({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final newOrdersCount = state.dailyOverview.pendingOrderCount;
    final headerColors = state.isStoreOpen
        ? const [AppColors.forestDeep, AppColors.primaryLight]
        : const [Color(0xFF991B1B), Color(0xFFDC2626)];

    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 44, 16, 20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: headerColors,
          ),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(26),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.isStoreOpen
                            ? 'Chợ Hàn / Sạp hoạt động'
                            : 'Tạm ngưng nhận đơn',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        state.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pushNamed(context, RouteName.chat),
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                NotificationBellButton(
                  iconColor:
                      state.isStoreOpen ? AppColors.primaryLight : Colors.red,
                  backgroundColor: Colors.white,
                ),
                const SizedBox(width: 4),
                const ThemeModeActionButton(iconColor: Colors.white),
              ],
            ),
            if (newOrdersCount > 0) ...[
              const SizedBox(height: 14),
              InkWell(
                onTap: () => AppRouter.navigateTo(
                  context,
                  RouteName.sellerMain,
                  arguments: 2,
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: context.amberPillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.notifications_active_rounded,
                          color: context.amberPillInk,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Bạn có $newOrdersCount đơn mới chờ xác nhận',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.inkPrimary,
                          ),
                        ),
                      ),
                      Text(
                        'Xử lý',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: context.colorScheme.primary,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
