import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../widgets/home_header.dart';
import '../widgets/kpi_card.dart';
import '../widgets/stats_grid.dart';
import '../widgets/low_stock_section.dart';
import '../widgets/quick_actions.dart';
import '../widgets/recent_orders_section.dart';
import '../widgets/seller_ai_advisor_card.dart';

class SellerHomeScreen extends StatelessWidget {
  const SellerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SellerHomeCubit()..initializeHome(),
      child: const _SellerHomeView(),
    );
  }
}

class _SellerHomeView extends StatelessWidget {
  const _SellerHomeView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SellerHomeCubit, SellerHomeState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Color(0xFF26CD3A))),
          );
        }

        if (state.errorMessage != null) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    state.errorMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.read<SellerHomeCubit>().refreshData(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          backgroundColor: state.isStoreOpen
              ? context.canvasBg
              : (isDark ? const Color(0xFF2D1215) : Colors.red[50]),
          body: Stack(
            children: [
              RefreshIndicator(
                onRefresh: () => context.read<SellerHomeCubit>().refreshData(),
                color: context.colorScheme.primary,
                child: CustomScrollView(
                  slivers: [
                    HomeHeader(state: state),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Shop Status Toggle
                            Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: state.isStoreOpen
                                    ? context.cardBg
                                    : (isDark
                                        ? const Color(0xFF3B1517)
                                        : Colors.red[50]),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: state.isStoreOpen
                                      ? context.subtleBorder
                                      : Colors.red,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: state.isStoreOpen
                                              ? const Color(0xFFECFDF5)
                                              : Colors.red[50],
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          state.isStoreOpen
                                              ? Icons.store_rounded
                                              : Icons.store_outlined,
                                          color: state.isStoreOpen
                                              ? const Color(0xFF059669)
                                              : Colors.red,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Trạng thái gian hàng',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600],
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            state.isStoreOpen
                                                ? 'ĐANG HOẠT ĐỘNG'
                                                : 'TẠM NGƯNG',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: state.isStoreOpen
                                                  ? const Color(0xFF064E3B)
                                                  : Colors.red[700],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: state.isStoreOpen,
                                    onChanged: (value) => context
                                        .read<SellerHomeCubit>()
                                        .toggleStoreStatus(),
                                    activeThumbColor: const Color(0xFF059669),
                                    activeTrackColor: const Color(0xFFD1FAE5),
                                    inactiveThumbColor: Colors.red,
                                    inactiveTrackColor: Colors.red[100],
                                  ),
                                ],
                              ),
                            ),
                            KPIOverviewCard(state: state),
                            const SizedBox(height: 16),
                            StatsGrid(state: state),
                            const SizedBox(height: 16),
                            SellerAiAdvisorCard(state: state),
                            const SizedBox(height: 24),
                            // Quick Actions Section
                            const QuickActions(),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                    LowStockSection(state: state),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: RecentOrdersSection(state: state),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 100),
                    ),
                  ],
                ),
              ),
              if (!state.isStoreOpen)
                IgnorePointer(
                  child: Container(
                    color: Colors.red.withValues(alpha: 0.05),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
