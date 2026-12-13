import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/router/app_router.dart';
import '../../../../../core/theme/app_colors.dart';
import '../cubit/home_cubit.dart';
import 'create_flash_sale_sheet.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final actions = <({
      String label,
      IconData icon,
      Color bg,
      Color fg,
      VoidCallback onTap,
    })>[
      (
        label: 'Thêm món',
        icon: Icons.add_box_rounded,
        bg: AppColors.mintSurface,
        fg: AppColors.primaryLight,
        onTap: () => AppRouter.navigateTo(context, RouteName.sellerAddIngredient),
      ),
      (
        label: 'Sản phẩm',
        icon: Icons.inventory_2_rounded,
        bg: const Color(0xFFE0F2FE),
        fg: const Color(0xFF0284C7),
        onTap: () => AppRouter.navigateTo(context, RouteName.sellerMain, arguments: 1),
      ),
      (
        label: 'Đơn hàng',
        icon: Icons.assignment_rounded,
        bg: const Color(0xFFFEF3C7),
        fg: const Color(0xFFD97706),
        onTap: () => AppRouter.navigateTo(context, RouteName.sellerMain, arguments: 2),
      ),
      (
        label: 'Flash Sale',
        icon: Icons.local_fire_department_rounded,
        bg: AppColors.accentOrangeSoft,
        fg: AppColors.accentOrange,
        onTap: () {
          final homeState = context.read<SellerHomeCubit>().state;
          showCreateFlashSaleSheet(
            context,
            stallId: homeState.maGianHang,
            stallName: homeState.shopName,
          );
        },
      ),
      (
        label: 'Chat khách',
        icon: Icons.chat_bubble_rounded,
        bg: const Color(0xFFF3E8FF),
        fg: const Color(0xFF7C3AED),
        onTap: () => AppRouter.navigateTo(context, RouteName.chat),
      ),
      (
        label: 'Thống kê',
        icon: Icons.bar_chart_rounded,
        bg: const Color(0xFFFFE4E6),
        fg: const Color(0xFFE11D48),
        onTap: () => AppRouter.navigateTo(context, RouteName.sellerMain, arguments: 3),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Chức năng nhanh',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: AppColors.forestInk,
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: actions.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.08,
          ),
          itemBuilder: (ctx, i) {
            final item = actions[i];
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.mintBorder.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: item.bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.icon, color: item.fg, size: 24),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forestInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
