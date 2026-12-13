import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../core/utils/app_logger.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/config/app_config.dart';
import '../../../../../core/config/firebase_bootstrap.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/order_service.dart';
import '../../../../../core/services/vnpay_service.dart';
import '../../../../../core/services/cart_api_service.dart';
import '../../../../../core/services/user_profile_service.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/services/geocoding_service.dart';
import '../../../../../core/services/realtime_notification_service.dart';
import '../../../../../core/services/voucher_service.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../cart/domain/usecases/cart_usecases.dart';

part 'payment_state.dart';

class PaymentCubit extends Cubit<PaymentState> {
  final GeocodingService _geocodingService;
  final VNPayService _vnpayService;
  final CartApiService _cartApiService;
  final UserProfileService _userProfileService;
  final AddToCartUseCase? _addToCartUseCase;
  final CheckoutCartUseCase? _checkoutCartUseCase;
  final RealtimeNotificationService? _notificationService;
  final VoucherService _voucherService;
  final OrderService _orderService;
  Timer? _debounce;
  PaymentMethod _selectedPaymentMethod = PaymentMethod.cashOnDelivery;
  OrderSummary? _orderSummary;
  String? _maDonHang; // Mã đơn hàng từ API cart hoặc tạo mới
  bool _isBuyNow = false;

  PaymentCubit({
    GeocodingService? geocodingService,
    VNPayService? vnpayService,
    CartApiService? cartApiService,
    UserProfileService? userProfileService,
    AddToCartUseCase? addToCartUseCase,
    CheckoutCartUseCase? checkoutCartUseCase,
    RealtimeNotificationService? notificationService,
    VoucherService? voucherService,
    OrderService? orderService,
  })  : _geocodingService = geocodingService ?? getIt<GeocodingService>(),
        _vnpayService = vnpayService ??
            (isDependencyRegistered<VNPayService>()
                ? getIt<VNPayService>()
                : VNPayService()),
        _cartApiService = cartApiService ??
            (isDependencyRegistered<CartApiService>()
                ? getIt<CartApiService>()
                : CartApiService()),
        _userProfileService = userProfileService ??
            (isDependencyRegistered<UserProfileService>()
                ? getIt<UserProfileService>()
                : UserProfileService()),
        _addToCartUseCase = addToCartUseCase ??
            (cartApiService == null &&
                    isDependencyRegistered<AddToCartUseCase>()
                ? getIt<AddToCartUseCase>()
                : null),
        _checkoutCartUseCase = checkoutCartUseCase ??
            (cartApiService == null &&
                    isDependencyRegistered<CheckoutCartUseCase>()
                ? getIt<CheckoutCartUseCase>()
                : null),
        _notificationService = notificationService ??
            (isDependencyRegistered<RealtimeNotificationService>()
                ? getIt<RealtimeNotificationService>()
                : null),
        _voucherService = voucherService ??
            (isDependencyRegistered<VoucherService>()
                ? getIt<VoucherService>()
                : VoucherService()),
        _orderService = orderService ??
            (isDependencyRegistered<OrderService>()
                ? getIt<OrderService>()
                : OrderService()),
        super(PaymentInitial());

