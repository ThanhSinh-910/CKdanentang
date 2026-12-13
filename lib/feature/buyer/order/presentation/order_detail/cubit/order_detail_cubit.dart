import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../../core/config/app_config.dart';
import '../../../../../../core/dependency/injection.dart';
import '../../../../../../core/services/cart_api_service.dart';
import '../../../../../../core/services/nguyen_lieu_service.dart';
import '../../../../../../core/services/order_service.dart';
import '../../../../../../core/utils/app_logger.dart';
import '../../../../../../core/widgets/cart_badge_icon.dart';
import '../../../domain/entities/order_entity.dart';
import '../../../domain/usecases/order_usecases.dart';

part 'order_detail_state.dart';

/// Cubit quản lý logic cho OrderDetail (ưu tiên đi qua Domain UseCase).
class OrderDetailCubit extends Cubit<OrderDetailState> {
  final OrderService? _orderService;
  final GetOrderDetailUseCase? _getOrderDetailUseCase;
  final CancelOrderUseCase? _cancelOrderUseCase;
  final ReorderUseCase? _reorderUseCase;
  final CartApiService? _cartApiService;

  OrderDetailCubit({
    OrderService? orderService,
    GetOrderDetailUseCase? getOrderDetailUseCase,
    CancelOrderUseCase? cancelOrderUseCase,
    ReorderUseCase? reorderUseCase,
    CartApiService? cartApiService,
  })  : _orderService = orderService ??
            (isDependencyRegistered<OrderService>()
                ? getIt<OrderService>()
                : null),
        _getOrderDetailUseCase = getOrderDetailUseCase ??
            (isDependencyRegistered<GetOrderDetailUseCase>()
                ? getIt<GetOrderDetailUseCase>()
                : null),
        _cancelOrderUseCase = cancelOrderUseCase ??
            (isDependencyRegistered<CancelOrderUseCase>()
                ? getIt<CancelOrderUseCase>()
                : null),
        _reorderUseCase = reorderUseCase ??
            (isDependencyRegistered<ReorderUseCase>()
                ? getIt<ReorderUseCase>()
                : null),
        _cartApiService = cartApiService ??
            (isDependencyRegistered<CartApiService>()
                ? getIt<CartApiService>()
                : null),
        super(const OrderDetailInitial());

