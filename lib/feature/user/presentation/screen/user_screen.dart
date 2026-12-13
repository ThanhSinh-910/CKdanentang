import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/user_cubit.dart';
import '../cubit/user_state.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/services/accessibility_service.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../../core/services/voucher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/widgets/buyer_loading.dart';
import '../../../../core/widgets/theme_mode_selector.dart';
import '../../../buyer/payment/presentation/widgets/address_book_sheet.dart';

class UserScreen extends StatelessWidget {
  const UserScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => UserCubit(authService: getIt<AuthService>())..loadUserData(),
      child: const _UserView(), // Bỏ AuthGuard để tránh check 2 lần
    );
  }
}

class _UserView extends StatelessWidget {
  const _UserView();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      body: BlocConsumer<UserCubit, UserState>(
        listener: (context, state) {
          // Chuyển hướng đến trang login nếu phiên đăng nhập hết hạn
          if (state.requiresLogin) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/login',
              (route) => false,
            );
            return;
          }
          
          // Hiển thị lỗi nếu có
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Colors.red,
                action: SnackBarAction(
                  label: 'Đóng',
                  textColor: Colors.white,
                  onPressed: () {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  },
                ),
              ),
            );
          }
        },
        builder: (context, state) {
          if (state.isLoading) {
            return const BuyerLoading(
              message: 'Đang tải thông tin người dùng...',
            );
          }

          return Stack(
            children: [
              _buildScrollableContent(context, state),
              _buildHeader(context),
            ],
          );
        },
      ),
      
    );
  }

  Widget _buildScrollableContent(BuildContext context, UserState state) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 77),
          _buildProfileSection(context, state),
          const SizedBox(height: 24),
          _buildLoyaltyCard(),
          const SizedBox(height: 16),
          _buildMenuSection(context),
          const SizedBox(height: 40),
          _buildLogoutButton(context),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildLoyaltyCard() {
    final voucherService = isDependencyRegistered<VoucherService>()
        ? getIt<VoucherService>()
        : VoucherService();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: FutureBuilder<int>(
        future: voucherService.getUserLoyaltyPoints(),
        builder: (context, snapshot) {
          final points = snapshot.data ?? 0;
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryLight, AppColors.secondaryLight],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.stars_rounded, color: Colors.amber, size: 30),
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
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.card_giftcard, color: Colors.white),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMenuSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Cập nhật thông tin cá nhân
          _buildMenuItem(
            context,
            icon: Icons.person_outline,
            iconColor: const Color(0xFF00B40F),
            label: 'Cập nhật thông tin cá nhân',
            onTap: () {
              Navigator.pushNamed(context, RouteName.editProfile);
            },
          ),
          const SizedBox(height: 12),
          // Xem danh sách đơn hàng
          _buildMenuItem(
            context,
            icon: Icons.receipt_long_outlined,
            iconColor: const Color(0xFF2196F3),
            label: 'Xem danh sách đơn hàng',
            onTap: () {
              Navigator.pushNamed(context, RouteName.orderList);
            },
          ),
          const SizedBox(height: 12),
          // Giỏ hàng
          _buildMenuItem(
            context,
            icon: Icons.shopping_cart_outlined,
            iconColor: const Color(0xFFFF9800),
            label: 'Giỏ hàng của tôi',
            onTap: () {
              Navigator.pushNamed(context, RouteName.cart);
            },
          ),
          const SizedBox(height: 12),
          _buildMenuItem(
            context,
            icon: Icons.chat_bubble_outline,
            iconColor: const Color(0xFF9C27B0),
            label: 'Tin nhắn với người bán',
            onTap: () {
              Navigator.pushNamed(context, RouteName.chat);
            },
          ),
          const SizedBox(height: 12),
          _buildMenuItem(
            context,
            icon: Icons.location_on_outlined,
            iconColor: AppColors.primaryLight,
            label: 'Sổ địa chỉ giao hàng',
            onTap: () => showAddressBookSheet(context),
          ),
          if (isDependencyRegistered<AccessibilityService>()) ...[
            const SizedBox(height: 12),
            ValueListenableBuilder<bool>(
              valueListenable: getIt<AccessibilityService>().largeTextNotifier,
              builder: (ctx, isLargeText, _) {
                final cs = Theme.of(ctx).colorScheme;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.6),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.format_size_rounded,
                        color: Color(0xFF0EA5E9),
                      ),
                    ),
                    title: Text(
                      'Chế độ chữ to dễ đọc',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15.5,
                        color: cs.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      'Phóng to chữ toàn ứng dụng (+18%)',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    activeThumbColor: cs.primary,
                    value: isLargeText,
                    onChanged: (val) => getIt<AccessibilityService>()
                        .setLargeTextEnabled(val),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          const ThemeModeToggleTile(),
          if (isDependencyRegistered<LocalStorageService>()) ...[
            const SizedBox(height: 12),
            _buildMenuItem(
              context,
              icon: Icons.auto_awesome_outlined,
              iconColor: const Color(0xFF7C3AED),
              label: 'Trợ lý AI (Firebase AI Logic)',
              onTap: () => _showGeminiKeyDialog(context),
            ),
          ],
        ],
      ),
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
            const Text(
              'DNGO đã tích hợp sẵn Firebase AI Logic (tự gọi Gemini qua dự án Firebase của bạn — không cần dán khóa thủ công).\n\nChỉ cần bật mục Services d\'IA → Firebase AI Logic trong Firebase Console, hoặc nhập thêm khóa dự phòng bên dưới nếu muốn:',
              style: TextStyle(fontSize: 12.5, color: Colors.black54),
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
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Đã chuyển về AI Firestore miễn phí.'),
                  ),
                );
              }
            },
            child: const Text('Dùng mặc định', style: TextStyle(color: Colors.grey)),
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
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.primaryLight,
                    content: Text(
                      val.isEmpty
                          ? 'Đã xóa khóa Gemini.'
                          : 'Đã lưu khóa Gemini AI thành công!',
                    ),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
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
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w500,
                  fontSize: 16,
                  color: cs.onSurface,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        height: 77,
        color: cs.surfaceContainerLowest,
        child: SafeArea(
          child: Center(
            child: Text(
              'Tài khoản',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                height: 1.29,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileSection(BuildContext context, UserState state) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Default user avatar
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.person,
                size: 32,
                color: cs.primary,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.userName,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chào mừng bạn!',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontWeight: FontWeight.w400,
                      fontSize: 14,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: () => _showLogoutDialog(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFFF5252)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Đăng Xuất',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: Color(0xFFFF5252),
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
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              // Đóng dialog trước
              Navigator.pop(dialogContext);
              
              // Gọi logout từ cubit
              await context.read<UserCubit>().logout();
              
              // Navigate về màn hình login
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
