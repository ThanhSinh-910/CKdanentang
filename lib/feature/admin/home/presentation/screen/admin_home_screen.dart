import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/buyer_loading.dart';
import '../../../../../core/widgets/theme_mode_selector.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/router/app_router.dart';
import '../../../../../core/services/auth/auth_service.dart';
import '../../../../../core/services/market_manager_service.dart';
import '../../../../../core/usecase/usecase.dart';
import '../../../../auth/domain/usecases/logout_usecase.dart';
import '../cubit/admin_home_cubit.dart';
import '../cubit/admin_home_state.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AdminHomeCubit()..loadData(),
      child: const AdminHomeView(),
    );
  }
}

class AdminHomeView extends StatelessWidget {
  const AdminHomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: BlocBuilder<AdminHomeCubit, AdminHomeState>(
          builder: (context, state) {
            if (state.isLoading) {
              return const BuyerLoading(
                message: 'Đang tải dữ liệu...',
              );
            }

            if (state.errorMessage != null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(state.errorMessage!),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.read<AdminHomeCubit>().loadData(),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () => context.read<AdminHomeCubit>().loadData(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    _buildHeaderSection(context, state),
                    const SizedBox(height: 16),
                    _buildKPISection(context, state),
                    const SizedBox(height: 16),
                    _buildCoreManagementSection(context, state),
                    const SizedBox(height: 16),
                    _buildUtilitiesSection(context, state),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Header Section kiểu GrabOps Executive Control Center
  Widget _buildHeaderSection(BuildContext context, AdminHomeState state) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryVariantLight,
            AppColors.primaryLight,
            AppColors.secondaryLight,
          ],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryLight.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_outlined, color: Colors.white, size: 13),
                    SizedBox(width: 5),
                    Text(
                      'Trung tâm Điều hành Chợ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => context.read<AdminHomeCubit>().loadData(),
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                tooltip: 'Làm mới',
                visualDensity: VisualDensity.compact,
              ),
              const ThemeModeActionButton(iconColor: Colors.white),
              IconButton(
                onPressed: () =>
                    AppRouter.navigateTo(context, RouteName.adminUser),
                icon: const Icon(Icons.account_circle_outlined,
                    color: Colors.white),
                tooltip: 'Tài khoản BQL',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.mintSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: AppColors.primaryLight,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.managerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                          color: AppColors.forestInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        state.marketLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.primaryLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// KPI Section (2x2 Grid tương tác trực tiếp)
  Widget _buildKPISection(BuildContext context, AdminHomeState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildKPICard(
                  value: '${state.activeSellers}',
                  label: 'Tiểu thương hoạt động',
                  icon: Icons.storefront_rounded,
                  accent: AppColors.primaryLight,
                  onTap: () => AppRouter.navigateTo(
                    context,
                    RouteName.adminSellerManagement,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildKPICard(
                  value: '${state.ordersToday}',
                  label: 'Đơn hàng hôm nay',
                  icon: Icons.shopping_bag_rounded,
                  accent: const Color(0xFF0284C7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildKPICard(
                  value: '${state.pendingApprovals}',
                  label: 'Chờ duyệt đối tác',
                  icon: Icons.verified_user_rounded,
                  accent: state.pendingApprovals > 0
                      ? AppColors.accentOrange
                      : AppColors.primaryLight,
                  highlightUrgent: state.pendingApprovals > 0,
                  onTap: () =>
                      AppRouter.navigateTo(context, RouteName.adminApprovals),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildKPICard(
                  value: '${state.openDisputes}',
                  label: 'Khiếu nại đang mở',
                  icon: Icons.report_problem_rounded,
                  accent: state.openDisputes > 0
                      ? const Color(0xFFDC2626)
                      : AppColors.primaryLight,
                  highlightUrgent: state.openDisputes > 0,
                  onTap: () =>
                      AppRouter.navigateTo(context, RouteName.adminDisputes),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildQuickOpsModules(context),
          const SizedBox(height: 14),
          _buildMapUpdateCard(context, state),
        ],
      ),
    );
  }

  Widget _buildQuickOpsModules(BuildContext context) {
    final ops = <({
      String title,
      IconData icon,
      Color bg,
      Color fg,
      String route,
    })>[
      (
        title: 'Sơ đồ chợ',
        icon: Icons.map_rounded,
        bg: AppColors.mintSurface,
        fg: AppColors.primaryLight,
        route: RouteName.adminMap,
      ),
      (
        title: 'Thu thuế & CSV',
        icon: Icons.receipt_long_rounded,
        bg: const Color(0xFFE0F2FE),
        fg: const Color(0xFF0284C7),
        route: RouteName.adminTaxes,
      ),
      (
        title: 'Sổ thu chi',
        icon: Icons.menu_book_rounded,
        bg: const Color(0xFFFEF3C7),
        fg: const Color(0xFFD97706),
        route: RouteName.adminLedger,
      ),
      (
        title: 'Duyệt đối tác',
        icon: Icons.how_to_reg_rounded,
        bg: const Color(0xFFF3E8FF),
        fg: const Color(0xFF7C3AED),
        route: RouteName.adminApprovals,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: ops.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.35,
      ),
      itemBuilder: (ctx, i) {
        final item = ops[i];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => AppRouter.navigateTo(context, item.route),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.mintBorder.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, size: 19, color: item.fg),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forestInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildKPICard({
    required String value,
    required String label,
    IconData icon = Icons.analytics_rounded,
    Color accent = AppColors.primaryLight,
    bool highlightUrgent = false,
    VoidCallback? onTap,
  }) {
    return Material(
      color: highlightUrgent ? const Color(0xFFFFFBEB) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlightUrgent
                  ? accent.withValues(alpha: 0.45)
                  : AppColors.mintBorder.withValues(alpha: 0.65),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                      height: 1.15,
                      color: highlightUrgent ? accent : AppColors.forestInk,
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapUpdateCard(BuildContext context, AdminHomeState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0F0F0), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Sơ đồ đã cập nhật',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                  height: 1.21,
                  color: Color(0xFF4CAF50),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Lần cuối: ${state.lastMapUpdate}',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              fontSize: 13,
              height: 1.21,
              color: Color(0xFF6B6B6B),
            ),
          ),
        ],
      ),
    );
  }

  /// Core Management Section
  Widget _buildCoreManagementSection(BuildContext context, AdminHomeState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildMapManagementCard(context, state),
          const SizedBox(height: 18),
          _buildSellerManagementCard(context, state),
        ],
      ),
    );
  }

  Widget _buildMapManagementCard(BuildContext context, AdminHomeState state) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF5F5F5), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryVariantLight, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.map,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quản lý Sơ đồ & Vị trí',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        height: 1.21,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Đã cập nhật',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                            height: 1.21,
                            color: Color(0xFF4CAF50),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Actions
          GestureDetector(
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminMap);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primaryVariantLight, AppColors.primaryLight],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  'Cập nhật Sơ đồ Chợ',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    height: 1.21,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSellerManagementCard(BuildContext context, AdminHomeState state) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF5F5F5), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryVariantLight, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.store,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Quản lý Tài khoản Người bán',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    height: 1.21,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Actions
          Column(
            children: [
              GestureDetector(
                onTap: () => _showAddSellerPopup(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primaryVariantLight, AppColors.primaryLight],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Thêm Tiểu thương Mới',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        height: 1.21,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  AppRouter.navigateTo(context, RouteName.adminSellerManagement);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E5E5), width: 2),
                  ),
                  child: const Center(
                    child: Text(
                      'Xem Danh sách Tiểu thương',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                        height: 1.21,
                        color: Color(0xFF5A5A5A),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddSellerPopup(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => const AddSellerPopupFromHome(),
    );
  }

  /// Utilities Section
  Widget _buildUtilitiesSection(BuildContext context, AdminHomeState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildUtilityItem(
            context,
            icon: Icons.receipt_long_outlined,
            label: 'Thu thuế Gian hàng & Xuất CSV',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminTaxes);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.menu_book_outlined,
            label: 'Sổ chợ & Nhật ký Thu chi',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminLedger);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.store_outlined,
            label: 'Thông tin Chợ',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminMarketInfo);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.verified_user_outlined,
            label: 'Duyệt tài khoản',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminApprovals);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.report_problem_outlined,
            label: 'Khiếu nại & Hoàn tiền',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminDisputes);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.person_outline,
            label: 'Quản lý Tài khoản Cá nhân',
            onTap: () {
              AppRouter.navigateTo(context, RouteName.adminUser);
            },
          ),
          const SizedBox(height: 14),
          _buildUtilityItem(
            context,
            icon: Icons.help_outline,
            label: 'Trung tâm Hỗ trợ',
            onTap: () {
              showDialog(
                context: context,
                builder: (dialogCtx) => AlertDialog(
                  title: const Text('Trung tâm Hỗ trợ BQL Chợ'),
                  content: const Text(
                    'Hotline hỗ trợ: 1900 1234\nEmail: support@dngo.vn\nGiờ làm việc: 06:00 - 20:00 hằng ngày.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      child: const Text('Đóng'),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          _buildLogoutButton(context),
        ],
      ),
    );
  }

  Widget _buildUtilityItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF5F5F5), width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 24, color: const Color(0xFF1A1A1A)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                  fontSize: 16,
                  height: 1.21,
                  color: Color(0xFF1A1A1A),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 24,
              color: Color(0xFFCCCCCC),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _showLogoutDialog(context),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5F5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFEBEE), width: 2),
        ),
        child: const Center(
          child: Text(
            'Đăng xuất',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              height: 1.21,
              color: Color(0xFFFF4757),
            ),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              if (isDependencyRegistered<LogoutUseCase>()) {
                await getIt<LogoutUseCase>()(const NoParams());
              } else if (isDependencyRegistered<AuthService>()) {
                await getIt<AuthService>().logout();
              }
              if (context.mounted) {
                AppRouter.navigateAndRemoveUntil(context, RouteName.login);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}

/// Popup thêm tiểu thương từ Home Screen
class AddSellerPopupFromHome extends StatefulWidget {
  const AddSellerPopupFromHome({super.key});

  @override
  State<AddSellerPopupFromHome> createState() => _AddSellerPopupFromHomeState();
}

class _AddSellerPopupFromHomeState extends State<AddSellerPopupFromHome> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _stallNameController = TextEditingController();
  final _stallLocationController = TextEditingController();
  String _selectedGender = 'M';
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _stallNameController.dispose();
    _stallLocationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(),
              _buildFormContent(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.primaryVariantLight, AppColors.primaryLight]),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.person_add, color: Colors.white, size: 22),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Thêm Tiểu thương Mới',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: Colors.white, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(_usernameController, 'Tên đăng nhập', 'VD: seller01', Icons.account_circle_outlined,
                validator: (v) => v == null || v.isEmpty ? 'Vui lòng nhập' : null),
            const SizedBox(height: 12),
            _buildTextField(_passwordController, 'Mật khẩu', 'Nhập mật khẩu', Icons.lock_outline,
                obscureText: true, validator: (v) => v == null || v.length < 6 ? 'Tối thiểu 6 ký tự' : null),
            const SizedBox(height: 12),
            _buildTextField(_nameController, 'Họ và tên', 'VD: Nguyễn Văn A', Icons.person_outline,
                validator: (v) => v == null || v.isEmpty ? 'Vui lòng nhập' : null),
            const SizedBox(height: 12),
            _buildTextField(_phoneController, 'Số điện thoại', 'VD: 0901234567', Icons.phone_outlined,
                keyboardType: TextInputType.phone),
            const SizedBox(height: 12),
            _buildTextField(_addressController, 'Địa chỉ', 'VD: TP.HCM', Icons.location_on_outlined),
            const SizedBox(height: 12),
            _buildGenderSelector(),
            const SizedBox(height: 12),
            _buildTextField(_stallNameController, 'Tên gian hàng', 'VD: Sạp rau Hương', Icons.store_outlined,
                validator: (v) => v == null || v.isEmpty ? 'Vui lòng nhập' : null),
            const SizedBox(height: 12),
            _buildTextField(_stallLocationController, 'Vị trí', 'VD: Dãy A, Sạp 12', Icons.place_outlined,
                validator: (v) => v == null || v.isEmpty ? 'Vui lòng nhập' : null),
            const SizedBox(height: 20),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, String hint, IconData icon,
      {TextInputType? keyboardType, bool obscureText = false, String? Function(String?)? validator}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF2F8000), size: 20),
        filled: true,
        fillColor: const Color(0xFFF8F9FA),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      style: const TextStyle(fontSize: 14),
    );
  }

  Widget _buildGenderSelector() {
    return Row(
      children: [
        const Text('Giới tính: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(width: 12),
        ChoiceChip(
          label: const Text('Nam'),
          selected: _selectedGender == 'M',
          onSelected: (_) => setState(() => _selectedGender = 'M'),
          selectedColor: const Color(0xFF2F8000).withValues(alpha: 0.2),
        ),
        const SizedBox(width: 8),
        ChoiceChip(
          label: const Text('Nữ'),
          selected: _selectedGender == 'F',
          onSelected: (_) => setState(() => _selectedGender = 'F'),
          selectedColor: const Color(0xFF2F8000).withValues(alpha: 0.2),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
            child: const Text('Hủy'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2F8000),
              foregroundColor: Colors.white,
            ),
            child: _isLoading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Thêm'),
          ),
        ),
      ],
    );
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final service = isDependencyRegistered<MarketManagerService>()
          ? getIt<MarketManagerService>()
          : MarketManagerService();
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);

      final success = await service.addSeller(
        tenDangNhap: _usernameController.text.trim(),
        matKhau: _passwordController.text,
        tenNguoiDung: _nameController.text.trim(),
        sdt: _phoneController.text.trim(),
        diaChi: _addressController.text.trim(),
        gioiTinh: _selectedGender,
        tenGianHang: _stallNameController.text.trim(),
        viTri: _stallLocationController.text.trim(),
      );

      if (success) {
        navigator.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Thêm tiểu thương thành công'), backgroundColor: Colors.green),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(content: Text('Không thể thêm tiểu thương'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

