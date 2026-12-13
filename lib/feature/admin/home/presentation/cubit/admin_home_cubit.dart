import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/config/firebase_bootstrap.dart';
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

      final opsCounts = await Future.wait([
        _countOrdersToday(),
        _countPendingApprovals(),
        _countOpenDisputes(),
      ]);

      emit(state.copyWith(
        isLoading: false,
        managerName: (userData?.tenNguoiDung?.isNotEmpty == true)
            ? userData!.tenNguoiDung!
            : 'Quản lý chợ',
        marketLocation: marketInfo.data?.tenCho ?? 'Chợ',
        activeSellers: activeCount > 0 ? activeCount : totalSellers,
        ordersToday: opsCounts[0],
        lastMapUpdate: _formatDateTime(DateTime.now()),
        isMapUpdated: true,
        lockedSellers: lockedCount,
        pendingApprovals: opsCounts[1],
        openDisputes: opsCounts[2],
      ));
    } catch (e) {
      debugPrint('❌ [ADMIN HOME] Error: $e');
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải dữ liệu: $e',
      ));
    }
  }

  Future<int> _countOrdersToday() async {
    if (!FirebaseBootstrap.isInitialized) return 0;
    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final snap = await FirebaseFirestore.instance
          .collection('orders')
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
          )
          .limit(100)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _countPendingApprovals() async {
    if (!FirebaseBootstrap.isInitialized) return 0;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .where('approved', isEqualTo: false)
          .limit(50)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _countOpenDisputes() async {
    if (!FirebaseBootstrap.isInitialized) return 0;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('disputes')
          .where('status', isEqualTo: 'open')
          .limit(50)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> updateMap() async {
    emit(state.copyWith(
      isMapUpdated: true,
      lastMapUpdate: _formatDateTime(DateTime.now()),
    ));
  }
}
