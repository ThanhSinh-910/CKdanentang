import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';

/// Hero Doanh thu hôm nay đồng bộ Figma `041 • Gia cầm cô Lan`.
class KPIOverviewCard extends StatelessWidget {
  final SellerHomeState state;

  const KPIOverviewCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellerHomeCubit>();
    final growthSign = state.revenueChangePercentage >= 0 ? '+' : '';
    final growthLabel =
        '$growthSign${state.revenueChangePercentage.toStringAsFixed(1)}% so với hôm qua';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: state.isStoreOpen ? AppColors.forestDeep : const Color(0xFF7F1D1D),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Doanh thu hôm nay',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  cubit.formatCurrency(state.dailyOverview.revenue),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  growthLabel,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFC9F68F),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(
              color: Color(0xFFC9F68F),
              shape: BoxShape.circle,
            ),
            child: Icon(
              state.revenueChangePercentage >= 0
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              color: AppColors.forestDeep,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }
}
