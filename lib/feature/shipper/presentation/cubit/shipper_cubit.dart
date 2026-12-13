import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/services/geocoding_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/shipper_entities.dart';
import '../../domain/repositories/shipper_repository.dart';
import '../../domain/usecases/shipper_usecases.dart';
import 'shipper_state.dart';

class ShipperCubit extends Cubit<ShipperState> {
  final GetAvailableShipperOrdersUseCase _getAvailableOrders;
  final GetMyActiveShipperOrdersUseCase _getActiveOrders;
  final GetShipperHistoryUseCase _getHistory;
  final AcceptShipperOrderUseCase _acceptOrder;
  final MarkStallPickedUpUseCase _markStallPickedUp;
  final StartShippingUseCase _startShipping;
  final CompleteDeliveryUseCase _completeDelivery;
  final ReportDeliveryIssueUseCase _reportIssue;
  final GetShipperWalletUseCase _getWallet;
  final SubmitCodSettlementUseCase _submitSettlement;
  final LocationService _locationService;
  StreamSubscription<LocationPoint>? _gpsSubscription;
  DateTime? _lastStreamPush;

  ShipperCubit({
    GetAvailableShipperOrdersUseCase? getAvailableOrders,
    GetMyActiveShipperOrdersUseCase? getActiveOrders,
    GetShipperHistoryUseCase? getHistory,
    AcceptShipperOrderUseCase? acceptOrder,
    MarkStallPickedUpUseCase? markStallPickedUp,
    StartShippingUseCase? startShipping,
    CompleteDeliveryUseCase? completeDelivery,
    ReportDeliveryIssueUseCase? reportIssue,
    GetShipperWalletUseCase? getWallet,
    SubmitCodSettlementUseCase? submitSettlement,
    LocationService? locationService,
  })  : _getAvailableOrders =
            getAvailableOrders ?? getIt<GetAvailableShipperOrdersUseCase>(),
        _getActiveOrders =
            getActiveOrders ?? getIt<GetMyActiveShipperOrdersUseCase>(),
        _getHistory = getHistory ?? getIt<GetShipperHistoryUseCase>(),
        _acceptOrder = acceptOrder ?? getIt<AcceptShipperOrderUseCase>(),
        _markStallPickedUp =
            markStallPickedUp ?? getIt<MarkStallPickedUpUseCase>(),
        _startShipping = startShipping ?? getIt<StartShippingUseCase>(),
        _completeDelivery =
            completeDelivery ?? getIt<CompleteDeliveryUseCase>(),
        _reportIssue = reportIssue ?? getIt<ReportDeliveryIssueUseCase>(),
        _getWallet = getWallet ?? getIt<GetShipperWalletUseCase>(),
        _submitSettlement =
            submitSettlement ?? getIt<SubmitCodSettlementUseCase>(),
        _locationService = locationService ??
            (isDependencyRegistered<LocationService>()
                ? getIt<LocationService>()
                : LocationService()),
        super(const ShipperState());

