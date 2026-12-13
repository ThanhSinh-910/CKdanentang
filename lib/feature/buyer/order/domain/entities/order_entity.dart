/// Một mốc sự kiện trong hành trình đơn hàng (Buyer <-> Seller <-> Shipper).
class OrderTimelineEventEntity {
  final String id;
  final String kind;
  final String title;
  final String status;
  final String actorRole;
  final DateTime? timestamp;
  final String note;

  const OrderTimelineEventEntity({
    required this.id,
    required this.kind,
    required this.title,
    required this.status,
    required this.actorRole,
    this.timestamp,
    this.note = '',
  });

  factory OrderTimelineEventEntity.fromMap(Map<String, dynamic> map) {
    final kind = (map['kind'] ?? 'recorded_status').toString();
    final rawTime = map['timestamp'] ?? map['time'];
    DateTime? parsedTime;
    if (rawTime is DateTime) {
      parsedTime = rawTime;
    } else if (rawTime != null && rawTime.toString().isNotEmpty) {
      parsedTime = DateTime.tryParse(rawTime.toString());
    }
    return OrderTimelineEventEntity(
      id: (map['id'] ?? '${kind}_${parsedTime?.millisecondsSinceEpoch ?? 0}')
          .toString(),
      kind: kind,
      title: (map['title'] != null && map['title'].toString().isNotEmpty)
          ? map['title'].toString()
          : OrderTimelineBuilder.labelForKind(kind),
      status: (map['status'] ?? '').toString(),
      actorRole: (map['actorRole'] ?? map['role'] ?? 'system').toString(),
      timestamp: parsedTime,
      note: (map['note'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kind': kind,
      'title': title,
      'status': status,
      'actorRole': actorRole,
      'timestamp': timestamp?.toIso8601String(),
      'note': note,
    };
  }
}

/// Helper thuần Dart chuẩn hóa và tổng hợp timeline đơn hàng.
class OrderTimelineBuilder {
  OrderTimelineBuilder._();

  static const Map<String, String> _kindLabels = {
    'placed': 'Người mua đã đặt đơn',
    'confirmed': 'Tiểu thương đã xác nhận',
    'shipper_accepted': 'Shipper đã nhận đơn',
    'picked_up': 'Shipper đã lấy hàng',
    'shipping': 'Đang giao hàng',
    'delivered': 'Đã giao hàng',
    'cancelled': 'Đã hủy đơn',
    'delivery_failed': 'Giao hàng gặp sự cố',
    'recorded_status': 'Cập nhật trạng thái đơn hàng',
  };

  static const Map<String, String> _statusToKind = {
    'cho_xac_nhan': 'placed',
    'chua_xac_nhan': 'placed',
    'pending': 'placed',
    'da_xac_nhan': 'confirmed',
    'shipper_da_nhan': 'shipper_accepted',
    'da_lay_hang': 'picked_up',
    'dang_giao': 'shipping',
    'da_giao': 'delivered',
    'hoan_thanh': 'delivered',
    'hoan_tat': 'delivered',
    'da_huy': 'cancelled',
    'cancelled': 'cancelled',
    'giao_that_bai': 'delivery_failed',
  };

  static String labelForKind(String kind) =>
      _kindLabels[kind] ?? 'Cập nhật trạng thái đơn hàng';

  static String roleLabel(String role) {
    switch (role.toLowerCase()) {
      case 'buyer':
      case 'nguoi_mua':
        return 'Người mua';
      case 'seller':
      case 'nguoi_ban':
        return 'Tiểu thương';
      case 'shipper':
        return 'Shipper';
      default:
        return 'Hệ thống';
    }
  }

  static List<OrderTimelineEventEntity> normalize(
    List<OrderTimelineEventEntity> raw, {
    required String currentStatus,
    DateTime? createdAt,
  }) {
    if (raw.isNotEmpty) {
      final sorted = [...raw];
      sorted.sort((a, b) {
        final at = a.timestamp?.millisecondsSinceEpoch ?? 0;
        final bt = b.timestamp?.millisecondsSinceEpoch ?? 0;
        return at.compareTo(bt);
      });
      return sorted;
    }

    final events = <OrderTimelineEventEntity>[
      OrderTimelineEventEntity(
        id: 'synth_placed',
        kind: 'placed',
        title: labelForKind('placed'),
        status: 'cho_xac_nhan',
        actorRole: 'buyer',
        timestamp: createdAt,
      ),
    ];

    final normalizedStatus = currentStatus.trim().toLowerCase();
    final currentKind = _statusToKind[normalizedStatus];
    if (currentKind != null && currentKind != 'placed') {
      events.add(
        OrderTimelineEventEntity(
          id: 'synth_$currentKind',
          kind: currentKind,
          title: labelForKind(currentKind),
          status: currentStatus,
          actorRole: currentKind == 'confirmed'
              ? 'seller'
              : (currentKind == 'cancelled' ? 'buyer' : 'shipper'),
        ),
      );
    }
    return events;
  }
}

class OrderSummaryEntity {
  final String orderId;
  final String shopName;
  final double totalAmount;
  final String status;
  final DateTime orderDate;
  final String? paymentStatus;
  final String? paymentMethod;

  const OrderSummaryEntity({
    required this.orderId,
    required this.shopName,
    required this.totalAmount,
    required this.status,
    required this.orderDate,
    this.paymentStatus,
    this.paymentMethod,
  });
}

class OrderItemEntity {
  final String ingredientId;
  final String stallId;
  final String name;
  final double quantity;
  final double price;
  final String? unit;
  final String? imageUrl;

  const OrderItemEntity({
    required this.ingredientId,
    required this.stallId,
    required this.name,
    required this.quantity,
    required this.price,
    this.unit,
    this.imageUrl,
  });
}

class OrderDetailEntity {
  final String orderId;
  final String status;
  final double totalAmount;
  final List<OrderItemEntity> items;
  final List<OrderTimelineEventEntity> timeline;
  final String? shipperId;
  final String? shipperName;
  final String? shipperPhone;
  final String? recipientName;
  final String? recipientPhone;
  final String? deliveryAddress;
  final String? paymentMethod;
  final String? paymentStatus;
  final double codAmount;
  final bool codCollected;
  final String? marketId;
  final double? shipperLat;
  final double? shipperLng;
  final double? deliveryLat;
  final double? deliveryLng;
  final String? proofImageUrl;
  final double deliveryFee;
  final double discountAmount;
  final String? voucherCode;
  final DateTime? createdAt;

  const OrderDetailEntity({
    required this.orderId,
    required this.status,
    required this.totalAmount,
    required this.items,
    this.timeline = const [],
    this.shipperId,
    this.shipperName,
    this.shipperPhone,
    this.recipientName,
    this.recipientPhone,
    this.deliveryAddress,
    this.paymentMethod,
    this.paymentStatus,
    this.codAmount = 0,
    this.codCollected = false,
    this.marketId,
    this.shipperLat,
    this.shipperLng,
    this.deliveryLat,
    this.deliveryLng,
    this.proofImageUrl,
    this.deliveryFee = 0,
    this.discountAmount = 0,
    this.voucherCode,
    this.createdAt,
  });
}
