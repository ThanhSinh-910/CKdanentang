import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/auth/auth_service.dart';
import '../../../../../core/services/market_manager_service.dart';
import 'admin_home_state.dart';

class AdminHomeCubit extends Cubit<AdminHomeState> {
  final MarketManagerService _service;
  final AuthService? _authService;

  AdminHomeCubit({
    MarketManagerService? service,
    AuthService? authService,
  })  : _service = service ??
            (isDependencyRegistered<MarketManagerService>()
                ? getIt<MarketManagerService>()
                : MarketManagerService()),
        _authService = authService ??
            (isDependencyRegistered<AuthService>() ? getIt<AuthService>() : null),
        super(const AdminHomeState());

  String _formatDateTime(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year;
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year - $hour:$minute';
  }

  Future<void> loadData() async {
    emit(state.copyWith(isLoading: true));

    try {
      final marketInfo = await _service.getMarketInfo();
      final sellersResponse = await _service.getSellers(page: 1, limit: 100);
      final userData = await _authService?.getUserData();

      final activeCount =
          sellersResponse.sellers.where((s) => s.isActive).length;
      final lockedCount =
          sellersResponse.sellers.where((s) => !s.isActive).length;
      final totalSellers = sellersResponse.pagination.total > 0
          ? sellersResponse.pagination.total
          : sellersResponse.sellers.length;

      ({int ordersToday, int pendingApprovals, int openDisputes}) opsCounts =
          (ordersToday: 0, pendingApprovals: 0, openDisputes: 0);
      try {
        opsCounts = await _service.getAdminOpsCounts();
      } catch (_) {}

      emit(state.copyWith(
        isLoading: false,
        managerName: (userData?.tenNguoiDung?.isNotEmpty == true)
            ? userData!.tenNguoiDung!
            : 'Quản lý chợ',
        marketLocation: marketInfo.data?.tenCho ?? 'Chợ',
        activeSellers: activeCount > 0 ? activeCount : totalSellers,
        ordersToday: opsCounts.ordersToday,
        lastMapUpdate: _formatDateTime(DateTime.now()),
        isMapUpdated: true,
        lockedSellers: lockedCount,
        pendingApprovals: opsCounts.pendingApprovals,
        openDisputes: opsCounts.openDisputes,
      ));
    } catch (e) {
      debugPrint('❌ [ADMIN HOME] Error: $e');
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải dữ liệu: $e',
      ));
    }
  }

  Future<void> updateMap() async {
    emit(state.copyWith(
      isMapUpdated: true,
      lastMapUpdate: _formatDateTime(DateTime.now()),
    ));
  }
}
