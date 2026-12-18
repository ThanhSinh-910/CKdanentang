part of 'payment_cubit.dart';

/// Base class cho tất cả các state của Payment
abstract class PaymentState extends Equatable {
  const PaymentState();

  @override
  List<Object?> get props => [];
}

/// State khởi tạo ban đầu
class PaymentInitial extends PaymentState {}

/// State đang tải thông tin thanh toán
class PaymentLoading extends PaymentState {}

/// Hình thức nhận hàng (Giao tận nơi vs Ghé chợ lấy không phí ship)
enum DeliveryMode {
  homeDelivery,
  marketPickup,
}

/// State tải thông tin thành công
class PaymentLoaded extends PaymentState {
  final OrderSummary orderSummary;
  final PaymentMethod selectedPaymentMethod;
  final String? orderCode; // Mã đơn hàng từ checkout
  final List<MapSuggestion> addressSuggestions;
  final bool isSearchingAddress;
  final String timeSlotId;
  final DeliveryMode deliveryMode;
  final String selectedPickupMarket;
  final List<String> selectedPrepOptions;
  final List<VoucherEntity> availableVouchers;
  final VoucherEntity? appliedVoucher;

  const PaymentLoaded({
    required this.orderSummary,
    required this.selectedPaymentMethod,
    this.orderCode,
    this.addressSuggestions = const [],
    this.isSearchingAddress = false,
    this.timeSlotId = '1',
    this.deliveryMode = DeliveryMode.homeDelivery,
    this.selectedPickupMarket = 'Chợ Bến Thành — Cổng chính (Q.1, TP.HCM)',
    this.selectedPrepOptions = const [],
    this.availableVouchers = const [],
    this.appliedVoucher,
  });

  @override
  List<Object?> get props => [
        orderSummary,
        selectedPaymentMethod,
        orderCode,
        addressSuggestions,
        isSearchingAddress,
        timeSlotId,
        deliveryMode,
        selectedPickupMarket,
        selectedPrepOptions,
        availableVouchers,
        appliedVoucher,
      ];

  PaymentLoaded copyWith({
    OrderSummary? orderSummary,
    PaymentMethod? selectedPaymentMethod,
    String? orderCode,
    List<MapSuggestion>? addressSuggestions,
    bool? isSearchingAddress,
    String? timeSlotId,
    DeliveryMode? deliveryMode,
    String? selectedPickupMarket,
    List<String>? selectedPrepOptions,
    List<VoucherEntity>? availableVouchers,
    VoucherEntity? appliedVoucher,
    bool clearAppliedVoucher = false,
  }) {
    return PaymentLoaded(
      orderSummary: orderSummary ?? this.orderSummary,
      selectedPaymentMethod:
          selectedPaymentMethod ?? this.selectedPaymentMethod,
      orderCode: orderCode ?? this.orderCode,
      addressSuggestions: addressSuggestions ?? this.addressSuggestions,
      isSearchingAddress: isSearchingAddress ?? this.isSearchingAddress,
      timeSlotId: timeSlotId ?? this.timeSlotId,
      deliveryMode: deliveryMode ?? this.deliveryMode,
      selectedPickupMarket: selectedPickupMarket ?? this.selectedPickupMarket,
      selectedPrepOptions: selectedPrepOptions ?? this.selectedPrepOptions,
      availableVouchers: availableVouchers ?? this.availableVouchers,
      appliedVoucher:
          clearAppliedVoucher ? null : (appliedVoucher ?? this.appliedVoucher),
    );
  }
}

/// State đang xử lý thanh toán
class PaymentProcessing extends PaymentState {}

/// State thanh toán thành công
class PaymentSuccess extends PaymentState {
  final String message;
  final String orderId;

  const PaymentSuccess({
    required this.message,
    required this.orderId,
  });

  @override
  List<Object?> get props => [message, orderId];
}

/// State thanh toán thất bại
class PaymentFailure extends PaymentState {
  final String errorMessage;

  const PaymentFailure({required this.errorMessage});

  @override
  List<Object?> get props => [errorMessage];
}

/// State đang chờ thanh toán VNPay (đã tạo đơn, chưa thanh toán xong)
class PaymentPendingVNPay extends PaymentState {
  final String orderId;
  final String message;
  final OrderSummary orderSummary;

  const PaymentPendingVNPay({
    required this.orderId,
    required this.message,
    required this.orderSummary,
  });

  @override
  List<Object?> get props => [orderId, message, orderSummary];
}

/// State đang chờ thanh toán VietQR động (đã tạo đơn trên Firestore)
class PaymentPendingVietQR extends PaymentState {
  final String orderId;
  final double amount;
  final String qrUrl;
  final String qrPayload;
  final String title;
  final String transferContent;
  final String bankLabel;
  final String accountNumber;
  final String accountName;
  final OrderSummary orderSummary;

