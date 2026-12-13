import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cart_item_model.dart';

/// DataSource quản lý giỏ hàng và tạo đơn hàng trên Cloud Firestore.
class FirebaseCartDataSource {
  static const String _orderApiUrl = String.fromEnvironment('ORDER_API_URL');

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Dio _dio;

  FirebaseCartDataSource({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    Dio? dio,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _dio = dio ?? Dio();

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Người dùng chưa đăng nhập Firebase');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _itemsCollection(String uid) {
    return _firestore.collection('carts').doc(uid).collection('items');
  }

  Future<List<CartItemModel>> getCartItems() async {
    final uid = _uid;
    final snapshot = await _itemsCollection(uid).get();
    final items = <CartItemModel>[];
    for (final doc in snapshot.docs) {
      var model = CartItemModel.fromJson({'id': doc.id, ...doc.data()});
      // Tự đồng bộ lại đơn giá từ catalog nếu item từng lưu giá < 1000đ do lỗi parse trước đây
      if (model.price > 0 && model.price < 1000 && model.ingredientId.isNotEmpty) {
        try {
          final ingDoc = await _firestore
              .collection('ingredients')
              .doc(model.ingredientId)
              .get();
          final data = ingDoc.data();
          if (data != null) {
            final sellers = data['sellers'] as List<dynamic>?;
            final firstSeller =
                (sellers != null && sellers.isNotEmpty && sellers.first is Map)
                    ? Map<String, dynamic>.from(sellers.first as Map)
                    : null;
            final serverPrice =
                (data['gia_cuoi'] ?? firstSeller?['gia_cuoi']) as num?;
            if (serverPrice != null && serverPrice >= 1000) {
              model = CartItemModel(
                id: model.id,
                ingredientId: model.ingredientId,
                stallId: model.stallId,
                stallName: model.stallName,
                ingredientName: model.ingredientName,
                imageUrl: model.imageUrl,
                price: serverPrice.toDouble(),
                quantity: model.quantity,
                cartId: model.cartId,
              );
              await _itemsCollection(uid).doc(doc.id).set({
                'price': serverPrice.toDouble(),
              }, SetOptions(merge: true));
            }
          }
        } catch (_) {}
      }
      items.add(model);
    }
    return items;
  }

  /// Lấy snapshot hiện tại của một item trên Firestore phục vụ ConflictResolver.
  Future<({Map<String, dynamic> payload, DateTime updatedAt})?> getItemSnapshot(
    String itemId,
  ) async {
    final uid = _uid;
    final doc = await _itemsCollection(uid).doc(itemId).get();
    if (!doc.exists || doc.data() == null) return null;
    final data = Map<String, dynamic>.from(doc.data()!);
    final ts = data['updatedAt'];
    final updatedAt = ts is Timestamp
        ? ts.toDate()
        : DateTime.tryParse(ts?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
    return (payload: data, updatedAt: updatedAt);
  }

  Future<void> upsertItem(CartItemModel item) async {
    final uid = _uid;
    await _itemsCollection(uid).doc(item.id).set({
      ...item.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Chỉ cập nhật số lượng để không ghi đè mất tên, giá và hình ảnh trên Firestore.
  Future<void> updateQuantityOnly(String itemId, int quantity) async {
    final uid = _uid;
    await _itemsCollection(uid).doc(itemId).set({
      'quantity': quantity,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteItem(String itemId) async {
    final uid = _uid;
    await _itemsCollection(uid).doc(itemId).delete();
  }

  Future<String> checkout(
    List<CartItemModel> selectedItems, {
    String paymentMethod = 'tien_mat',
    String? deliveryAddress,
    Map<String, dynamic>? recipient,
    String? timeSlotId,
    double deliveryFee = 0,
    double discountAmount = 0,
    String? voucherCode,
    double? deliveryLat,
    double? deliveryLng,
    double? distanceKm,
    String? marketId,
    String? marketName,
    String? deliveryMode,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Người dùng chưa đăng nhập Firebase');
    }
    final uid = user.uid;

    if (selectedItems.isEmpty) {
      throw Exception('Vui lòng chọn ít nhất 1 sản phẩm để đặt hàng.');
    }

    if (_orderApiUrl.isNotEmpty) {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw Exception('Không thể xác thực phiên Firebase để đặt hàng.');
      }
      try {
        final response = await _dio.post(
          _orderApiUrl,
          data: {
            'items': selectedItems
                .map((e) => {
                      'cartItemId': e.id,
                      'ingredientId': e.ingredientId,
                      'quantity': e.quantity,
                    })
                .toList(),
            'paymentMethod': paymentMethod,
            if (deliveryAddress != null) 'deliveryAddress': deliveryAddress,
            if (recipient != null) 'recipient': recipient,
            if (timeSlotId != null) 'timeSlotId': timeSlotId,
          },
          options: Options(
            headers: {'Authorization': 'Bearer $idToken'},
          ),
        );
        final data = response.data;
        if (data is Map && data['orderId'] != null) {
          return data['orderId'].toString();
        }
        throw Exception('Phản hồi đặt hàng từ server không hợp lệ.');
      } on DioException catch (e) {
        final resData = e.response?.data;
        final serverMsg = resData is Map ? resData['message']?.toString() : null;
        throw Exception(
          (serverMsg != null && serverMsg.isNotEmpty)
              ? serverMsg
              : 'Không thể đặt hàng (${e.response?.statusCode ?? e.message})',
        );
      }
    }

    // Chế độ Spark (ghi trực tiếp Firestore): tự kiểm tra lại tồn kho & giá hiện tại từ server
    var totalAmount = 0.0;
    final verifiedItemMaps = <Map<String, dynamic>>[];

    for (final item in selectedItems) {
      var effectivePrice = item.price;
      if (item.ingredientId.isNotEmpty) {
        final ingDoc = await _firestore
            .collection('ingredients')
            .doc(item.ingredientId)
            .get();
        if (ingDoc.exists && ingDoc.data() != null) {
          final data = ingDoc.data()!;
          final ten = (data['ten_nguyen_lieu'] ?? item.ingredientName).toString();
          final donVi = (data['don_vi'] ?? 'sản phẩm').toString();
          final sellers = data['sellers'] as List<dynamic>?;
          final firstSeller =
              (sellers != null && sellers.isNotEmpty && sellers.first is Map)
                  ? Map<String, dynamic>.from(sellers.first as Map)
                  : null;
          final stockNum =
              (data['so_luong_ban'] ?? firstSeller?['so_luong_ban']) as num?;
          if (stockNum != null && item.quantity > stockNum) {
            final available = stockNum > 0 ? stockNum.toInt() : 0;
            throw Exception(
              '$ten chỉ còn $available $donVi, vui lòng cập nhật giỏ hàng.',
            );
          }
          final serverPrice =
              (data['gia_cuoi'] ?? firstSeller?['gia_cuoi']) as num?;
          if (serverPrice != null && serverPrice > 0) {
            effectivePrice = serverPrice.toDouble();
          }
        }
      }
      totalAmount += effectivePrice * item.quantity;
      final itemMap = item.toJson();
      itemMap['price'] = effectivePrice;
      verifiedItemMaps.add(itemMap);
    }

    final orderRef = _firestore.collection('orders').doc();

    final stallIds = selectedItems
        .map((item) => item.stallId)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    // Ánh xạ stallId -> ownerId (UID người bán) để khớp firestore.rules
    final sellerIds = <String>{};
    for (final stallId in stallIds) {
      try {
        final stallDoc = await _firestore.collection('stalls').doc(stallId).get();
        final ownerId = stallDoc.data()?['ownerId']?.toString();
        if (ownerId != null && ownerId.isNotEmpty) {
          sellerIds.add(ownerId);
        } else {
          sellerIds.add(stallId);
        }
      } catch (_) {
        sellerIds.add(stallId);
      }
    }

    final firstStallName = selectedItems
        .map((e) => e.stallName)
        .where((name) => name.isNotEmpty)
        .firstOrNull;

    final finalTotal =
        (totalAmount + deliveryFee - discountAmount).clamp(0.0, double.infinity);

    final batch = _firestore.batch();
    batch.set(orderRef, {
      'orderId': orderRef.id,
      'buyerId': uid,
      'sellerIds': sellerIds.toList(),
      'stallIds': stallIds,
      'shopName': firstStallName ?? 'Đơn hàng DNGO',
      'status': 'cho_xac_nhan',
      'paymentMethod': paymentMethod,
      'paymentStatus': (paymentMethod == 'chuyen_khoan' || paymentMethod == 'vietqr')
          ? 'cho_thanh_toan'
          : 'chua_thanh_toan',
      'codAmount': paymentMethod == 'tien_mat' ? finalTotal : 0,
      'codCollected': false,
      'pickedUpStallIds': <String>[],
      'timeline': [
        {
          'id': 'evt_placed_${orderRef.id}',
          'kind': 'placed',
          'title': 'Người mua đã đặt đơn',
          'status': 'cho_xac_nhan',
          'actorRole': 'buyer',
          'timestamp': DateTime.now().toIso8601String(),
          'note': '',
        },
      ],
      if (deliveryAddress != null) 'deliveryAddress': deliveryAddress,
      if (recipient != null) 'recipient': recipient,
      if (timeSlotId != null) 'timeSlotId': timeSlotId,
      if (deliveryFee > 0) 'deliveryFee': deliveryFee,
      if (discountAmount > 0) 'discountAmount': discountAmount,
      if (voucherCode != null && voucherCode.isNotEmpty) 'voucherCode': voucherCode,
      if (deliveryLat != null) 'deliveryLat': deliveryLat,
      if (deliveryLng != null) 'deliveryLng': deliveryLng,
      if (distanceKm != null) 'distanceKm': distanceKm,
      if (marketId != null && marketId.isNotEmpty) 'marketId': marketId,
      if (marketName != null && marketName.isNotEmpty) 'marketName': marketName,
      if (deliveryMode != null && deliveryMode.isNotEmpty)
        'deliveryMode': deliveryMode,
      if (paymentMethod == 'vietqr') 'vietQrRef': 'DNGO ${orderRef.id}',
      'totalAmount': finalTotal,
      'items': verifiedItemMaps,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    for (final item in selectedItems) {
      batch.delete(_itemsCollection(uid).doc(item.id));
    }

    await batch.commit();
    return orderRef.id;
  }
}
