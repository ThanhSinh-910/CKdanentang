import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/user_cubit.dart';
import '../cubit/user_state.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/services/accessibility_service.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../../core/services/voucher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/buyer_loading.dart';
import '../../../../core/widgets/theme_mode_selector.dart';
import '../../../buyer/home/presentation/widgets/market_picker_sheet.dart';

/// Màn hình Tài khoản Người mua đồng bộ Figma `005 • Minh Anh / Người mua`.
class UserScreen extends StatelessWidget {
  const UserScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          UserCubit(authService: getIt<AuthService>())..loadUserData(),
      child: const _UserView(),
    );
  }
}

class _UserView extends StatelessWidget {
  const _UserView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.forestDeep,
      body: BlocConsumer<UserCubit, UserState>(
        listener: (context, state) {
          if (state.requiresLogin) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/login',
              (route) => false,
            );
            return;
          }
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state.isLoading) {
            return const Scaffold(
              body: BuyerLoading(message: 'Đang tải thông tin người dùng...'),
            );
          }

          return SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeroHeader(context, state),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.canvasBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildAccountQuickCard(context),
                          const SizedBox(height: 16),
                          _buildLoyaltyCard(context),
                          const SizedBox(height: 18),
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 10),
                            child: Text(
                              'Tiện ích đi chợ',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: context.inkPrimary,
                              ),
                            ),
                          ),
                          _buildUtilitiesCard(context),
                          const SizedBox(height: 22),
                          _buildLogoutButton(context),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroHeader(BuildContext context, UserState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 16, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tài khoản người mua',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  state.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () => Navigator.pushNamed(context, RouteName.editProfile),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.edit_outlined,
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountQuickCard(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        children: [
          ValueListenableBuilder<MarketOption>(
            valueListenable: MarketSessionController.activeMarket,
            builder: (context, market, _) => _RowMenuTile(
              icon: Icons.location_on_outlined,
              iconColor: primary,
              title: market.name,
              subtitle: 'Chợ đang chọn (${market.district})',
              onTap: () => MarketSessionController.showPicker(context),
            ),
          ),
          Divider(height: 1, indent: 68, color: context.subtleBorder),
          _RowMenuTile(
            icon: Icons.receipt_long_outlined,
            iconColor: const Color(0xFF0284C7),
            title: 'Đơn hàng',
            subtitle: 'Theo dõi hành trình & Lịch sử mua',
            onTap: () => Navigator.pushNamed(context, RouteName.orderList),
          ),
          Divider(height: 1, indent: 68, color: context.subtleBorder),
          _RowMenuTile(
            icon: Icons.shopping_basket_outlined,
            iconColor: AppColors.accentOrange,
            title: 'Giỏ hàng',
            subtitle: 'Quản lý giỏ hàng & đồng bộ Offline',
            onTap: () => Navigator.pushNamed(context, RouteName.cart),
          ),
        ],
      ),
    );
  }

  Widget _buildLoyaltyCard(BuildContext context) {
    final voucherService = isDependencyRegistered<VoucherService>()
        ? getIt<VoucherService>()
        : VoucherService();
    return FutureBuilder<int>(
      future: voucherService.getUserLoyaltyPoints(),
      builder: (context, snapshot) {
        final points = snapshot.data ?? 0;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.forestDeep,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.stars_rounded, color: Color(0xFFC9F68F), size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Điểm thưởng đi chợ DNGO',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$points điểm • Tích lũy khi đơn hàng hoàn tất',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.card_giftcard, color: Color(0xFFC9F68F)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUtilitiesCard(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Column(
            children: [
              _RowMenuTile(
                icon: Icons.soup_kitchen_outlined,
                iconColor: primary,
                title: 'Bếp AI',
                subtitle: 'Gợi ý thực đơn & công thức chi tiết',
                onTap: () => Navigator.pushNamed(context, RouteName.bepAi),
              ),
              Divider(height: 1, indent: 68, color: context.subtleBorder),
              _RowMenuTile(
                icon: Icons.qr_code_scanner_rounded,
                iconColor: const Color(0xFF0284C7),
                title: 'Quét AI',
                subtitle: 'Nhận diện nguyên liệu & OCR offline',
                onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
              ),
              Divider(height: 1, indent: 68, color: context.subtleBorder),
              _RowMenuTile(
                icon: Icons.map_outlined,
                iconColor: AppColors.accentOrange,
                title: 'Sổ địa chỉ giao hàng',
                subtitle: 'Địa chỉ đã lưu & ghim bản đồ OSRM',
                onTap: () => Navigator.pushNamed(context, RouteName.address),
              ),
              Divider(height: 1, indent: 68, color: context.subtleBorder),
              _RowMenuTile(
                icon: Icons.chat_bubble_outline_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: 'Tin nhắn',
                subtitle: 'Trao đổi trực tiếp với các sạp',
                onTap: () => Navigator.pushNamed(context, RouteName.chat),
              ),
              if (isDependencyRegistered<LocalStorageService>()) ...[
                Divider(height: 1, indent: 68, color: context.subtleBorder),
                _RowMenuTile(
                  icon: Icons.auto_awesome_outlined,
                  iconColor: const Color(0xFF7C3AED),
                  title: 'Cài đặt Gemini AI',
                  subtitle: 'Firebase AI Logic & API Key dự phòng',
                  onTap: () => _showGeminiKeyDialog(context),
                ),
              ],
            ],
          ),
        ),
        if (isDependencyRegistered<AccessibilityService>()) ...[
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable: getIt<AccessibilityService>().largeTextNotifier,
            builder: (ctx, isLargeText, _) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.subtleBorder),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: CircleAvatar(
                    backgroundColor: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.format_size_rounded,
                      color: Color(0xFF0EA5E9),
                    ),
                  ),
                  title: Text(
                    'Chế độ chữ to dễ đọc',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: context.inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Phóng to chữ toàn ứng dụng (+18%)',
                    style: TextStyle(fontSize: 12, color: context.inkSecondary),
                  ),
                  value: isLargeText,
                  onChanged: (val) =>
                      getIt<AccessibilityService>().setLargeTextEnabled(val),
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 12),
        const ThemeModeToggleTile(),
      ],
    );
  }

  Future<void> _showGeminiKeyDialog(BuildContext context) async {
    final storage = getIt<LocalStorageService>();
    final existing = await storage.getGeminiApiKey() ?? '';
    if (!context.mounted) return;
    final controller = TextEditingController(text: existing);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Trợ lý AI (Firebase AI Logic)',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DNGO tích hợp sẵn Firebase AI Logic + Bộ tri thức Bếp AI thông minh offline. Bạn cũng có thể nhập khóa dự phòng từ Google AI Studio nếu muốn:',
              style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'GEMINI_API_KEY (AIza...)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await storage.removeGeminiApiKey();
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
            },
            child: const Text('Dùng mặc định'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = controller.text.trim();
              if (val.isEmpty) {
                await storage.removeGeminiApiKey();
              } else {
                await storage.saveGeminiApiKey(val);
              }
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: () => _showLogoutDialog(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFDC2626),
          side: const BorderSide(color: Color(0xFFEF4444)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.logout_rounded, size: 19),
        label: const Text(
          'Đăng xuất',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await context.read<UserCubit>().logout();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  '/login',
                  (route) => false,
                );
              }
            },
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}

class _RowMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _RowMenuTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: context.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: context.inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