  const PaymentPendingVietQR({
    required this.orderId,
    required this.amount,
    required this.qrUrl,
    this.qrPayload = '',
    this.title = 'Quét mã VietQR để thanh toán',
    required this.transferContent,
    required this.bankLabel,
    required this.accountNumber,
    required this.accountName,
    required this.orderSummary,
  });

  @override
  List<Object?> get props => [
        orderId,
        amount,
        qrUrl,
        qrPayload,
        title,
        transferContent,
        bankLabel,
        accountNumber,
        accountName,
        orderSummary,
      ];
}

/// Enum cho phương thức thanh toán
enum PaymentMethod {
  cashOnDelivery,
  vietqr,
  vnpay,
}

class OrderSummary {
  final String customerName;
  final String phoneNumber;
  final String deliveryAddress;
  final String estimatedDelivery;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double discountAmount;
  final String? voucherCode;
  final double? distanceKm;
  final double? deliveryLat;
  final double? deliveryLng;
  final double total;
  final String? notes;

  const OrderSummary({
    required this.customerName,
    required this.phoneNumber,
    required this.deliveryAddress,
    required this.estimatedDelivery,
    required this.items,
    required this.subtotal,
    this.deliveryFee = 0,
    this.discountAmount = 0,
    this.voucherCode,
    this.distanceKm,
    this.deliveryLat,
    this.deliveryLng,
    required this.total,
    this.notes,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    return OrderSummary(
      customerName: json['customerName'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      deliveryAddress: json['deliveryAddress'] ?? '',
      estimatedDelivery: json['estimatedDelivery'] ?? '',
      notes: json['notes'],
      items: (json['items'] as List?)
              ?.map((item) => OrderItem.fromJson(item))
              .toList() ??
          [],
      subtotal: (json['subtotal'] ?? 0).toDouble(),
      deliveryFee: (json['deliveryFee'] ?? 0).toDouble(),
      discountAmount: (json['discountAmount'] ?? 0).toDouble(),
      voucherCode: json['voucherCode']?.toString(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      deliveryLat: (json['deliveryLat'] as num?)?.toDouble(),
      deliveryLng: (json['deliveryLng'] as num?)?.toDouble(),
      total: (json['total'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'customerName': customerName,
      'phoneNumber': phoneNumber,
      'deliveryAddress': deliveryAddress,
      'estimatedDelivery': estimatedDelivery,
      'notes': notes,
      'items': items.map((item) => item.toJson()).toList(),
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'discountAmount': discountAmount,
      'voucherCode': voucherCode,
      'distanceKm': distanceKm,
      'deliveryLat': deliveryLat,
      'deliveryLng': deliveryLng,
      'total': total,
    };
  }

  OrderSummary copyWith({
    String? customerName,
    String? phoneNumber,
    String? deliveryAddress,
    String? estimatedDelivery,
    List<OrderItem>? items,
    double? subtotal,
    double? deliveryFee,
    double? discountAmount,
    String? voucherCode,
    bool clearVoucher = false,
    double? distanceKm,
    double? deliveryLat,
    double? deliveryLng,
    double? total,
    String? notes,
  }) {
    return OrderSummary(
      customerName: customerName ?? this.customerName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      estimatedDelivery: estimatedDelivery ?? this.estimatedDelivery,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      discountAmount: discountAmount ?? this.discountAmount,
      voucherCode: clearVoucher ? null : (voucherCode ?? this.voucherCode),
      distanceKm: distanceKm ?? this.distanceKm,
      deliveryLat: deliveryLat ?? this.deliveryLat,
      deliveryLng: deliveryLng ?? this.deliveryLng,
      total: total ?? this.total,
      notes: notes ?? this.notes,
    );
  }

  int get totalItemCount => items.length;
}

/// Model cho OrderItem
class OrderItem {
  final String id; // maNguyenLieu
  final String shopId; // maGianHang
  final String shopName;
  final String productName;
  final String productImage;
  final double price;
  final double weight;
  final String unit;
  final int quantity;

  const OrderItem({
    required this.id,
    this.shopId = '',
    required this.shopName,
    required this.productName,
    required this.productImage,
    required this.price,
    required this.weight,
    this.unit = 'KG',
    this.quantity = 1,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] ?? '',
      shopId: json['shopId'] ?? '',
      shopName: json['shopName'] ?? '',
      productName: json['productName'] ?? '',
      productImage: json['productImage'] ?? '',
      price: (json['price'] ?? 0).toDouble(),
      weight: (json['weight'] ?? 0).toDouble(),
      unit: json['unit'] ?? 'KG',
      quantity: json['quantity'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'shopId': shopId,
      'shopName': shopName,
      'productName': productName,
      'productImage': productImage,
      'price': price,
      'weight': weight,
      'unit': unit,
      'quantity': quantity,
    };
  }

  double get totalPrice => price * quantity;
}
