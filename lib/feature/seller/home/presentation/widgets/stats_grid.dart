import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../cubit/home_state.dart';

/// Hàng 2 thẻ KPI đồng bộ Figma `041 • Đơn mới / Sản phẩm`.
class StatsGrid extends StatelessWidget {
  final SellerHomeState state;

  const StatsGrid({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            context,
            'Đơn hàng hôm nay',
            state.dailyOverview.orderCount.toString().padLeft(2, '0'),
            Icons.shopping_bag_outlined,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            context,
            'Sản phẩm đang bán',
            state.productInfo.activeProducts.toString().padLeft(2, '0'),
            Icons.inventory_2_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.inkSecondary,
                  ),
                ),
              ),
              Icon(icon, size: 17, color: context.colorScheme.primary),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: context.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