  /// Tải chi tiết đơn hàng (ưu tiên UseCase -> OrderRepository có cache offline)
  Future<void> loadOrderDetail(String orderId) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('Loading order detail for orderId: $orderId');
    }

    emit(const OrderDetailLoading());

    try {
      OrderDetailData currentData;
      if (_getOrderDetailUseCase != null) {
        final entity = await _getOrderDetailUseCase(orderId);
        currentData = _mapEntityToOrderDetailData(entity);
      } else if (_orderService != null) {
        final response = await _orderService.getOrderDetail(orderId);
        currentData = response.data;
      } else {
        throw Exception('Order detail data source not available');
      }

      // Enrich images if missing and NguyenLieuService is registered
      try {
        if (isDependencyRegistered<NguyenLieuService>()) {
          final nguyenLieuService = getDependency<NguyenLieuService>();
          final enrichedItems = await Future.wait(currentData.items.map((item) async {
            if (item.nguyenLieu != null &&
                (item.nguyenLieu!.hinhAnh == null ||
                    item.nguyenLieu!.hinhAnh!.isEmpty)) {
              try {
                final detail =
                    await nguyenLieuService.getNguyenLieuDetail(item.maNguyenLieu);
                if (detail.data.hinhAnh != null &&
                    detail.data.hinhAnh!.isNotEmpty) {
                  return item.copyWith(
                    nguyenLieu:
                        item.nguyenLieu!.copyWith(hinhAnh: detail.data.hinhAnh),
                  );
                }
              } catch (e) {
                AppLogger.warning(
                  '⚠️ [ORDER DETAIL] Could not fetch image for ${item.maNguyenLieu}: $e',
                );
              }
            }
            return item;
          }));

          currentData = currentData.copyWith(items: enrichedItems);
        }
      } catch (e) {
        AppLogger.error('❌ [ORDER DETAIL] Error enriching images: $e');
      }

      if (isClosed) return;

      if (AppConfig.enableApiLogging) {
        AppLogger.info('Order detail loaded successfully');
      }

      emit(OrderDetailLoaded(orderDetail: currentData));
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('Failed to load order detail: $e');
      }

      if (!isClosed) {
        emit(const OrderDetailFailure(
          errorMessage: 'Không thể tải chi tiết đơn hàng. Vui lòng thử lại.',
        ));
      }
    }
  }

  /// Hủy đơn hàng
  Future<void> cancelOrder(String orderId) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('Cancelling order: $orderId');
    }

    emit(const OrderDetailProcessing());

    try {
      String message = 'Đã hủy đơn hàng thành công';
      int restoredCount = 0;

      if (_cancelOrderUseCase != null) {
        await _cancelOrderUseCase(orderId);
      } else if (_orderService != null) {
        final response = await _orderService.cancelOrder(orderId);
        message = response.message;
        restoredCount = response.soMatHang;
      } else {
        throw Exception('Order cancel service not available');
      }

      if (isClosed) return;

      emit(OrderDetailCancelled(
        message: message,
        orderId: orderId,
        restoredItemsCount: restoredCount,
      ));

      await loadOrderDetail(orderId);
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('Failed to cancel order: $e');
      }

      if (!isClosed) {
        emit(OrderDetailFailure(
          errorMessage: e.toString().replaceAll('Exception: ', ''),
        ));
      }
    }
  }

  /// Đặt lại đơn hàng (thêm lại các mặt hàng vào giỏ hàng thật)
  Future<void> reorder(String orderId) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('Reordering: $orderId');
    }

    emit(const OrderDetailProcessing());

    try {
      if (_reorderUseCase != null) {
        await _reorderUseCase(orderId);
      } else if (_orderService != null) {
        final detail = await _orderService.getOrderDetail(orderId);
        final cartApi = _cartApiService ?? getIt<CartApiService>();
        for (final item in detail.data.items) {
          await cartApi.addToCart(
            maNguyenLieu: item.maNguyenLieu,
            maGianHang: item.maGianHang,
            soLuong: (item.soLuong > 0 ? item.soLuong : 1).toDouble(),
          );
        }
      }

      if (isClosed) return;
      refreshCartBadge();

      emit(OrderDetailReordered(
        message: 'Đã thêm các sản phẩm của đơn hàng vào giỏ hàng',
        newOrderId: orderId,
      ));
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('Failed to reorder: $e');
      }

      if (!isClosed) {
        emit(const OrderDetailFailure(
          errorMessage: 'Không thể đặt lại đơn hàng. Vui lòng thử lại.',
        ));
      }
    }
  }

  OrderDetailData _mapEntityToOrderDetailData(OrderDetailEntity entity) {
    final hasDeliveryInfo = (entity.deliveryAddress != null &&
            entity.deliveryAddress!.isNotEmpty) ||
        (entity.recipientName != null && entity.recipientName!.isNotEmpty) ||
        (entity.recipientPhone != null && entity.recipientPhone!.isNotEmpty);
    final hasPaymentInfo =
        (entity.paymentMethod != null && entity.paymentMethod!.isNotEmpty) ||
            (entity.paymentStatus != null && entity.paymentStatus!.isNotEmpty) ||
            entity.codCollected;

    return OrderDetailData(
      maDonHang: entity.orderId,
      tongTien: entity.totalAmount,
      diaChiGiaoHang: hasDeliveryInfo
          ? DeliveryAddress(
              name: (entity.recipientName != null &&
                      entity.recipientName!.isNotEmpty)
                  ? entity.recipientName!
                  : 'Khách hàng DNGO',
              phone: entity.recipientPhone ?? '',
              address: entity.deliveryAddress ?? 'Đang cập nhật',
            )
          : null,
      tinhTrangDonHang: entity.status,
      thoiGianGiaoHang: entity.createdAt,
      thanhToan: hasPaymentInfo
          ? PaymentInfo(
              maThanhToan: '',
              hinhThucThanhToan: entity.paymentMethod ?? 'tien_mat',
              tinhTrangThanhToan: entity.paymentStatus ??
                  (entity.codCollected ? 'da_thanh_toan' : 'chua_thanh_toan'),
            )
          : null,
      timeline: entity.timeline,
      shipperName: entity.shipperName,
      shipperPhone: entity.shipperPhone,
      codCollected: entity.codCollected,
      marketId: entity.marketId,
      shipperLat: entity.shipperLat,
      shipperLng: entity.shipperLng,
      deliveryLat: entity.deliveryLat,
      deliveryLng: entity.deliveryLng,
      proofImageUrl: entity.proofImageUrl,
      deliveryFee: entity.deliveryFee,
      discountAmount: entity.discountAmount,
      voucherCode: entity.voucherCode,
      items: entity.items
          .map((item) => OrderItemDetail(
                maNguyenLieu: item.ingredientId,
                maGianHang: item.stallId,
                soLuong: item.quantity.round(),
                giaCuoi: item.price,
                thanhTien: item.price * item.quantity,
                donViBan: item.unit,
                nguyenLieu: IngredientInfo(
                  maNguyenLieu: item.ingredientId,
                  tenNguyenLieu: item.name,
                  donVi: item.unit,
                  hinhAnh: item.imageUrl,
                ),
              ))
          .toList(),
    );
  }
}