  /// Tải thông tin đơn hàng
  Future<void> loadOrderSummary({
    bool isBuyNow = false,
    bool isFromCart = false,
    Map<String, dynamic>? orderData,
  }) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('🎯 [PAYMENT] Bắt đầu tải thông tin đơn hàng');
      AppLogger.info('🎯 [PAYMENT] isBuyNow: $isBuyNow, isFromCart: $isFromCart');
    }

    try {
      emit(PaymentLoading());

      _isBuyNow = isBuyNow;

      if (isBuyNow && orderData != null) {
        // Mua ngay - tạo order summary từ dữ liệu truyền vào
        debugPrint('💳 [PAYMENT CUBIT] Creating order from buy now data');
        _orderSummary = _createOrderFromBuyNowData(orderData);
      } else if (isFromCart && orderData != null) {
        // Từ giỏ hàng - tạo order summary từ các items đã chọn
        debugPrint('💳 [PAYMENT CUBIT] Creating order from cart data');
        _orderSummary = _createOrderFromCartData(orderData);
      } else {
        throw Exception('Không có dữ liệu đơn hàng hợp lệ để thanh toán.');
      }

      // Gắn thông tin user từ /auth/me nếu có
      _orderSummary = await _attachUserInfo(_orderSummary!);
      if (isClosed) return;

      // Phí ship mặc định nội vùng 12.000đ nếu chưa có khoảng cách từ sổ địa chỉ
      final initialShipping =
          _orderSummary!.distanceKm != null ? _orderSummary!.deliveryFee : 12000.0;
      _orderSummary = _orderSummary!.copyWith(
        deliveryFee: initialShipping,
        total: _orderSummary!.subtotal + initialShipping,
      );

      final vouchers = await _voucherService.getAvailableVouchers();
      if (isClosed) return;

      if (AppConfig.enableApiLogging) {
        AppLogger.info('✅ [PAYMENT] Tải thành công thông tin đơn hàng');
        AppLogger.info('💰 [PAYMENT] Tổng tiền: ${_orderSummary!.total}đ');
      }

      // Lưu mã đơn hàng nếu có (từ tham số truyền vào)
      final newMaDonHang = orderData['orderCode'] as String?;
      if (newMaDonHang != null) {
        _maDonHang = newMaDonHang;
      }

      emit(PaymentLoaded(
        orderSummary: _orderSummary!,
        selectedPaymentMethod: _selectedPaymentMethod,
        orderCode: _maDonHang,
        timeSlotId: 'KG01', // Khung giờ hợp lệ đầu tiên (07:00 - 09:00)
        availableVouchers: vouchers,
      ));
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('❌ [PAYMENT] Lỗi khi tải thông tin: ${e.toString()}');
      }
      if (!isClosed) {
        emit(PaymentFailure(
          errorMessage: 'Không thể tải thông tin đơn hàng: ${e.toString()}',
        ));
      }
    }
  }

  /// Tạo order summary từ dữ liệu "Mua ngay"
  OrderSummary _createOrderFromBuyNowData(Map<String, dynamic> data) {
    debugPrint('💳 [PAYMENT CUBIT] Buy now data: $data');
    
    final shopId = data['maGianHang'] as String? ?? '';
    final shopName = data['tenGianHang'] as String? ?? '';

    // Parse giá từ string (ví dụ: "89.000đ" hoặc "89000.0" -> 89000)
    final priceStr = data['gia']?.toString() ?? '0';
    final priceValue = PriceFormatter.parsePrice(priceStr) ?? 0;
    
    final soLuong = data['soLuong'] as int? ?? 1;
    final totalPrice = priceValue * soLuong;
    
    return OrderSummary(
      customerName: 'Phạm Thị Quỳnh Như',
      phoneNumber: '(+84) 03******12',
      deliveryAddress: '123 Đa Mặn, Mỹ An, Ngũ Hành Sơn, Đà Nẵng, Việt Nam',
      estimatedDelivery: 'Nhận vào 2 giờ tới',
      items: [
        OrderItem(
          id: data['maNguyenLieu'] as String? ?? '',
          shopId: shopId,
          shopName: shopName,
          productName: data['tenNguyenLieu'] as String? ?? '',
          productImage: data['hinhAnh'] as String? ?? 'assets/img/payment_product.png',
          price: priceValue,
          weight: 1.0,
          unit: data['donVi'] as String? ?? 'KG',
          quantity: soLuong,
        ),
      ],
      subtotal: totalPrice,
      total: totalPrice,
    );
  }

  /// Tạo order summary từ dữ liệu giỏ hàng
  OrderSummary _createOrderFromCartData(Map<String, dynamic> data) {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('💳 [PAYMENT CUBIT] Cart data: $data');
    }
    
    final selectedItems = data['selectedItems'] as List<dynamic>? ?? [];
    final totalAmount = data['totalAmount'] as double? ?? 0;
    
    // Lưu mã đơn hàng nếu có (từ cart API)
    _maDonHang = data['orderCode'] as String?;
    
    // Convert selected items to OrderItem list
    final orderItems = selectedItems.map((item) {
      final itemMap = item as Map<String, dynamic>;
      final rawPrice = itemMap['gia'];
      final priceValue = rawPrice is num
          ? rawPrice.toDouble()
          : (PriceFormatter.parsePrice(rawPrice?.toString()) ?? 0);
      
      // Lấy shopId - đảm bảo không empty
      final shopId = itemMap['maGianHang'] as String? ?? '';
      final rawUnit = itemMap['donVi']?.toString().trim();
      final unitLabel = (rawUnit != null && rawUnit.isNotEmpty) ? rawUnit : 'Phần';
      
      if (AppConfig.enableApiLogging) {
        AppLogger.info('💳 [PAYMENT] Item: maNguyenLieu=${itemMap['maNguyenLieu']}, maGianHang=$shopId');
      }
      
      return OrderItem(
        id: itemMap['maNguyenLieu'] as String? ?? '',
        shopId: shopId,
        shopName: itemMap['tenGianHang'] as String? ?? '',
        productName: itemMap['tenNguyenLieu'] as String? ?? '',
        productImage: itemMap['hinhAnh'] as String? ?? '',
        price: priceValue,
        weight: 1.0,
        unit: unitLabel,
        quantity: itemMap['soLuong'] as int? ?? 1,
      );
    }).toList();
    
    return OrderSummary(
      customerName: 'Phạm Thị Quỳnh Như',
      phoneNumber: '(+84) 03******12',
      deliveryAddress: '123 Đa Mặn, Mỹ An, Ngũ Hành Sơn, Đà Nẵng, Việt Nam',
      estimatedDelivery: 'Nhận vào 2 giờ tới',
      items: orderItems,
      subtotal: totalAmount,
      total: totalAmount ,
    );
  }

  /// Chọn phương thức thanh toán
  void selectPaymentMethod(PaymentMethod method) {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('💳 [PAYMENT] Chọn phương thức: ${method.name}');
    }

    _selectedPaymentMethod = method;

    if (_orderSummary != null) {
      final currentState = state;
      if (currentState is PaymentLoaded) {
        emit(currentState.copyWith(selectedPaymentMethod: _selectedPaymentMethod));
      } else {
        emit(PaymentLoaded(
          orderSummary: _orderSummary!,
          selectedPaymentMethod: _selectedPaymentMethod,
          orderCode: _maDonHang,
          timeSlotId: 'KG01',
        ));
      }
    }
  }

  /// Cập nhật thông tin giao hàng
  void updateAddress({
    required String name,
    required String phone,
    required String address,
  }) {
    if (_orderSummary != null) {
      _orderSummary = _orderSummary!.copyWith(
        customerName: name,
        phoneNumber: phone,
        deliveryAddress: address,
      );
      
      final currentState = state;
      if (currentState is PaymentLoaded) {
        emit(currentState.copyWith(
          orderSummary: _orderSummary!,
          addressSuggestions: [], // Clear suggestions khi đã confirm
        ));
      } else {
        emit(PaymentLoaded(
          orderSummary: _orderSummary!,
          selectedPaymentMethod: _selectedPaymentMethod,
          orderCode: _maDonHang,
        ));
      }
    }
  }

  /// Tìm kiếm gợi ý địa chỉ
  void searchAddress(String query) {
    final currentState = state;
    if (currentState is! PaymentLoaded) return;

    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (query.length >= 3) {
        emit(currentState.copyWith(isSearchingAddress: true, addressSuggestions: []));
        
        final suggestions = await _geocodingService.searchAddress(query);
        
        if (isClosed) return;
        
        final newState = state;
        if (newState is PaymentLoaded) {
          emit(newState.copyWith(
            isSearchingAddress: false,
            addressSuggestions: suggestions,
          ));
        }
      } else {
        emit(currentState.copyWith(addressSuggestions: []));
      }
    });
  }

  /// Chọn một gợi ý địa chỉ & tự tính phí giao hàng nếu có tọa độ
  void selectAddressSuggestion(MapSuggestion suggestion) {
    if (_orderSummary != null) {
      final currentState = state;
      final isPickup = currentState is PaymentLoaded &&
          currentState.deliveryMode == DeliveryMode.marketPickup;
      final marketCoord =
          _resolveMarketCoord(currentState is PaymentLoaded ? currentState.selectedPickupMarket : '');
      final distanceKm = (suggestion.lat != 0 || suggestion.lon != 0)
          ? GeocodingService.calculateDistanceKm(
              marketCoord.$2,
              marketCoord.$3,
              suggestion.lat,
              suggestion.lon,
            )
          : _orderSummary!.distanceKm;
      final fee = GeocodingService.calculateShippingFee(
        distanceKm: distanceKm ?? 1.5,
        isMarketPickup: isPickup,
      );

      _recalculateSummary(
        currentState is PaymentLoaded ? currentState : null,
        deliveryAddress: suggestion.displayName,
        deliveryFee: fee,
        distanceKm: distanceKm,
        deliveryLat: suggestion.lat != 0 ? suggestion.lat : null,
        deliveryLng: suggestion.lon != 0 ? suggestion.lon : null,
        clearSuggestions: true,
      );
    }
  }

  /// Cập nhật vị trí ghim trực tiếp từ bản đồ OpenStreetMap
  void setMapDeliveryLocation({
    required String address,
    required double lat,
    required double lng,
    required double distanceKm,
    required double shippingFee,
  }) {
    final currentState = state;
    final loaded = currentState is PaymentLoaded ? currentState : null;
    final effectiveFee =
        loaded?.deliveryMode == DeliveryMode.marketPickup ? 0.0 : shippingFee;
    _recalculateSummary(
      loaded,
      deliveryAddress: address,
      deliveryFee: effectiveFee,
      distanceKm: distanceKm,
      deliveryLat: lat,
      deliveryLng: lng,
      clearSuggestions: true,
    );
  }

  /// Áp dụng địa chỉ đã lưu từ Sổ địa chỉ và tự tính đường đi OSRM / phí ship
  Future<void> applySavedAddress(SavedAddress saved) async {
    if (_orderSummary == null) return;
    if (isDependencyRegistered<AddressBookService>()) {
      await getIt<AddressBookService>().setActiveAddress(saved);
    }
    final market =
        kMarketCoordinates[saved.marketId] ?? kMarketCoordinates['C01']!;
    final route = await _geocodingService.fetchRoute(
      startLat: market.lat,
      startLng: market.lng,
      endLat: saved.lat,
      endLng: saved.lng,
    );
    if (isClosed) return;
    final currentState = state;
    final loaded = currentState is PaymentLoaded ? currentState : null;
    final isPickup = loaded?.deliveryMode == DeliveryMode.marketPickup;
    final fee = GeocodingService.calculateShippingFee(
      distanceKm: route.distanceKm,
      isMarketPickup: isPickup,
    );
    _recalculateSummary(
      loaded,
      deliveryAddress: saved.address,
      deliveryFee: fee,
      distanceKm: route.distanceKm,
      deliveryLat: saved.lat,
      deliveryLng: saved.lng,
      clearSuggestions: true,
    );
  }

  /// Áp dụng hoặc bỏ chọn Voucher giảm giá
  void applyVoucher(VoucherEntity? voucher) {
    final currentState = state;
    if (currentState is! PaymentLoaded || _orderSummary == null) return;
    _recalculateSummary(
      currentState,
      voucher: voucher,
      clearVoucher: voucher == null,
    );
  }

  Future<bool> applyVoucherCode(String code) async {
    final found = await _voucherService.findVoucherByCode(code);
    if (found == null) return false;
    applyVoucher(found);
    return true;
  }

  (String, double, double) _resolveMarketCoord(String marketLabel) {
    if (marketLabel.contains('Chợ Hàn')) {
      final m = kMarketCoordinates['DN01']!;
      return ('DN01', m.lat, m.lng);
    }
    if (marketLabel.contains('Bắc Mỹ An')) {
      final m = kMarketCoordinates['DN02']!;
      return ('DN02', m.lat, m.lng);
    }
    final m = kMarketCoordinates['C01']!;
    return ('C01', m.lat, m.lng);
  }

  void _recalculateSummary(
    PaymentLoaded? loaded, {
    String? deliveryAddress,
    double? deliveryFee,
    double? distanceKm,
    double? deliveryLat,
    double? deliveryLng,
    VoucherEntity? voucher,
    bool clearVoucher = false,
    bool clearSuggestions = false,
    DeliveryMode? overrideDeliveryMode,
    String? overridePickupMarket,
  }) {
    final summary = _orderSummary;
    if (summary == null) return;

    final effectiveMode =
        overrideDeliveryMode ?? loaded?.deliveryMode ?? DeliveryMode.homeDelivery;
    final effectiveVoucher = clearVoucher ? null : (voucher ?? loaded?.appliedVoucher);
    final nextFee = effectiveMode == DeliveryMode.marketPickup
        ? 0.0
        : (deliveryFee ??
            (summary.distanceKm != null
                ? GeocodingService.calculateShippingFee(
                    distanceKm: summary.distanceKm!,
                    isMarketPickup: false,
                  )
                : (summary.deliveryFee > 0 ? summary.deliveryFee : 12000.0)));

    final nextDiscount = effectiveVoucher != null
        ? VoucherService.calculateDiscount(
            effectiveVoucher,
            subtotal: summary.subtotal,
            deliveryFee: nextFee,
          )
        : 0.0;
    final nextTotal = math.max(0.0, summary.subtotal + nextFee - nextDiscount);

    _orderSummary = summary.copyWith(
      deliveryAddress: deliveryAddress ?? summary.deliveryAddress,
      deliveryFee: nextFee,
      discountAmount: nextDiscount,
      voucherCode: effectiveVoucher?.code,
      clearVoucher: effectiveVoucher == null,
      distanceKm: distanceKm ?? summary.distanceKm,
      deliveryLat: deliveryLat ?? summary.deliveryLat,
      deliveryLng: deliveryLng ?? summary.deliveryLng,
      total: nextTotal,
    );

    if (loaded != null) {
      emit(loaded.copyWith(
        orderSummary: _orderSummary!,
        deliveryMode: effectiveMode,
        selectedPickupMarket:
            overridePickupMarket ?? loaded.selectedPickupMarket,
        appliedVoucher: effectiveVoucher,
        clearAppliedVoucher: effectiveVoucher == null,
        addressSuggestions:
            clearSuggestions ? const [] : loaded.addressSuggestions,
      ));
    } else {
      emit(PaymentLoaded(
        orderSummary: _orderSummary!,
        selectedPaymentMethod: _selectedPaymentMethod,
        orderCode: _maDonHang,
        deliveryMode: effectiveMode,
        appliedVoucher: effectiveVoucher,
      ));
    }
  }

  /// Xóa danh sách gợi ý
  void clearSuggestions() {
    final currentState = state;
    if (currentState is PaymentLoaded) {
      emit(currentState.copyWith(addressSuggestions: []));
    }
  }

  /// Cập nhật ghi chú
  void updateNotes(String notes) {
    if (_orderSummary != null) {
      _orderSummary = _orderSummary!.copyWith(notes: notes);
      
      final currentState = state;
      if (currentState is PaymentLoaded) {
        emit(currentState.copyWith(orderSummary: _orderSummary!));
      }
    }
  }

  /// Cập nhật Time Slot ID
  void updateTimeSlotId(String slotId) {
    final currentState = state;
    if (currentState is PaymentLoaded) {
      emit(currentState.copyWith(timeSlotId: slotId));
    }
  }

  /// Chọn hình thức nhận hàng (Giao tận nơi / Ghé chợ lấy)
  void selectDeliveryMode(DeliveryMode mode) {
    final currentState = state;
    if (currentState is PaymentLoaded) {
      _recalculateSummary(currentState, overrideDeliveryMode: mode);
    }
  }

  /// Chọn điểm nhận tại chợ
  void selectPickupMarket(String market) {
    final currentState = state;
    if (currentState is PaymentLoaded) {
      _recalculateSummary(currentState, overridePickupMarket: market);
    }
  }

  /// Bật/tắt tùy chọn sơ chế kiểu chợ Việt
  void togglePrepOption(String option) {
    final currentState = state;
    if (currentState is! PaymentLoaded) return;
    final updated = List<String>.from(currentState.selectedPrepOptions);
    if (updated.contains(option)) {
      updated.remove(option);
    } else {
      updated.add(option);
    }
    emit(currentState.copyWith(selectedPrepOptions: updated));
  }

  /// Ghép các tùy chọn sơ chế và ghi chú tự nhập thành ghi chú đầy đủ cho sạp
  String buildCombinedNotes(PaymentLoaded? loadedState) {
    final prepOptions = loadedState?.selectedPrepOptions ?? const <String>[];
    final userNotes = (_orderSummary?.notes ?? '').trim();
    if (prepOptions.isEmpty) return userNotes;
    final prepPrefix = '[Sơ chế: ${prepOptions.join('; ')}]';
    return userNotes.isEmpty ? prepPrefix : '$prepPrefix $userNotes';
  }

  /// Check payment status (gọi khi app resume từ browser VNPay)
  /// Gọi API để kiểm tra trạng thái thanh toán thực tế
  Future<void> checkPaymentStatus() async {
    final currentState = state;
    String? maDonHang;
    
    // Lấy mã đơn hàng từ state hoặc biến instance
    if (currentState is PaymentLoaded && currentState.orderCode != null) {
      maDonHang = currentState.orderCode;
    } else {
      maDonHang = _maDonHang;
    }
    
    if (maDonHang == null || maDonHang.isEmpty) {
      if (AppConfig.enableApiLogging) {
        AppLogger.warning('⚠️ [PAYMENT] No order code available');
      }
      return;
    }

    if (AppConfig.enableApiLogging) {
      AppLogger.info('💳 [PAYMENT] App resumed from browser');
      AppLogger.info('💳 [PAYMENT] Checking payment status for: $maDonHang');
    }

    try {
      emit(PaymentProcessing());
      
      // Gọi API để kiểm tra trạng thái đơn hàng
      final orderStatus = await _vnpayService.getOrderStatus(maDonHang);
      
      if (AppConfig.enableApiLogging) {
        AppLogger.info('💳 [PAYMENT] Order status: ${orderStatus.trangThai}');
        AppLogger.info('💳 [PAYMENT] Is paid: ${orderStatus.isPaid}');
      }
      
      if (isClosed) return;
      
      if (orderStatus.isPaid) {
        // Thanh toán thành công
        emit(PaymentSuccess(
          message: 'Thanh toán thành công!',
          orderId: maDonHang,
        ));
      } else if (orderStatus.isPending || orderStatus.trangThai == 'chua_xac_nhan') {
        // Đang chờ thanh toán - hiển thị thông báo yêu cầu thanh toán
        emit(PaymentPendingVNPay(
          orderId: maDonHang,
          message: 'Vui lòng thanh toán để xác nhận đơn hàng',
          orderSummary: _orderSummary!,
        ));
      } else if (orderStatus.isCancelled) {
        // Thanh toán bị hủy
        emit(const PaymentFailure(
          errorMessage: 'Thanh toán đã bị hủy. Vui lòng thử lại.',
        ));
      } else {
        // Trạng thái khác - navigate đến order detail để xem chi tiết
        emit(PaymentSuccess(
          message: 'Đơn hàng đã được xử lý!',
          orderId: maDonHang,
        ));
      }
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('❌ [PAYMENT] Error checking status: $e');
      }
      if (!isClosed) {
        // Nếu lỗi, vẫn navigate đến order detail để user có thể xem
        emit(PaymentSuccess(
          message: 'Vui lòng kiểm tra trạng thái đơn hàng',
          orderId: maDonHang,
        ));
      }
    }
  }

  /// Verify payment result từ VNPay callback
  Future<void> verifyVNPayReturn(Map<String, String> queryParams) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('💳 [PAYMENT] Verifying VNPay return...');
      AppLogger.info('💳 [PAYMENT] Query params: $queryParams');
    }

    try {
      emit(PaymentProcessing());

      final result = await _vnpayService.verifyPaymentReturn(
        queryParams: queryParams,
      );

      if (AppConfig.enableApiLogging) {
        AppLogger.info('💳 [PAYMENT] Verify result: ${result.success}');
        AppLogger.info('💳 [PAYMENT] Message: ${result.message}');
        AppLogger.info('💳 [PAYMENT] Order: ${result.maDonHang}');
        AppLogger.info('💳 [PAYMENT] Clear cart: ${result.clearCart}');
      }

      if (!isClosed) {
        if (result.success) {
          emit(PaymentSuccess(
            message: result.message,
            orderId: result.maDonHang,
          ));
        } else {
          emit(PaymentFailure(
            errorMessage: result.message,
          ));
        }
      }
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('❌ [PAYMENT] Verify error: $e');
      }
      if (!isClosed) {
        emit(PaymentFailure(
          errorMessage: 'Không thể xác minh kết quả thanh toán: ${e.toString()}',
        ));
      }
    }
  }

  /// Xử lý thanh toán
  Future<void> processPayment() async {
    if (_orderSummary == null) {
      if (!isClosed) {
        emit(const PaymentFailure(
          errorMessage: 'Không có thông tin đơn hàng',
        ));
      }
      return;
    }

    if (AppConfig.enableApiLogging) {
      AppLogger.info('💳 [PAYMENT] Bắt đầu xử lý thanh toán');
      AppLogger.info('💳 [PAYMENT] Phương thức: ${_selectedPaymentMethod.name}');
      AppLogger.info('💰 [PAYMENT] Tổng tiền: ${_orderSummary!.total}đ');
    }

    final loadedBefore =
        state is PaymentLoaded ? state as PaymentLoaded : null;

    try {
      emit(PaymentProcessing());

      if (_selectedPaymentMethod == PaymentMethod.vnpay) {
        // Xử lý thanh toán VNPay
        // Bước 1: Gọi API /api/buyer/cart/checkout để tạo đơn hàng
        if (AppConfig.enableApiLogging) {
          AppLogger.info('💳 [PAYMENT] Step 1: Calling cart checkout API...');
        }
        
        // Validate items trước khi gọi API
        for (final item in _orderSummary!.items) {
          if (item.id.isEmpty) {
            throw Exception('Thiếu mã nguyên liệu cho sản phẩm: ${item.productName}');
          }
          if (item.shopId.isEmpty) {
            throw Exception('Thiếu mã gian hàng cho sản phẩm: ${item.productName}');
          }
        }
        
        // Lấy selectedItems từ _orderSummary với format đúng API yêu cầu
        // API CheckoutBody cần: ingredient_id và stall_id
        final selectedItems = _orderSummary!.items.map((item) => {
          'ingredient_id': item.id,
          'stall_id': item.shopId,
        }).toList();

        if (selectedItems.isEmpty) {
          throw Exception('Không có sản phẩm nào được chọn để thanh toán');
        }

        // Chuẩn bị thông tin người nhận (re-use logic với COD)
        String userName = _orderSummary!.customerName;
        String phoneNumber =
            _normalizePhoneNumber(_orderSummary?.phoneNumber ?? '');
        if (phoneNumber.isEmpty) {
          phoneNumber = '0912345678';
        }
        // Ưu tiên địa chỉ user đã thay đổi trên trang thanh toán
        String address = _orderSummary!.deliveryAddress;

        try {
          final profileResponse = await _userProfileService.getProfile();
          final profile = profileResponse.data;

          if (profile.tenNguoiDung.isNotEmpty) {
            userName = profile.tenNguoiDung;
          }

          if (profile.sdt != null && profile.sdt!.isNotEmpty) {
            final normalized = _normalizePhoneNumber(profile.sdt!);
            if (normalized.isNotEmpty) {
              phoneNumber = normalized;
            }
          }

          // KHÔNG ghi đè address từ profile nữa
          // Giữ nguyên address mà user đã chọn trên trang thanh toán
        } catch (_) {
          // bỏ qua, giữ fallback
        }

        if (_normalizePhoneNumber(phoneNumber).isEmpty) {
          phoneNumber = '0912345678';
        }

        // Loại bỏ đuôi ', Việt Nam' / ', Vietnam' hoặc gắn điểm Ghé chợ lấy
        if (loadedBefore?.deliveryMode == DeliveryMode.marketPickup) {
          address = '[Ghé chợ lấy] ${loadedBefore!.selectedPickupMarket}';
        } else {
          address = _cleanAddressForBackend(address);
        }

        final recipient = {
          'name': userName,
          'phone': phoneNumber,
          'address': address,
          'notes': buildCombinedNotes(loadedBefore),
        };
        
        if (AppConfig.enableApiLogging) {
          AppLogger.info('💳 [PAYMENT] Selected items: $selectedItems');
          AppLogger.info('💳 [PAYMENT] Recipient: $recipient');
        }
        
        // Nếu là Mua ngay, đảm bảo item đã vào giỏ trước khi checkout
        if (_isBuyNow) {
          for (final item in _orderSummary!.items) {
            if (FirebaseBootstrap.isInitialized && _addToCartUseCase != null) {
              await _addToCartUseCase(AddToCartParams(
                ingredientId: item.id,
                stallId: item.shopId,
                quantity: item.quantity.toDouble(),
                stallName: item.shopName,
                ingredientName: item.productName,
                imageUrl: item.productImage,
                price: item.price,
              ));
            } else {
              await _cartApiService.addToCart(
                maNguyenLieu: item.id,
                maGianHang: item.shopId,
                soLuong: item.quantity.toDouble(),
              );
            }
          }
        }

        final effectiveSlotId = loadedBefore?.timeSlotId ?? 'KG01';
        if (FirebaseBootstrap.isInitialized && _checkoutCartUseCase != null) {
          final marketInfo =
              _resolveMarketCoord(loadedBefore?.selectedPickupMarket ?? '');
          final orderId = await _checkoutCartUseCase.callWithDetails(
            selectedItems: selectedItems,
            paymentMethod: 'chuyen_khoan',
            deliveryAddress: address,
            recipient: recipient,
            timeSlotId: effectiveSlotId,
            deliveryFee: _orderSummary?.deliveryFee ?? 0,
            discountAmount: _orderSummary?.discountAmount ?? 0,
            voucherCode: _orderSummary?.voucherCode,
            deliveryLat: _orderSummary?.deliveryLat,
            deliveryLng: _orderSummary?.deliveryLng,
            distanceKm: _orderSummary?.distanceKm,
            marketId: marketInfo.$1,
            marketName: loadedBefore?.selectedPickupMarket ?? 'Chợ Bến Thành',
            deliveryMode: loadedBefore?.deliveryMode.name ?? 'homeDelivery',
          );
          if (_orderSummary?.voucherCode != null) {
            await _voucherService.markVoucherUsed(_orderSummary!.voucherCode!);
          }
          if (isClosed) return;
          _maDonHang = orderId;
          refreshCartBadge();

          // Chế độ Cloud thuần (không cần backend VNPay riêng): dùng mã QR VietQR động
          final amount = (_orderSummary?.total ?? 0).round();
          final shortCode = orderId.length > 8
              ? orderId.substring(orderId.length - 8).toUpperCase()
              : orderId.toUpperCase();
          final content = 'DNGO $shortCode';
          const bankBin = '970422';
          const accountNo = '0901234567';
          const accountName = 'DNGO MARKET';
          final qrUrl =
              'https://img.vietqr.io/image/$bankBin-$accountNo-compact2.png?amount=$amount&addInfo=${Uri.encodeComponent(content)}&accountName=${Uri.encodeComponent(accountName)}';
          emit(PaymentPendingVietQR(
            orderId: orderId,
            amount: amount.toDouble(),
            qrUrl: qrUrl,
            transferContent: content,
            bankLabel: 'MB Bank (VNPay / VietQR)',
            accountNumber: accountNo,
            accountName: accountName,
            orderSummary: _orderSummary!,
          ));
          return;
        }

        // Fallback REST checkout cho môi trường có server VNPay riêng
        final checkoutResponse = await _cartApiService.checkout(
          selectedItems: selectedItems,
          paymentMethod: 'chuyen_khoan',
          recipient: recipient,
          deliveryAddress: address,
          timeSlotId: effectiveSlotId,
        );
        
        if (AppConfig.enableApiLogging) {
          AppLogger.info('📦 [PAYMENT] Checkout response:');
          AppLogger.info('   success: ${checkoutResponse.success}');
          AppLogger.info('   maDonHang: "${checkoutResponse.maDonHang}"');
          AppLogger.info('   maThanhToan: "${checkoutResponse.maThanhToan}"');
          AppLogger.info('   tongTien: ${checkoutResponse.tongTien}');
        }
        
        if (!checkoutResponse.success || checkoutResponse.maDonHang.isEmpty) {
          throw Exception('Checkout failed: Không nhận được mã đơn hàng');
        }
        
        if (checkoutResponse.maThanhToan.isEmpty) {
          throw Exception('Checkout failed: Không nhận được mã thanh toán');
        }
        
        final maDonHang = checkoutResponse.maDonHang;
        final maThanhToan = checkoutResponse.maThanhToan;
        _maDonHang = maDonHang; // Lưu lại để dùng sau
        
        if (AppConfig.enableApiLogging) {
          AppLogger.info('✅ [PAYMENT] Checkout success!');
          AppLogger.info('📝 [PAYMENT] ma_don_hang: $maDonHang');
          AppLogger.info('💳 [PAYMENT] ma_thanh_toan: $maThanhToan');
          AppLogger.info('💰 [PAYMENT] tong_tien: ${checkoutResponse.tongTien}');
          AppLogger.info('📦 [PAYMENT] items_checkout: ${checkoutResponse.itemsCheckout}');
          AppLogger.info('💳 [PAYMENT] Step 2: Creating VNPay payment...');
        }
        
        // Bước 2: Gọi API /api/payment/vnpay/checkout với ma_thanh_toan từ bước 1
        // Input: { "ma_thanh_toan": "TTE4X3PXWT", "bankCode": "NCB" }
        final vnpayResponse = await _vnpayService.createVNPayCheckout(
          maThanhToan: maThanhToan,
          bankCode: 'NCB',
        );
        
        if (vnpayResponse.success && vnpayResponse.redirect.isNotEmpty) {
          // Mở URL VNPay trong trình duyệt
          final url = Uri.parse(vnpayResponse.redirect);
          if (await canLaunchUrl(url)) {
            await launchUrl(
              url,
              mode: LaunchMode.externalApplication, // Mở trong trình duyệt mặc định
            );
            
            if (AppConfig.enableApiLogging) {
              AppLogger.info('🎉 [PAYMENT] Đã mở VNPay payment URL');
              AppLogger.info('📝 [PAYMENT] Mã đơn hàng: $maDonHang');
              AppLogger.info('📝 [PAYMENT] Mã thanh toán: ${vnpayResponse.maThanhToan}');
            }
            
            // Quay lại state PaymentLoaded để chờ user thanh toán xong và quay lại app
            // Khi app resume, checkPaymentStatus() sẽ được gọi
            if (!isClosed) {
              emit(PaymentLoaded(
                orderSummary: _orderSummary!,
                selectedPaymentMethod: _selectedPaymentMethod,
                orderCode: maDonHang, // Giữ mã đơn hàng để check status sau
              ));
            }
          } else {
            throw Exception('Không thể mở URL thanh toán VNPay');
          }
        } else {
          throw Exception('Không nhận được URL thanh toán từ VNPay');
        }
      } else {
        // Thanh toán khi nhận hàng (COD)
        if (AppConfig.enableApiLogging) {
          AppLogger.info('💳 [PAYMENT] Processing COD payment...');
        }

        // Validate items
        for (final item in _orderSummary!.items) {
          if (item.id.isEmpty) {
            throw Exception(
                'Thiếu mã nguyên liệu cho sản phẩm: ${item.productName}');
          }
          if (item.shopId.isEmpty) {
            throw Exception(
                'Thiếu mã gian hàng cho sản phẩm: ${item.productName}');
          }
        }

        // Lấy selectedItems từ _orderSummary
        // API CheckoutBody cần: ingredient_id và stall_id
        final selectedItems = _orderSummary!.items
            .map((item) => {
                  'ingredient_id': item.id,
                  'stall_id': item.shopId,
                })
            .toList();

        if (selectedItems.isEmpty) {
          throw Exception('Không có sản phẩm nào được chọn để thanh toán');
        }

        // Với Mua ngay, đảm bảo item đã có trong giỏ trước khi checkout
        if (_isBuyNow) {
          for (final item in _orderSummary!.items) {
            if (FirebaseBootstrap.isInitialized && _addToCartUseCase != null) {
              await _addToCartUseCase(AddToCartParams(
                ingredientId: item.id,
                stallId: item.shopId,
                quantity: item.quantity.toDouble(),
                stallName: item.shopName,
                ingredientName: item.productName,
                imageUrl: item.productImage,
                price: item.price,
              ));
            } else {
              await _cartApiService.addToCart(
                maNguyenLieu: item.id,
                maGianHang: item.shopId,
                soLuong: item.quantity.toDouble(),
              );
            }
          }
        }

        // Lấy thông tin người nhận từ user profile
        String userName = _orderSummary!.customerName;
        // Ưu tiên số điện thoại từ order summary, fallback sau khi chuẩn hóa
        String phoneNumber =
            _normalizePhoneNumber(_orderSummary?.phoneNumber ?? '');
        if (phoneNumber.isEmpty) {
          phoneNumber = '0912345678'; // fallback an toàn
        }
        // Ưu tiên địa chỉ user đã thay đổi trên trang thanh toán
        String address = _orderSummary!.deliveryAddress;

        try {
          final profileResponse = await _userProfileService.getProfile();
          final profile = profileResponse.data;

          // Lấy tên từ profile
          if (profile.tenNguoiDung.isNotEmpty) {
            userName = profile.tenNguoiDung;
          }

          // Lấy số điện thoại từ profile
          if (profile.sdt != null && profile.sdt!.isNotEmpty) {
            final normalized = _normalizePhoneNumber(profile.sdt!);
            if (normalized.isNotEmpty) {
              phoneNumber = normalized;
            }
          }

          // KHÔNG ghi đè address từ profile nữa
          // Giữ nguyên address mà user đã chọn trên trang thanh toán

          if (AppConfig.enableApiLogging) {
            AppLogger.info('👤 [PAYMENT] User profile loaded');
            AppLogger.info('👤 [PAYMENT] Name: $userName');
            AppLogger.info('👤 [PAYMENT] Phone: $phoneNumber');
            AppLogger.info('👤 [PAYMENT] Address (from order): $address');
          }
        } catch (e) {
          if (AppConfig.enableApiLogging) {
            AppLogger.warning(
                '⚠️ [PAYMENT] Could not load user profile, using defaults: $e');
          }
        }

        // Đảm bảo số điện thoại cuối cùng hợp lệ, nếu không fallback mặc định
        if (_normalizePhoneNumber(phoneNumber).isEmpty) {
          if (AppConfig.enableApiLogging) {
            AppLogger.warning(
                '⚠️ [PAYMENT] Invalid phone after normalization, using fallback');
          }
          phoneNumber = '0912345678';
        }

        // Loại bỏ đuôi ', Việt Nam' / ', Vietnam' hoặc gắn điểm Ghé chợ lấy
        if (loadedBefore?.deliveryMode == DeliveryMode.marketPickup) {
          address = '[Ghé chợ lấy] ${loadedBefore!.selectedPickupMarket}';
        } else {
          address = _cleanAddressForBackend(address);
        }

        final recipient = {
          'name': userName,
          'phone': phoneNumber,
          'address': address,
          'notes': buildCombinedNotes(loadedBefore),
        };

        if (AppConfig.enableApiLogging) {
          AppLogger.info('💳 [PAYMENT] Selected items: $selectedItems');
          AppLogger.info('💳 [PAYMENT] Recipient: $recipient');
        }

        // Gọi CheckoutUseCase (Firestore) hoặc fallback REST checkout (COD / VietQR)
        final isVietQr = _selectedPaymentMethod == PaymentMethod.vietqr;
        final backendPayMethod = isVietQr ? 'vietqr' : 'tien_mat';
        final effectiveSlotId = loadedBefore?.timeSlotId ?? 'KG01';
        final marketInfo =
            _resolveMarketCoord(loadedBefore?.selectedPickupMarket ?? '');
        final String orderId;
        if (FirebaseBootstrap.isInitialized && _checkoutCartUseCase != null) {
          orderId = await _checkoutCartUseCase.callWithDetails(
            selectedItems: selectedItems,
            paymentMethod: backendPayMethod,
            deliveryAddress: address,
            recipient: recipient,
            timeSlotId: effectiveSlotId,
            deliveryFee: _orderSummary?.deliveryFee ?? 0,
            discountAmount: _orderSummary?.discountAmount ?? 0,
            voucherCode: _orderSummary?.voucherCode,
            deliveryLat: _orderSummary?.deliveryLat,
            deliveryLng: _orderSummary?.deliveryLng,
            distanceKm: _orderSummary?.distanceKm,
            marketId: marketInfo.$1,
            marketName: loadedBefore?.selectedPickupMarket ?? 'Chợ Bến Thành',
            deliveryMode: loadedBefore?.deliveryMode.name ?? 'homeDelivery',
          );
          if (_orderSummary?.voucherCode != null) {
            await _voucherService.markVoucherUsed(_orderSummary!.voucherCode!);
          }
        } else {
          final checkoutResponse = await _cartApiService.checkout(
            selectedItems: selectedItems,
            paymentMethod: isVietQr ? 'chuyen_khoan' : 'tien_mat',
            recipient: recipient,
            deliveryAddress: address,
            timeSlotId: effectiveSlotId,
          );

          if (!checkoutResponse.success || checkoutResponse.maDonHang.isEmpty) {
            throw Exception('Checkout failed: Không nhận được mã đơn hàng');
          }
          orderId = checkoutResponse.maDonHang;
        }

        if (isClosed) return;

        _maDonHang = orderId;
        refreshCartBadge();

        if (isVietQr) {
          final amount = (_orderSummary?.total ?? 0).round();
          final shortCode = orderId.length > 8
              ? orderId.substring(orderId.length - 8).toUpperCase()
              : orderId.toUpperCase();
          final content = 'DNGO $shortCode';
          const bankBin = '970422'; // MB Bank
          const accountNo = '0901234567';
          const accountName = 'DNGO MARKET';
          final qrUrl =
              'https://img.vietqr.io/image/$bankBin-$accountNo-compact2.png?amount=$amount&addInfo=${Uri.encodeComponent(content)}&accountName=${Uri.encodeComponent(accountName)}';
          emit(PaymentPendingVietQR(
            orderId: orderId,
            amount: amount.toDouble(),
            qrUrl: qrUrl,
            transferContent: content,
            bankLabel: 'MB Bank (VietQR)',
            accountNumber: accountNo,
            accountName: accountName,
            orderSummary: _orderSummary!,
          ));
          return;
        }

        final shortOrderId = orderId.length > 8
            ? orderId.substring(orderId.length - 6)
            : orderId;
        _notificationService?.pushLocalNotification(
          title: 'Đặt hàng thành công #$shortOrderId',
          body: loadedBefore?.deliveryMode == DeliveryMode.marketPickup
              ? 'Đơn Ghé chợ lấy đã gửi tới sạp. Chờ tiểu thương chuẩn bị nhé!'
              : 'Đơn hàng đã gửi tới tiểu thương, bạn sẽ nhận được thông báo khi sạp xác nhận.',
          type: 'order_status',
          orderId: orderId,
          playSound: false,
        );

        emit(PaymentSuccess(
          message: 'Đặt hàng thành công! Thanh toán khi nhận hàng.',
          orderId: orderId,
        ));
      }
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.error('❌ [PAYMENT] Lỗi khi xử lý thanh toán: ${e.toString()}');
      }
      if (!isClosed) {
        emit(PaymentFailure(
          errorMessage: 'Không thể xử lý thanh toán: ${e.toString()}',
        ));
      }
    }
  }

  /// Khách xác nhận đã chuyển khoản VietQR
  Future<void> confirmVietQrTransferred(String orderId) async {
    if (FirebaseBootstrap.isInitialized) {
      try {
        await _orderService.confirmVietQrOrderTransfer(orderId);
      } catch (e) {
        debugPrint('⚠️ [VIETQR] Không thể cập nhật paymentStatus: $e');
      }
    }

    _notificationService?.pushLocalNotification(
      title: 'Đã ghi nhận chuyển khoản VietQR',
      body: 'Đơn hàng đang chờ tiểu thương đối soát & chuẩn bị hàng.',
      type: 'order_status',
      orderId: orderId,
      playSound: false,
    );

    if (!isClosed) {
      emit(PaymentSuccess(
        message: 'Đã ghi nhận chuyển khoản VietQR! Sạp sẽ đối soát và chuẩn bị đơn ngay.',
        orderId: orderId,
      ));
    }
  }

  /// Get phương thức thanh toán đã chọn
  PaymentMethod get selectedPaymentMethod => _selectedPaymentMethod;

  /// Get tên phương thức thanh toán
  String getPaymentMethodName(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cashOnDelivery:
        return 'Thanh toán khi giao';
      case PaymentMethod.vietqr:
        return 'Chuyển khoản VietQR';
      case PaymentMethod.vnpay:
        return 'VNpay';
    }
  }

  /// Reset state về initial
  void resetState() {
    _selectedPaymentMethod = PaymentMethod.cashOnDelivery;
    _orderSummary = null;
    emit(PaymentInitial());
  }

  /// Lấy thông tin user từ /auth/me và gắn vào order summary
  Future<OrderSummary> _attachUserInfo(OrderSummary order) async {
    try {
      final profileResponse = await _userProfileService.getProfile();
      final profile = profileResponse.data;

      final name = profile.tenNguoiDung.isNotEmpty
          ? profile.tenNguoiDung
          : order.customerName;

      final phoneRaw = profile.sdt ?? order.phoneNumber;
      final phoneNormalized =
          _normalizePhoneNumber(phoneRaw).isNotEmpty ? _normalizePhoneNumber(phoneRaw) : order.phoneNumber;

      final savedActive = isDependencyRegistered<AddressBookService>()
          ? getIt<AddressBookService>().getActiveAddress()
          : null;

      final address = (savedActive != null && savedActive.address.isNotEmpty)
          ? savedActive.address
          : (profile.diaChi?.isNotEmpty == true
              ? profile.diaChi!
              : order.deliveryAddress);

      double? distanceKm = order.distanceKm;
      double deliveryFee = order.deliveryFee;
      if (savedActive != null) {
        final market = kMarketCoordinates[savedActive.marketId] ??
            kMarketCoordinates['C01']!;
        distanceKm = GeocodingService.calculateDistanceKm(
          market.lat,
          market.lng,
          savedActive.lat,
          savedActive.lng,
        );
        deliveryFee = GeocodingService.calculateShippingFee(
          distanceKm: distanceKm,
          isMarketPickup: false,
        );
      }

      return OrderSummary(
        customerName: name,
        phoneNumber: phoneNormalized,
        deliveryAddress: address,
        deliveryLat: savedActive?.lat ?? order.deliveryLat,
        deliveryLng: savedActive?.lng ?? order.deliveryLng,
        distanceKm: distanceKm,
        deliveryFee: deliveryFee,
        estimatedDelivery: order.estimatedDelivery,
        items: order.items,
        subtotal: order.subtotal,
        total: order.subtotal + deliveryFee - order.discountAmount,
      );
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.warning('⚠️ [PAYMENT] Không lấy được thông tin user: $e');
      }
      return order;
    }
  }

  /// Loại bỏ đuôi ', Việt Nam' / ', Vietnam' khỏi địa chỉ
  /// Backend chỉ ghi nhận thay đổi địa chỉ nếu không có đuôi này
  String _cleanAddressForBackend(String address) {
    var cleaned = address.trim();
    
    // Loại bỏ các biến thể đuôi Việt Nam
    final suffixes = [
      ', Việt Nam',
      ', Vietnam',
      ', Viet Nam',
      ',Việt Nam',
      ',Vietnam',
      ',Viet Nam',
    ];
    
    for (final suffix in suffixes) {
      if (cleaned.toLowerCase().endsWith(suffix.toLowerCase())) {
        cleaned = cleaned.substring(0, cleaned.length - suffix.length).trim();
        break;
      }
    }
    
    if (AppConfig.enableApiLogging) {
      AppLogger.info('📍 [PAYMENT] Address cleaned: "$address" -> "$cleaned"');
    }
    
    return cleaned;
  }

  /// Chuẩn hóa số điện thoại theo regex /^(0|\+84)\d{9,10}$/
  String _normalizePhoneNumber(String phone) {
    var normalized = phone.trim();
    // Loại bỏ khoảng trắng, dấu, giữ lại số và +
    normalized = normalized.replaceAll(RegExp(r'[^\d\+]'), '');

    if (normalized.startsWith('+84')) {
      normalized = '0${normalized.substring(3)}';
    }

    if (!normalized.startsWith('0')) {
      normalized = '0$normalized';
    }

    // Đảm bảo độ dài 10-11 chữ số
    if (normalized.length < 10 || normalized.length > 11) {
      return '';
    }

    return normalized;
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
