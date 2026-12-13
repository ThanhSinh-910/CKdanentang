import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/config/firebase_bootstrap.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../../core/theme/app_colors.dart';

/// Màn hình chờ Ban quản lý chợ phê duyệt đối tác (Người bán / Shipper).
/// Lắng nghe realtime `users/{uid}` qua AuthService để tự động chuyển màn hình
/// ngay khi trường `approved` chuyển sang `true`.
class PartnerPendingScreen extends StatefulWidget {
  const PartnerPendingScreen({super.key});

  @override
  State<PartnerPendingScreen> createState() => _PartnerPendingScreenState();
}

class _PartnerPendingScreenState extends State<PartnerPendingScreen> {
  static const Map<String, String> _marketNames = {
    'C01': 'Chợ Bến Thành',
    'DN01': 'Chợ Hàn',
    'DN02': 'Chợ Bắc Mỹ An',
  };

  StreamSubscription<Map<String, dynamic>?>? _userSub;
  bool _hasNavigated = false;
  bool _isChecking = false;

  String _fullName = 'Đối tác DNGO';
  String _role = 'nguoi_ban';
  String? _stallName;
  String _marketId = 'C01';

  @override
  void initState() {
    super.initState();
    _loadInitialUser();
    _listenApprovalRealtime();
  }

  Future<void> _loadInitialUser() async {
    if (!isDependencyRegistered<AuthService>()) return;
    final authService = getIt<AuthService>();
    final raw = await authService.getRawUserData();
    if (!mounted || raw == null) return;
    setState(() {
      _fullName =
          (raw['ten_nguoi_dung'] ?? raw['fullName'] ?? _fullName).toString();
      _role = (raw['vai_tro'] ?? raw['role'] ?? _role).toString();
      _stallName = raw['stallName']?.toString();
      final m = raw['marketId']?.toString();
      if (m != null && m.isNotEmpty) _marketId = m;
    });
  }

  void _listenApprovalRealtime() {
    if (!FirebaseBootstrap.isInitialized ||
        !isDependencyRegistered<AuthService>()) {
      return;
    }
    _userSub = getIt<AuthService>().watchCurrentUserProfile().listen((data) {
      if (!mounted || data == null) return;
      _handleUserSnapshot(data);
    });
  }

  Future<void> _checkNow() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    try {
      if (!FirebaseBootstrap.isInitialized ||
          !isDependencyRegistered<AuthService>()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa kết nối Firebase. Vui lòng thử lại sau.'),
          ),
        );
        return;
      }
      final authService = getIt<AuthService>();
      if (!authService.hasActiveFirebaseSession) {
        if (!mounted) return;
        AppRouter.navigateAndRemoveUntil(context, RouteName.login);
        return;
      }
      final data = await authService.fetchCurrentUserProfileNow();
      if (!mounted) return;
      if (data != null) {
        await _handleUserSnapshot(data);
        if (!_hasNavigated && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Hồ sơ vẫn đang chờ Ban quản lý chợ duyệt. Vui lòng đợi thêm nhé!',
              ),
              backgroundColor: AppColors.accentOrange,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _handleUserSnapshot(Map<String, dynamic> data) async {
    final role = (data['role'] ?? _role).toString();
    final approved = data['approved'] != false;
    final stallName = data['stallName']?.toString();
    final marketId = data['marketId']?.toString();
    final fullName = data['fullName']?.toString();

    if (mounted) {
      setState(() {
        _role = role;
        if (fullName != null && fullName.isNotEmpty) _fullName = fullName;
        if (stallName != null && stallName.isNotEmpty) _stallName = stallName;
        if (marketId != null && marketId.isNotEmpty) _marketId = marketId;
      });
    }

    if (!approved || _hasNavigated) return;
    _hasNavigated = true;

    if (isDependencyRegistered<LocalStorageService>()) {
      final storage = getIt<LocalStorageService>();
      await storage.setBool('user_approved', true);
      final existing = await storage.getUserData() ?? <String, dynamic>{};
      await storage.saveUserData({
        ...existing,
        'vai_tro': role,
        'role': role,
        'approved': true,
        if (data['stallId'] != null) 'stallId': data['stallId'],
        if (stallName != null) 'stallName': stallName,
        if (marketId != null) 'marketId': marketId,
      });
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tài khoản đã được phê duyệt! Chào mừng đối tác DNGO.'),
        backgroundColor: AppColors.primaryLight,
      ),
    );

    if (role == 'quan_ly_cho') {
      AppRouter.navigateAndRemoveUntil(context, RouteName.adminHome);
    } else if (role == 'nguoi_ban') {
      AppRouter.navigateAndRemoveUntil(context, RouteName.sellerMain);
    } else if (role == 'shipper') {
      AppRouter.navigateAndRemoveUntil(context, RouteName.shipperMain);
    } else {
      AppRouter.navigateAndRemoveUntil(context, RouteName.main);
    }
  }

  Future<void> _logout() async {
    if (isDependencyRegistered<AuthService>()) {
      await getIt<AuthService>().logout();
    }
    if (!mounted) return;
    AppRouter.navigateAndRemoveUntil(context, RouteName.login);
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSeller = _role == 'nguoi_ban';
    final roleLabel = isSeller ? 'Người bán / Tiểu thương' : 'Shipper giao hàng';
    final marketLabel = _marketNames[_marketId] ?? _marketId;

    return Scaffold(
      backgroundColor: isDark ? cs.surface : AppColors.mintSurface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Hồ sơ đối tác DNGO',
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout, size: 18, color: AppColors.accentOrange),
            label: const Text(
              'Đăng xuất',
              style: TextStyle(
                color: AppColors.accentOrange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.mintBorder),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryLight.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: const BoxDecoration(
                          color: AppColors.accentOrangeSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.hourglass_top_rounded,
                          size: 38,
                          color: AppColors.accentOrange,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Đang chờ Ban quản lý chợ duyệt',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.forestInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tài khoản đã được lưu an toàn trên Firebase. Ngay khi Ban quản lý bấm "Phê duyệt", ứng dụng sẽ tự động chuyển bạn vào giao diện $roleLabel.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.mintSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.mintBorder),
                      ),
                      child: Column(
                        children: [
                          _infoRow(Icons.person_outline, 'Họ và tên', _fullName),
                          const SizedBox(height: 10),
                          _infoRow(Icons.badge_outlined, 'Vai trò', roleLabel),
                          const SizedBox(height: 10),
                          _infoRow(Icons.location_on_outlined, 'Khu vực chợ', marketLabel),
                          if (isSeller) ...[
                            const SizedBox(height: 10),
                            _infoRow(
                              Icons.storefront_outlined,
                              'Gian hàng đề xuất',
                              (_stallName != null && _stallName!.isNotEmpty)
                                  ? _stallName!
                                  : 'Gian hàng $_fullName',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton.icon(
                      onPressed: _isChecking ? null : _checkNow,
                      icon: _isChecking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, color: Colors.white),
                      label: Text(
                        _isChecking ? 'Đang kiểm tra...' : 'Kiểm tra trạng thái duyệt',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryLight,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        AppRouter.navigateAndRemoveUntil(context, RouteName.main);
                      },
                      icon: const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.forestInk,
                      ),
                      label: const Text(
                        'Đi chợ tạm với vai trò Người mua',
                        style: TextStyle(
                          color: AppColors.forestInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.mintBorder),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryLight),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.forestInk,
            ),
          ),
        ),
      ],
    );
  }
}
