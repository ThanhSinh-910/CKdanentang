import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';

class KPIOverviewCard extends StatelessWidget {
  final SellerHomeState state;

  const KPIOverviewCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellerHomeCubit>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.mintBorder.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tổng doanh thu hôm nay (VND)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    cubit.formatCurrency(state.dailyOverview.revenue),
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      color: state.isStoreOpen
                          ? AppColors.forestInk
                          : Colors.red[900],
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: !state.isStoreOpen
                      ? Colors.red[50]
                      : state.revenueChangePercentage >= 0
                          ? AppColors.mintSurface
                          : const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      state.revenueChangePercentage >= 0
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      size: 15,
                      color: !state.isStoreOpen
                          ? Colors.red[300]
                          : state.revenueChangePercentage >= 0
                              ? AppColors.primaryLight
                              : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${state.revenueChangePercentage >= 0 ? '+' : ''}${state.revenueChangePercentage.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: !state.isStoreOpen
                            ? Colors.red[300]
                            : state.revenueChangePercentage >= 0
                                ? AppColors.primaryLight
                                : Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildWeeklyRevenueChart(state),
        ],
      ),
    );
  }

  Widget _buildWeeklyRevenueChart(SellerHomeState state) {
    const days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final maxValue = state.weeklyRevenue.values
        .fold<double>(0, (max, val) => val > max ? val : max);
    final currentDay = _getCurrentDayLabel();

    return SizedBox(
      height: 132,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map((day) {
          final value = state.weeklyRevenue[day] ?? 0;
          final heightPercent = maxValue > 0 ? value / maxValue : 0.1;
          final isToday = day == currentDay;
          final compactLabel = value >= 1000000
              ? '${(value / 1000000).toStringAsFixed(1)}M'
              : value >= 1000
                  ? '${(value / 1000).round()}k'
                  : '';

          return Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (compactLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    compactLabel,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      color: isToday
                          ? AppColors.primaryLight
                          : Colors.grey.shade500,
                    ),
                  ),
                ),
              Container(
                width: 30,
                height: (heightPercent * 76).clamp(8.0, 76.0),
                decoration: BoxDecoration(
                  gradient: state.isStoreOpen
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isToday
                              ? const [
                                  AppColors.secondaryLight,
                                  AppColors.primaryLight,
                                ]
                              : [
                                  AppColors.primaryLight.withValues(alpha: 0.45),
                                  AppColors.primaryLight.withValues(alpha: 0.25),
                                ],
                        )
                      : null,
                  color: state.isStoreOpen ? null : Colors.red[200],
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                    bottom: Radius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                day,
                style: TextStyle(
                  fontSize: 12,
                  color: state.isStoreOpen
                      ? (isToday ? AppColors.forestInk : Colors.grey[600])
                      : Colors.red[300],
                  fontWeight: state.isStoreOpen && isToday
                      ? FontWeight.w800
                      : FontWeight.normal,
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  String _getCurrentDayLabel() {
    switch (DateTime.now().weekday) {
      case DateTime.monday:
        return 'T2';
      case DateTime.tuesday:
        return 'T3';
      case DateTime.wednesday:
        return 'T4';
      case DateTime.thursday:
        return 'T5';
      case DateTime.friday:
        return 'T6';
      case DateTime.saturday:
        return 'T7';
      case DateTime.sunday:
        return 'CN';
      default:
        return '';
    }
  }
}
