import 'package:equatable/equatable.dart';
import '../../../../../core/models/seller_order_model.dart';

enum OrderStatus {
  pending, // Chờ xác nhận (chua_xac_nhan)
  confirmed, // Đã xác nhận (da_xac_nhan)
  delivering, // Đang giao (dang_giao)
  completed, // Hoàn tất (hoan_tat)
  cancelled, // Đã hủy (da_huy)
}

/// Convert từ API status string sang enum
OrderStatus parseOrderStatus(String status) {
  switch (status) {
    case 'chua_xac_nhan':
      return OrderStatus.pending;
    case 'da_xac_nhan':
      return OrderStatus.confirmed;
    case 'dang_giao':
      return OrderStatus.delivering;
    case 'hoan_tat':
      return OrderStatus.completed;
    case 'da_huy':
      return OrderStatus.cancelled;
    default:
      return OrderStatus.pending;
  }
}

class OrderProduct extends Equatable {
  final String maNguyenLieu;
  final String name;
  final int quantity;
  final double price;
  final double total;

  const OrderProduct({
    required this.maNguyenLieu,
    required this.name,
    required this.quantity,
    required this.price,
    required this.total,
  });

  @override
  List<Object?> get props => [maNguyenLieu, name, quantity, price, total];
}

class SellerOrder extends Equatable {
  final String id;
  final String orderId;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String orderTime;
  final List<OrderProduct> products;
  final double amount;
  final OrderStatus status;
  final String paymentMethod;
  final String paymentStatus;
  final bool isPaid;

  const SellerOrder({
    required this.id,
    required this.orderId,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    required this.orderTime,
    required this.products,
    required this.amount,
    required this.status,
    required this.paymentMethod,
    this.paymentStatus = 'chua_thanh_toan',
    required this.isPaid,
  });

  /// Tạo từ API model
  factory SellerOrder.fromApiModel(SellerOrderModel model) {
    return SellerOrder(
      id: model.maDonHang,
      orderId: model.maDonHang,
      customerName: model.diaChiGiaoHang?.name ?? model.nguoiMua?.tenNguoiDung ?? 'Khách hàng',
      customerPhone: model.diaChiGiaoHang?.phone ?? model.nguoiMua?.sdt ?? '',
      customerAddress: model.diaChiGiaoHang?.address ?? '',
      orderTime: _formatOrderTime(model.thoiGianGiaoHang),
      products: model.chiTietDonHang.map((item) => OrderProduct(
        maNguyenLieu: item.maNguyenLieu,
        name: item.tenNguyenLieu,
        quantity: item.soLuong,
        price: item.giaCuoi,
        total: item.thanhTien,
      )).toList(),
      amount: model.tongTien,
      status: parseOrderStatus(model.tinhTrangDonHang),
      paymentMethod: model.thanhToan?.hinhThucText ?? '',
      paymentStatus: model.thanhToan?.tinhTrangThanhToan ?? 'chua_thanh_toan',
      isPaid: model.thanhToan?.daThanhToan ?? false,
    );
  }

  static String _formatOrderTime(DateTime? time) {
    if (time == null) return '';
    final now = DateTime.now();
    final diff = now.difference(time);
    
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} phút trước';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} giờ trước';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} ngày trước';
    } else {
      return '${time.day}/${time.month}/${time.year}';
    }
  }

  @override
  List<Object?> get props => [id, orderId, customerName, customerPhone, customerAddress, orderTime, products, amount, status, paymentMethod, paymentStatus, isPaid];
}

class SellerOrderState extends Equatable {
  final bool isLoading;
  final String? errorMessage;
  final List<SellerOrder> orders;
  final double totalToday;
  final int selectedNavIndex;
  final OrderStatus selectedTab;
  final String searchQuery;
  final String paymentFilter; // 'all' | 'paid' | 'unpaid'
  final bool sortByHighValue;

  const SellerOrderState({
    this.isLoading = false,
    this.errorMessage,
    this.orders = const [],
    this.totalToday = 0,
    this.selectedNavIndex = 0,
    this.selectedTab = OrderStatus.pending,
    this.searchQuery = '',
    this.paymentFilter = 'all',
    this.sortByHighValue = false,
  });

  /// Factory method để tạo state rỗng
  factory SellerOrderState.initial() {
    return const SellerOrderState(
      isLoading: true,
      selectedTab: OrderStatus.pending,
    );
  }

  SellerOrderState copyWith({
    bool? isLoading,
    String? errorMessage,
    List<SellerOrder>? orders,
    double? totalToday,
    int? selectedNavIndex,
    OrderStatus? selectedTab,
    String? searchQuery,
    String? paymentFilter,
    bool? sortByHighValue,
  }) {
    return SellerOrderState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      orders: orders ?? this.orders,
      totalToday: totalToday ?? this.totalToday,
      selectedNavIndex: selectedNavIndex ?? this.selectedNavIndex,
      selectedTab: selectedTab ?? this.selectedTab,
      searchQuery: searchQuery ?? this.searchQuery,
      paymentFilter: paymentFilter ?? this.paymentFilter,
      sortByHighValue: sortByHighValue ?? this.sortByHighValue,
    );
  }

  List<SellerOrder> get filteredOrders {
    Iterable<SellerOrder> list;
    if (selectedTab == OrderStatus.pending) {
      list = orders.where((order) => order.status == OrderStatus.pending);
    } else if (selectedTab == OrderStatus.confirmed ||
        selectedTab == OrderStatus.delivering) {
      list = orders.where((order) =>
          order.status == OrderStatus.confirmed ||
          order.status == OrderStatus.delivering);
    } else {
      list = orders.where((order) => order.status == selectedTab);
    }

    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((order) {
        final matchHeader = order.orderId.toLowerCase().contains(q) ||
            order.customerName.toLowerCase().contains(q) ||
            order.customerPhone.toLowerCase().contains(q);
        final matchItem =
            order.products.any((p) => p.name.toLowerCase().contains(q));
        return matchHeader || matchItem;
      });
    }

    if (paymentFilter == 'paid') {
      list = list.where((order) => order.isPaid);
    } else if (paymentFilter == 'unpaid') {
      list = list.where((order) => !order.isPaid);
    }

    final result = list.toList();
    if (sortByHighValue) {
      result.sort((a, b) => b.amount.compareTo(a.amount));
    }
    return result;
  }

  int get pendingCount =>
      orders.where((o) => o.status == OrderStatus.pending).length;
  int get deliveringCount => orders
      .where((o) =>
          o.status == OrderStatus.confirmed || o.status == OrderStatus.delivering)
      .length;
  int get completedCount =>
      orders.where((o) => o.status == OrderStatus.completed).length;

  bool get hasActiveFilters =>
      paymentFilter != 'all' || sortByHighValue || searchQuery.trim().isNotEmpty;

  @override
  List<Object?> get props => [
        isLoading,
        errorMessage,
        orders,
        totalToday,
        selectedNavIndex,
        selectedTab,
        searchQuery,
        paymentFilter,
        sortByHighValue,
      ];
}