  Future<void> loadDashboard({String? marketId}) async {
    final targetMarket = marketId ?? state.selectedMarketId;
    emit(state.copyWith(
      isLoading: true,
      selectedMarketId: targetMarket,
      clearError: true,
      clearSuccess: true,
    ));
    try {
      final results = await Future.wait([
        _getAvailableOrders(targetMarket == 'ALL' ? null : targetMarket),
        _getActiveOrders(const NoParams()),
        _getHistory(const NoParams()),
        _getWallet(const NoParams()),
      ]);
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        availableOrders: results[0] as dynamic,
        activeOrders: results[1] as dynamic,
        historyOrders: results[2] as dynamic,
        walletSummary: results[3] as dynamic,
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải dữ liệu giao hàng: $e',
      ));
    }
  }

  void selectTab(int index) {
    emit(state.copyWith(selectedTab: index, clearError: true, clearSuccess: true));
  }

  void toggleOnlineStatus() {
    final next = !state.isOnline;
    emit(state.copyWith(
      isOnline: next,
      clearError: true,
      successMessage: next
          ? 'Đã bật trạng thái Trực tuyến nhận đơn'
          : 'Đã chuyển sang Nghỉ ca tạm thời',
    ));
  }

  Future<void> selectMarket(String marketId) async {
    await loadDashboard(marketId: marketId);
  }

  Future<void> acceptOrder(String orderId) async {
    await _runMutation(
      action: () => _acceptOrder(orderId),
      successText: 'Đã nhận đơn $orderId',
      nextTab: 1,
    );
  }

  Future<void> markStallPickedUp(String orderId, String stallId) async {
    await _runMutation(
      action: () => _markStallPickedUp(
        MarkStallPickedUpParams(orderId: orderId, stallId: stallId),
      ),
      successText: 'Đã xác nhận lấy hàng tại sạp $stallId',
    );
  }

  Future<void> startShipping(String orderId) async {
    await _runMutation(
      action: () => _startShipping(orderId),
      successText: 'Đã bắt đầu giao đơn $orderId',
    );
  }

  Future<void> completeDelivery({
    required String orderId,
    required bool codCollected,
    String note = '',
    String? proofImageUrl,
  }) async {
    await _runMutation(
      action: () => _completeDelivery(
        CompleteDeliveryParams(
          orderId: orderId,
          codCollected: codCollected,
          note: note,
          proofImageUrl: proofImageUrl,
        ),
      ),
      successText: 'Đã hoàn tất giao đơn $orderId',
    );
  }

  /// Cập nhật tọa độ Shipper từng bước dọc tuyến Chợ -> Khách lên Firestore
  Future<void> advanceShipperGps(ShipperOrderEntity order) async {
    final market =
        kMarketCoordinates[order.marketId] ?? kMarketCoordinates['C01']!;
    final destLat = order.deliveryLat ?? (market.lat + 0.012);
    final destLng = order.deliveryLng ?? (market.lng + 0.010);
    final curLat = order.shipperLat ?? market.lat;
    final curLng = order.shipperLng ?? market.lng;
    final nextLat = curLat + (destLat - curLat) * 0.45;
    final nextLng = curLng + (destLng - curLng) * 0.45;

    if (isDependencyRegistered<ShipperRepository>()) {
      await _runMutation(
        action: () => getIt<ShipperRepository>().updateShipperLocation(
          orderId: order.orderId,
          lat: nextLat,
          lng: nextLng,
        ),
        successText: 'Đã cập nhật vị trí GPS cho đơn ${order.orderId}',
      );
    }
  }

  /// Lấy GPS thực tế từ thiết bị Shipper để cập nhật lên Firestore (fallback bước mô phỏng nếu không có GPS).
  Future<void> updateShipperGpsFromDevice(ShipperOrderEntity order) async {
    final res = await _locationService.getCurrentPosition();
    if (!res.isSuccess || res.point == null) {
      await advanceShipperGps(order);
      return;
    }
    final pt = res.point!;
    if (isDependencyRegistered<ShipperRepository>()) {
      await _runMutation(
        action: () => getIt<ShipperRepository>().updateShipperLocation(
          orderId: order.orderId,
          lat: pt.lat,
          lng: pt.lng,
        ),
        successText:
            'Đã gửi GPS thật (${pt.lat.toStringAsFixed(4)}, ${pt.lng.toStringAsFixed(4)}) cho đơn ${order.orderId}',
      );
    }
  }

  /// Bật / tắt phát GPS trực tiếp khi đang giao (giới hạn 12 giây / 15m để tiết kiệm Firestore Spark).
  Future<void> toggleLiveGpsTracking(ShipperOrderEntity order) async {
    final currentlyTrackingThis =
        state.isLiveGpsEnabled && state.trackingOrderId == order.orderId;
    await _gpsSubscription?.cancel();
    _gpsSubscription = null;

    if (currentlyTrackingThis) {
      emit(state.copyWith(
        isLiveGpsEnabled: false,
        clearTrackingOrder: true,
        successMessage: 'Đã tắt phát GPS trực tiếp cho đơn ${order.orderId}',
      ));
      return;
    }

    final initialCheck = await _locationService.getCurrentPosition();
    if (!initialCheck.isSuccess || initialCheck.point == null) {
      if (!isClosed) {
        emit(state.copyWith(
          errorMessage: initialCheck.errorMessage ??
              'Không thể bật GPS trực tiếp. Hãy cấp quyền vị trí.',
        ));
      }
      return;
    }

    if (isDependencyRegistered<ShipperRepository>()) {
      await getIt<ShipperRepository>().updateShipperLocation(
        orderId: order.orderId,
        lat: initialCheck.point!.lat,
        lng: initialCheck.point!.lng,
      );
    }
    _lastStreamPush = DateTime.now();

    _gpsSubscription = _locationService
        .getPositionStream(distanceFilter: 15)
        .listen((point) async {
      final now = DateTime.now();
      if (_lastStreamPush != null &&
          now.difference(_lastStreamPush!) < const Duration(seconds: 12)) {
        return;
      }
      _lastStreamPush = now;
      if (isDependencyRegistered<ShipperRepository>()) {
        try {
          await getIt<ShipperRepository>().updateShipperLocation(
            orderId: order.orderId,
            lat: point.lat,
            lng: point.lng,
          );
        } catch (_) {}
      }
    });

    if (!isClosed) {
      emit(state.copyWith(
        isLiveGpsEnabled: true,
        trackingOrderId: order.orderId,
        successMessage:
            'Đang phát GPS trực tiếp cho khách hàng đơn ${order.orderId}',
      ));
    }
  }

  @override
  Future<void> close() async {
    await _gpsSubscription?.cancel();
    return super.close();
  }

  Future<void> reportIssue({
    required String orderId,
    required String reason,
  }) async {
    await _runMutation(
      action: () => _reportIssue(
        ReportDeliveryIssueParams(orderId: orderId, reason: reason),
      ),
      successText: 'Đã ghi nhận sự cố cho đơn $orderId',
    );
  }

  Future<void> submitCodSettlement({String note = ''}) async {
    final wallet = state.walletSummary;
    if (wallet == null || wallet.pendingCodAmount <= 0) return;
    await _runMutation(
      action: () => _submitSettlement(
        SubmitCodSettlementParams(
          amount: wallet.pendingCodAmount,
          orderIds: wallet.pendingCodOrderIds,
          note: note,
        ),
      ),
      successText: 'Đã gửi đối soát tiền COD thành công',
    );
  }

  Future<void> _runMutation({
    required Future<dynamic> Function() action,
    required String successText,
    int? nextTab,
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearSuccess: true));
    try {
      await action();
      final results = await Future.wait([
        _getAvailableOrders(
          state.selectedMarketId == 'ALL' ? null : state.selectedMarketId,
        ),
        _getActiveOrders(const NoParams()),
        _getHistory(const NoParams()),
        _getWallet(const NoParams()),
      ]);
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        selectedTab: nextTab ?? state.selectedTab,
        availableOrders: results[0] as dynamic,
        activeOrders: results[1] as dynamic,
        historyOrders: results[2] as dynamic,
        walletSummary: results[3] as dynamic,
        successMessage: successText,
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      ));
    }
  }
}
