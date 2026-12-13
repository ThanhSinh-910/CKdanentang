import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../feature/buyer/order/domain/entities/order_entity.dart';
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import '../utils/status_formatter.dart';
import 'api_service.dart';
import 'auth/auth_service.dart';

/// Service để fetch/huỷ đơn hàng (ưu tiên Cloud Firestore, fallback REST).
class OrderService {
  final ApiService? _apiService;
  final AuthService? _authService;
  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuth? _injectedAuth;

  OrderService({
    ApiService? apiService,
    AuthService? authService,
    FirebaseFirestore? firestore,
    FirebaseAuth? firebaseAuth,
  })  : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null),
        _authService = authService ??
            (isDependencyRegistered<AuthService>() ? getIt<AuthService>() : null),
        _injectedFirestore = firestore,
        _injectedAuth = firebaseAuth;

  bool get _useFirestore {
    if (_injectedFirestore != null) return true;
    if (!FirebaseBootstrap.isInitialized) return false;
    try {
      return (_injectedAuth ?? FirebaseAuth.instance).currentUser != null;
    } catch (_) {
      return false;
    }
  }

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  FirebaseAuth get _firebaseAuth => _injectedAuth ?? FirebaseAuth.instance;

  /// Huỷ đơn hàng
  Future<CancelOrderResponse> cancelOrder(String maDonHang) async {
    if (_useFirestore) {
      final nowIso = DateTime.now().toIso8601String();
      await _firestore.collection('orders').doc(maDonHang).update({
        'status': 'da_huy',
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([
          {
            'id': 'evt_cancel_${DateTime.now().millisecondsSinceEpoch}',
            'kind': 'cancelled',
            'title': 'Đơn hàng đã bị hủy',
            'status': 'da_huy',
            'actorRole': 'buyer',
            'timestamp': nowIso,
            'note': '',
          },
        ]),
      });
      return CancelOrderResponse(
        success: true,
        maDonHang: maDonHang,
        restoredItems: const [],
        soMatHang: 0,
        message: 'Đã huỷ đơn hàng thành công',
      );
    }

    try {
      final token = await (_authService ?? getIt<AuthService>()).getToken();
      if (token == null) throw Exception('User not logged in');

      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.delete('/orders/$maDonHang');
      return CancelOrderResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      final msg = data is Map ? (data['message'] ?? 'Không thể huỷ đơn hàng') : 'Không thể huỷ đơn hàng';
      throw Exception(msg.toString());
    } catch (e) {
      debugPrint('❌ [ORDER SERVICE] Cancel order error: $e');
      rethrow;
    }
  }

  /// Fetch chi tiết đơn hàng
  Future<OrderDetailResponse> getOrderDetail(String maDonHang) async {
    if (_useFirestore) {
      final doc = await _firestore.collection('orders').doc(maDonHang).get();
      if (!doc.exists || doc.data() == null) {
        throw Exception('Không tìm thấy đơn hàng $maDonHang');
      }
      final d = doc.data()!;
      final rawItems = d['items'] as List<dynamic>? ?? const [];
      final items = rawItems.whereType<Map>().map((raw) {
        final m = Map<String, dynamic>.from(raw);
        final qty = (m['quantity'] ?? m['so_luong'] as num?)?.toInt() ?? 1;
        final price = (m['price'] ?? m['gia_cuoi'] as num?)?.toDouble() ?? 0.0;
        final ingId = (m['ingredientId'] ?? m['ma_nguyen_lieu'] ?? '').toString();
        final stallId = (m['stallId'] ?? m['ma_gian_hang'] ?? '').toString();
        return OrderItemDetail(
          maNguyenLieu: ingId,
          maGianHang: stallId,
          soLuong: qty,
          giaCuoi: price,
          thanhTien: price * qty,
          donViBan: m['unit']?.toString(),
          nguyenLieu: IngredientInfo(
            maNguyenLieu: ingId,
            tenNguyenLieu:
                (m['ingredientName'] ?? m['ten_nguyen_lieu'] ?? '').toString(),
            donVi: m['unit']?.toString(),
            hinhAnh: m['imageUrl']?.toString(),
          ),
          gianHang: ShopInfo(
            maGianHang: stallId,
            tenGianHang: (m['stallName'] ?? d['shopName'] ?? 'Gian hàng DNGO')
                .toString(),
          ),
        );
      }).toList();

      final rawCreated = d['createdAt'];
      final createdAt = rawCreated is Timestamp
          ? rawCreated.toDate()
          : DateTime.tryParse(rawCreated?.toString() ?? '');
      final status = (d['status'] ?? 'cho_xac_nhan').toString();
      final rawTimeline = d['timeline'] as List<dynamic>? ?? const [];
      final parsedTimeline = rawTimeline
          .whereType<Map>()
          .map((e) => OrderTimelineEventEntity.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      final shipperLoc = d['shipperLocation'] is Map
          ? Map<String, dynamic>.from(d['shipperLocation'] as Map)
          : null;

      return OrderDetailResponse(
        success: true,
        data: OrderDetailData(
          maDonHang: doc.id,
          maThanhToan: doc.id,
          maNguoiMua: d['buyerId']?.toString(),
          tongTien: (d['totalAmount'] as num?)?.toDouble() ?? 0.0,
          diaChiGiaoHang: DeliveryAddress(
            name: (d['buyerName'] ?? '').toString(),
            phone: (d['buyerPhone'] ?? '').toString(),
            address: (d['deliveryAddress'] ?? '').toString(),
          ),
          tinhTrangDonHang: status,
          thoiGianGiaoHang: createdAt,
          thanhToan: PaymentInfo(
            maThanhToan: doc.id,
            hinhThucThanhToan: (d['paymentMethod'] ?? 'tien_mat').toString(),
            tinhTrangThanhToan:
                (d['paymentStatus'] ?? 'chua_thanh_toan').toString(),
          ),
          items: items,
          timeline: OrderTimelineBuilder.normalize(
            parsedTimeline,
            currentStatus: status,
            createdAt: createdAt,
          ),
          shipperName: d['shipperName']?.toString(),
          shipperPhone: d['shipperPhone']?.toString(),
          codCollected: d['codCollected'] == true,
          marketId: d['marketId']?.toString(),
          shipperLat: (shipperLoc?['lat'] as num?)?.toDouble(),
          shipperLng: (shipperLoc?['lng'] as num?)?.toDouble(),
          deliveryLat: (d['deliveryLat'] as num?)?.toDouble(),
          deliveryLng: (d['deliveryLng'] as num?)?.toDouble(),
          proofImageUrl: d['proofImageUrl']?.toString(),
          deliveryFee: (d['deliveryFee'] as num?)?.toDouble() ?? 0.0,
          discountAmount: (d['discountAmount'] as num?)?.toDouble() ?? 0.0,
          voucherCode: d['voucherCode']?.toString(),
        ),
      );
    }

    try {
      final token = await (_authService ?? getIt<AuthService>()).getToken();
      if (token == null) throw Exception('User not logged in');

      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.get('/orders/$maDonHang');
      return OrderDetailResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      debugPrint('❌ [ORDER SERVICE] Error: $e');
      rethrow;
    }
  }

  /// Fetch danh sách đơn hàng
  Future<OrderListResponse> getOrders({
    int page = 1,
    int limit = 12,
  }) async {
    if (_useFirestore) {
      final uid = _firebaseAuth.currentUser?.uid;
      Query<Map<String, dynamic>> query = _firestore.collection('orders');
      if (uid != null && uid.isNotEmpty) {
        query = query.where('buyerId', isEqualTo: uid);
      }
      final snap = await query.limit(100).get();
      final models = snap.docs.map((doc) {
        final d = doc.data();
        final rawCreated = d['createdAt'];
        final createdAt = rawCreated is Timestamp
            ? rawCreated.toDate()
            : DateTime.tryParse(rawCreated?.toString() ?? '') ?? DateTime.now();
        return OrderModel(
          maDonHang: doc.id,
          tongTien: (d['totalAmount'] as num?)?.toDouble() ?? 0.0,
          diaChiGiaoHang: DeliveryAddress(
            name: (d['buyerName'] ?? '').toString(),
            phone: (d['buyerPhone'] ?? '').toString(),
            address: (d['deliveryAddress'] ?? '').toString(),
          ),
          tinhTrangDonHang: (d['status'] ?? 'cho_xac_nhan').toString(),
          thoiGianGiaoHang: createdAt,
          maThanhToan: doc.id,
          thanhToan: PaymentInfo(
            maThanhToan: doc.id,
            hinhThucThanhToan: (d['paymentMethod'] ?? 'tien_mat').toString(),
            tinhTrangThanhToan:
                (d['paymentStatus'] ?? 'chua_thanh_toan').toString(),
          ),
        );
      }).toList()
        ..sort((a, b) => (b.thoiGianGiaoHang ?? DateTime(1970))
            .compareTo(a.thoiGianGiaoHang ?? DateTime(1970)));

      final safePage = page < 1 ? 1 : page;
      final start = (safePage - 1) * limit;
      final end =
          (start + limit > models.length) ? models.length : start + limit;
      final sliced =
          start >= models.length ? <OrderModel>[] : models.sublist(start, end);

      return OrderListResponse(
        success: true,
        items: sliced,
        total: models.length,
        page: safePage,
        limit: limit,
        totalPages: models.isEmpty ? 1 : ((models.length + limit - 1) ~/ limit),
      );
    }

    try {
      final auth = _authService ?? getIt<AuthService>();
      final token = await auth.getToken();
      if (token == null) throw Exception('User not logged in');

      final buyerId = await auth.getBuyerId();
      if (buyerId == null) throw Exception('Buyer ID not found');

      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.get(
        '/orders/',
        queryParameters: {
          'buyer_id': buyerId,
          'page': page,
          'limit': limit,
        },
      );

      return OrderListResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      debugPrint('❌ [ORDER SERVICE] Error: $e');
      rethrow;
    }
  }

  /// Lắng nghe tọa độ Shipper và trạng thái đơn hàng realtime qua Firestore (`orders/{orderId}`).
  Stream<OrderLiveTrackingData?> watchOrderLiveTracking(String orderId) {
    if (!FirebaseBootstrap.isInitialized && _injectedFirestore == null) {
      return const Stream.empty();
    }
    return _firestore.collection('orders').doc(orderId).snapshots().map((snap) {
      final data = snap.data();
      if (data == null) return null;
      final loc = data['shipperLocation'] as Map<String, dynamic>?;
      return OrderLiveTrackingData(
        shipperLat: (loc?['lat'] as num?)?.toDouble(),
        shipperLng: (loc?['lng'] as num?)?.toDouble(),
        deliveryLat: (data['deliveryLat'] as num?)?.toDouble(),
        deliveryLng: (data['deliveryLng'] as num?)?.toDouble(),
        proofImageUrl: data['proofImageUrl']?.toString(),
        status: data['status']?.toString(),
      );
    });
  }

  /// Đánh dấu khách hàng đã xác nhận chuyển khoản VietQR trên Firestore.
  Future<void> confirmVietQrOrderTransfer(String orderId) async {
    if (!FirebaseBootstrap.isInitialized && _injectedFirestore == null) return;
    await _firestore.collection('orders').doc(orderId).update({
      'paymentStatus': 'cho_xac_nhan_ck',
      'vietQrRef': 'DNGO ${orderId.toUpperCase()}',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

/// Dữ liệu theo dõi lộ trình Shipper realtime phục vụ tầng Presentation.
class OrderLiveTrackingData {
  final double? shipperLat;
  final double? shipperLng;
  final double? deliveryLat;
  final double? deliveryLng;
  final String? proofImageUrl;
  final String? status;

  const OrderLiveTrackingData({
    this.shipperLat,
    this.shipperLng,
    this.deliveryLat,
    this.deliveryLng,
    this.proofImageUrl,
    this.status,
  });
}

/// Model cho response danh sách đơn hàng
class OrderListResponse {
  final bool success;
  final List<OrderModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  OrderListResponse({
    required this.success,
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  factory OrderListResponse.fromJson(Map<String, dynamic> json) {
    return OrderListResponse(
      success: json['success'] ?? true,
      items: (json['items'] as List<dynamic>?)
              ?.map((item) => OrderModel.fromJson(item))
              .toList() ??
          [],
      total: json['total'] ?? 0,
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 12,
      totalPages: json['totalPages'] ?? 1,
    );
  }
}

/// Model cho đơn hàng
class OrderModel {
  final String maDonHang;
  final double tongTien;
  final DeliveryAddress? diaChiGiaoHang;
  final String tinhTrangDonHang;
  final DateTime? thoiGianGiaoHang;
  final String? maThanhToan;
  final PaymentInfo? thanhToan;

  OrderModel({
    required this.maDonHang,
    required this.tongTien,
    this.diaChiGiaoHang,
    required this.tinhTrangDonHang,
    this.thoiGianGiaoHang,
    this.maThanhToan,
    this.thanhToan,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    // Parse địa chỉ giao hàng từ JSON string
    DeliveryAddress? address;
    if (json['dia_chi_giao_hang'] != null) {
      try {
        final decoded = jsonDecode(json['dia_chi_giao_hang']);
        if (decoded is Map<String, dynamic>) {
          address = DeliveryAddress.fromJson(decoded);
        } else {
          debugPrint('Info: dia_chi_giao_hang is not a map: $decoded');
        }
      } catch (e) {
        debugPrint('Error parsing address: $e');
      }
    }

    return OrderModel(
      maDonHang: json['ma_don_hang'] ?? '',
      tongTien: _parseToDouble(json['tong_tien']),
      diaChiGiaoHang: address,
      tinhTrangDonHang: json['tinh_trang_don_hang'] ?? '',
      thoiGianGiaoHang: json['thoi_gian_giao_hang'] != null
          ? DateTime.tryParse(json['thoi_gian_giao_hang'])
          : null,
      maThanhToan: json['ma_thanh_toan'],
      thanhToan: json['thanh_toan'] != null
          ? PaymentInfo.fromJson(json['thanh_toan'])
          : null,
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  /// Check trạng thái đơn hàng
  bool get isPending => tinhTrangDonHang == 'cho_xac_nhan';
  bool get isConfirmed => tinhTrangDonHang == 'da_xac_nhan';
  bool get isShipping => tinhTrangDonHang == 'dang_giao';
  bool get isDelivered => tinhTrangDonHang == 'da_giao';
  bool get isCancelled => tinhTrangDonHang == 'da_huy';

  /// Check trạng thái thanh toán
  bool get isPaid => thanhToan?.tinhTrangThanhToan == 'da_thanh_toan';
}

/// Model cho địa chỉ giao hàng
class DeliveryAddress {
  final String name;
  final String phone;
  final String address;

  DeliveryAddress({
    required this.name,
    required this.phone,
    required this.address,
  });

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) {
    return DeliveryAddress(
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      address: json['address'] ?? '',
    );
  }
}

/// Model cho thông tin thanh toán
class PaymentInfo {
  final String maThanhToan;
  final String hinhThucThanhToan;
  final String tinhTrangThanhToan;
  final DateTime? thoiGianThanhToan;

  PaymentInfo({
    required this.maThanhToan,
    required this.hinhThucThanhToan,
    required this.tinhTrangThanhToan,
    this.thoiGianThanhToan,
  });

  factory PaymentInfo.fromJson(Map<String, dynamic> json) {
    return PaymentInfo(
      maThanhToan: json['ma_thanh_toan'] ?? '',
      hinhThucThanhToan: json['hinh_thuc_thanh_toan'] ?? '',
      tinhTrangThanhToan: json['tinh_trang_thanh_toan'] ?? '',
      thoiGianThanhToan: json['thoi_gian_thanh_toan'] != null
          ? DateTime.tryParse(json['thoi_gian_thanh_toan'])
          : null,
    );
  }

  String get paymentMethodDisplay {
    return StatusFormatter.formatPaymentMethod(hinhThucThanhToan);
  }

  String get paymentStatusDisplay {
    return StatusFormatter.formatOrderStatus(tinhTrangThanhToan);
  }
}


/// Model cho response chi tiết đơn hàng
class OrderDetailResponse {
  final bool success;
  final OrderDetailData data;

  OrderDetailResponse({
    required this.success,
    required this.data,
  });

  OrderDetailResponse copyWith({
    bool? success,
    OrderDetailData? data,
  }) {
    return OrderDetailResponse(
      success: success ?? this.success,
      data: data ?? this.data,
    );
  }

  factory OrderDetailResponse.fromJson(Map<String, dynamic> json) {
    return OrderDetailResponse(
      success: json['success'] ?? true,
      data: OrderDetailData.fromJson(json['data'] ?? {}),
    );
  }
}

/// Model cho data chi tiết đơn hàng
class OrderDetailData {
  final String maDonHang;
  final String? maThanhToan;
  final String? maNguoiMua;
  final double tongTien;
  final DeliveryAddress? diaChiGiaoHang;
  final String tinhTrangDonHang;
  final DateTime? thoiGianGiaoHang;
  final PaymentInfo? thanhToan;
  final List<OrderItemDetail> items;
  final List<OrderTimelineEventEntity> timeline;
  final String? shipperName;
  final String? shipperPhone;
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

  OrderDetailData({
    required this.maDonHang,
    this.maThanhToan,
    this.maNguoiMua,
    required this.tongTien,
    this.diaChiGiaoHang,
    required this.tinhTrangDonHang,
    this.thoiGianGiaoHang,
    this.thanhToan,
    required this.items,
    this.timeline = const [],
    this.shipperName,
    this.shipperPhone,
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
  });

  OrderDetailData copyWith({
    String? maDonHang,
    String? maThanhToan,
    String? maNguoiMua,
    double? tongTien,
    DeliveryAddress? diaChiGiaoHang,
    String? tinhTrangDonHang,
    DateTime? thoiGianGiaoHang,
    PaymentInfo? thanhToan,
    List<OrderItemDetail>? items,
    List<OrderTimelineEventEntity>? timeline,
    String? shipperName,
    String? shipperPhone,
    bool? codCollected,
    String? marketId,
    double? shipperLat,
    double? shipperLng,
    double? deliveryLat,
    double? deliveryLng,
    String? proofImageUrl,
    double? deliveryFee,
    double? discountAmount,
    String? voucherCode,
  }) {
    return OrderDetailData(
      maDonHang: maDonHang ?? this.maDonHang,
      maThanhToan: maThanhToan ?? this.maThanhToan,
      maNguoiMua: maNguoiMua ?? this.maNguoiMua,
      tongTien: tongTien ?? this.tongTien,
      diaChiGiaoHang: diaChiGiaoHang ?? this.diaChiGiaoHang,
      tinhTrangDonHang: tinhTrangDonHang ?? this.tinhTrangDonHang,
      thoiGianGiaoHang: thoiGianGiaoHang ?? this.thoiGianGiaoHang,
      thanhToan: thanhToan ?? this.thanhToan,
      items: items ?? this.items,
      timeline: timeline ?? this.timeline,
      shipperName: shipperName ?? this.shipperName,
      shipperPhone: shipperPhone ?? this.shipperPhone,
      codCollected: codCollected ?? this.codCollected,
      marketId: marketId ?? this.marketId,
      shipperLat: shipperLat ?? this.shipperLat,
      shipperLng: shipperLng ?? this.shipperLng,
      deliveryLat: deliveryLat ?? this.deliveryLat,
      deliveryLng: deliveryLng ?? this.deliveryLng,
      proofImageUrl: proofImageUrl ?? this.proofImageUrl,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      discountAmount: discountAmount ?? this.discountAmount,
      voucherCode: voucherCode ?? this.voucherCode,
    );
  }

  factory OrderDetailData.fromJson(Map<String, dynamic> json) {
    // Parse địa chỉ giao hàng từ JSON string
    DeliveryAddress? address;
    if (json['dia_chi_giao_hang'] != null) {
      try {
        final rawAddr = json['dia_chi_giao_hang'];
        final addressJson = rawAddr is String ? jsonDecode(rawAddr) : rawAddr;
        if (addressJson is Map<String, dynamic>) {
          address = DeliveryAddress.fromJson(addressJson);
        }
      } catch (e) {
        debugPrint('Error parsing address: $e');
      }
    }

    final status = (json['tinh_trang_don_hang'] ?? '').toString();
    final createdAt = json['thoi_gian_giao_hang'] != null
        ? DateTime.tryParse(json['thoi_gian_giao_hang'].toString())
        : null;
    final rawTimeline = json['timeline'] as List<dynamic>? ?? const [];
    final parsedTimeline = rawTimeline
        .whereType<Map>()
        .map((e) => OrderTimelineEventEntity.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    return OrderDetailData(
      maDonHang: json['ma_don_hang'] ?? '',
      maThanhToan: json['ma_thanh_toan'],
      maNguoiMua: json['ma_nguoi_mua'],
      tongTien: _parseToDouble(json['tong_tien']),
      diaChiGiaoHang: address,
      tinhTrangDonHang: status,
      thoiGianGiaoHang: createdAt,
      thanhToan: json['thanh_toan'] != null
          ? PaymentInfo.fromJson(json['thanh_toan'])
          : null,
      items: (json['items'] as List<dynamic>?)
              ?.map((item) => OrderItemDetail.fromJson(item))
              .toList() ??
          [],
      timeline: OrderTimelineBuilder.normalize(
        parsedTimeline,
        currentStatus: status,
        createdAt: createdAt,
      ),
      shipperName: json['shipper_name']?.toString(),
      shipperPhone: json['shipper_phone']?.toString(),
      codCollected: json['cod_collected'] == true,
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  String get orderStatusDisplay {
    return StatusFormatter.formatOrderStatus(tinhTrangDonHang);
  }
}

/// Model cho item trong chi tiết đơn hàng
class OrderItemDetail {
  final String maNguyenLieu;
  final String maGianHang;
  final int soLuong;
  final double giaCuoi;
  final double thanhTien;
  final String? maMonAn;
  final IngredientInfo? nguyenLieu;
  final ShopInfo? gianHang;
  final String? donViBan;

  OrderItemDetail({
    required this.maNguyenLieu,
    required this.maGianHang,
    required this.soLuong,
    required this.giaCuoi,
    required this.thanhTien,
    this.maMonAn,
    this.nguyenLieu,
    this.gianHang,
    this.donViBan,
  });

  OrderItemDetail copyWith({
    String? maNguyenLieu,
    String? maGianHang,
    int? soLuong,
    double? giaCuoi,
    double? thanhTien,
    String? maMonAn,
    IngredientInfo? nguyenLieu,
    ShopInfo? gianHang,
    String? donViBan,
  }) {
    return OrderItemDetail(
      maNguyenLieu: maNguyenLieu ?? this.maNguyenLieu,
      maGianHang: maGianHang ?? this.maGianHang,
      soLuong: soLuong ?? this.soLuong,
      giaCuoi: giaCuoi ?? this.giaCuoi,
      thanhTien: thanhTien ?? this.thanhTien,
      maMonAn: maMonAn ?? this.maMonAn,
      nguyenLieu: nguyenLieu ?? this.nguyenLieu,
      gianHang: gianHang ?? this.gianHang,
      donViBan: donViBan ?? this.donViBan,
    );
  }

  factory OrderItemDetail.fromJson(Map<String, dynamic> json) {
    return OrderItemDetail(
      maNguyenLieu: json['ma_nguyen_lieu'] ?? '',
      maGianHang: json['ma_gian_hang'] ?? '',
      soLuong: (json['so_luong'] as num?)?.toInt() ?? 0,
      giaCuoi: _parseToDouble(json['gia_cuoi']),
      thanhTien: _parseToDouble(json['thanh_tien']),
      maMonAn: json['ma_mon_an'],
      nguyenLieu: json['nguyen_lieu'] != null
          ? IngredientInfo.fromJson(json['nguyen_lieu'])
          : null,
      gianHang: json['gian_hang'] != null
          ? ShopInfo.fromJson(json['gian_hang'])
          : null,
      donViBan: json['don_vi_ban'],
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

/// Model cho thông tin nguyên liệu
class IngredientInfo {
  final String maNguyenLieu;
  final String tenNguyenLieu;
  final String? donVi;
  final String? hinhAnh;

  IngredientInfo({
    required this.maNguyenLieu,
    required this.tenNguyenLieu,
    this.donVi,
    this.hinhAnh,
  });

  IngredientInfo copyWith({
    String? maNguyenLieu,
    String? tenNguyenLieu,
    String? donVi,
    String? hinhAnh,
  }) {
    return IngredientInfo(
      maNguyenLieu: maNguyenLieu ?? this.maNguyenLieu,
      tenNguyenLieu: tenNguyenLieu ?? this.tenNguyenLieu,
      donVi: donVi ?? this.donVi,
      hinhAnh: hinhAnh ?? this.hinhAnh,
    );
  }

  factory IngredientInfo.fromJson(Map<String, dynamic> json) {
    return IngredientInfo(
      maNguyenLieu: json['ma_nguyen_lieu'] ?? '',
      tenNguyenLieu: json['ten_nguyen_lieu'] ?? '',
      donVi: json['don_vi'],
      hinhAnh: json['hinh_anh'] ?? json['hinhAnh'],
    );
  }
}

/// Model cho thông tin gian hàng
class ShopInfo {
  final String maGianHang;
  final String tenGianHang;
  final String? viTri;
  final String? hinhAnh;

  ShopInfo({
    required this.maGianHang,
    required this.tenGianHang,
    this.viTri,
    this.hinhAnh,
  });

  factory ShopInfo.fromJson(Map<String, dynamic> json) {
    return ShopInfo(
      maGianHang: json['ma_gian_hang'] ?? '',
      tenGianHang: json['ten_gian_hang'] ?? '',
      viTri: json['vi_tri'],
      hinhAnh: json['hinh_anh'],
    );
  }
}


/// Model cho response huỷ đơn hàng
class CancelOrderResponse {
  final bool success;
  final String maDonHang;
  final List<RestoredItem> restoredItems;
  final int soMatHang;
  final String message;

  CancelOrderResponse({
    required this.success,
    required this.maDonHang,
    required this.restoredItems,
    required this.soMatHang,
    required this.message,
  });

  factory CancelOrderResponse.fromJson(Map<String, dynamic> json) {
    return CancelOrderResponse(
      success: json['success'] ?? false,
      maDonHang: json['ma_don_hang'] ?? '',
      restoredItems: (json['restored_items'] as List<dynamic>?)
              ?.map((item) => RestoredItem.fromJson(item))
              .toList() ??
          [],
      soMatHang: json['so_mat_hang'] ?? 0,
      message: json['message'] ?? '',
    );
  }
}

/// Model cho item được khôi phục về giỏ hàng
class RestoredItem {
  final String maNguyenLieu;
  final String maGianHang;
  final int soLuong;

  RestoredItem({
    required this.maNguyenLieu,
    required this.maGianHang,
    required this.soLuong,
  });

  factory RestoredItem.fromJson(Map<String, dynamic> json) {
    return RestoredItem(
      maNguyenLieu: json['ma_nguyen_lieu'] ?? '',
      maGianHang: json['ma_gian_hang'] ?? '',
      soLuong: (json['so_luong'] as num?)?.toInt() ?? 0,
    );
  }
}
