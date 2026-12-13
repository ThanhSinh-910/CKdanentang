import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dngo/feature/user/presentation/cubit/user_state.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/services/order_service.dart';
import '../../../../core/services/home_state_service.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../buyer/order/domain/usecases/order_usecases.dart';

/// Cubit quản lý state cho User/Account Screen
class UserCubit extends Cubit<UserState> {
  final AuthService _authService;
  final OrderService? _orderService;
  final GetOrdersUseCase? _getOrdersUseCase;

  UserCubit({
    AuthService? authService,
    OrderService? orderService,
    GetOrdersUseCase? getOrdersUseCase,
  })  : _authService = authService ??
            (isDependencyRegistered<AuthService>()
                ? getIt<AuthService>()
                : AuthService()),
        _orderService = orderService ??
            (isDependencyRegistered<OrderService>()
                ? getIt<OrderService>()
                : null),
        _getOrdersUseCase = getOrdersUseCase ??
            (isDependencyRegistered<GetOrdersUseCase>()
                ? getIt<GetOrdersUseCase>()
                : null),
        super(const UserState());

  /// Load thông tin user và số lượng đơn hàng thật từ API/DB
  Future<void> loadUserData({
    int? pendingOrders,
    int? processingOrders,
    int? shippingOrders,
    int? completedOrders,
  }) async {
    emit(state.copyWith(isLoading: true));

    try {
      final user = await _authService.getCurrentUser();

      int pending = pendingOrders ?? 0;
      int processing = processingOrders ?? 0;
      int shipping = shippingOrders ?? 0;
      int completed = completedOrders ?? 0;

      if ((_getOrdersUseCase != null || _orderService != null) &&
          pendingOrders == null &&
          processingOrders == null &&
          shippingOrders == null &&
          completedOrders == null) {
        try {
          final Iterable<String> statuses;
          if (_getOrdersUseCase != null) {
            final orders = await _getOrdersUseCase(
              const GetOrdersParams(page: 1, limit: 50),
            );
            statuses = orders.map((o) => o.status);
          } else {
            final ordersRes = await _orderService!.getOrders(page: 1, limit: 50);
            statuses = ordersRes.items.map((o) => o.tinhTrangDonHang);
          }

          for (final status in statuses) {
            switch (status) {
              case 'cho_xac_nhan':
              case 'chua_xac_nhan':
                pending++;
                break;
              case 'da_xac_nhan':
                processing++;
                break;
              case 'dang_giao':
                shipping++;
                break;
              case 'da_giao':
              case 'hoan_thanh':
                completed++;
                break;
            }
          }
        } catch (e) {
          AppLogger.warning('⚠️ [USER] Không tải được thống kê đơn hàng: $e');
        }
      }

      if (!isClosed) {
        AppLogger.info('👤 [USER] Loaded user: ${user.tenNguoiDung}');

        emit(state.copyWith(
          userName: user.tenNguoiDung,
          userImage: 'assets/img/user_profile_image.png',
          pendingOrders: pending,
          processingOrders: processing,
          shippingOrders: shipping,
          completedOrders: completed,
          isLoading: false,
          errorMessage: null,
        ));
      }
    } on UnauthorizedException catch (e) {
      // Token hết hạn - logout và yêu cầu đăng nhập lại
      AppLogger.warning('❌ [USER] Unauthorized: ${e.message}');
      await _authService.logout();
      if (!isClosed) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          requiresLogin: true, // Thêm flag để UI xử lý
        ));
      }
    } on NetworkException catch (e) {
      // Lỗi mạng
      AppLogger.error('🌐 [USER] Network error: ${e.message}');
      if (!isClosed) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: e.message,
        ));
      }
    } catch (e) {
      // Lỗi khác
      AppLogger.error('💥 [USER] Error: ${e.toString()}');
      if (!isClosed) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: 'Không thể tải thông tin người dùng',
        ));
      }
    }
  }

  /// Navigate to Favorites screen
  void navigateToFavorites() {
    // Navigation will be handled by screen
  }

  /// Navigate to MCard screen
  void navigateToMCard() {
    // Navigation will be handled by screen
  }

  /// Navigate to Terms of Service
  void navigateToTermsOfService() {
    // Navigation will be handled by screen
  }

  /// Navigate to Language settings
  void navigateToLanguage() {
    // Navigation will be handled by screen
  }

  /// Navigate to Customer Care
  void navigateToCustomerCare() {
    // Navigation will be handled by screen
  }

  /// Navigate to Support
  void navigateToSupport() {
    // Navigation will be handled by screen
  }

  /// Delete account
  void deleteAccount() {
    // Implement delete account logic
  }

  /// Logout
  Future<void> logout() async {
    try {
      // Gọi API logout và xóa token
      await _authService.logout();
      AppLogger.info('🚪 [USER] Logout successful');
      
      // Reset HomeCubit (bao gồm cả chat messages và conversationId)
      HomeStateService.reset();
      AppLogger.info('🔄 [USER] HomeCubit reset on logout');
      
      // Reset state
      if (!isClosed) emit(const UserState());
    } catch (e) {
      AppLogger.error('💥 [USER] Logout error: ${e.toString()}');
      // Vẫn reset HomeCubit và state ngay cả khi có lỗi
      HomeStateService.reset();
      if (!isClosed) emit(const UserState());
    }
  }

  /// Navigate to order status screen
  void navigateToOrders(String status) {
    // Navigation will be handled by screen
    // status can be: pending, processing, shipping, completed
  }

  /// Navigate to settings
  void navigateToSettings() {
    // Navigation will be handled by screen
  }

  /// Navigate to edit profile
  void navigateToEditProfile() {
    // Navigation will be handled by screen
  }

  /// Navigate to cart
  void navigateToCart() {
    // Navigation will be handled by screen
  }

  /// Change bottom navigation index
  void changeBottomNavIndex(int index) {
    emit(state.copyWith(selectedBottomNavIndex: index));
  }
}
