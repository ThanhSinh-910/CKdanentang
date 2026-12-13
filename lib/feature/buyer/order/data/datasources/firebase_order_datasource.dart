import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/order_entity.dart';
import '../models/order_model.dart';

class FirebaseOrderDataSource {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  FirebaseOrderDataSource({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  Future<List<OrderSummaryModel>> getOrders({int limit = 20}) async {
    final uid = _auth.currentUser?.uid;
    Query<Map<String, dynamic>> query = _firestore.collection('orders');
    if (uid != null && uid.isNotEmpty) {
      query = query.where('buyerId', isEqualTo: uid);
    }
    final snapshot = await query.limit(limit).get();
    final orders = snapshot.docs.map((doc) {
      final data = doc.data();
      final createdAt = data['createdAt'];
      final orderDate = createdAt is Timestamp
          ? createdAt.toDate()
          : DateTime.tryParse(createdAt?.toString() ?? '') ?? DateTime.now();
      return OrderSummaryModel(
        orderId: doc.id,
        shopName: (data['shopName'] ?? 'Đơn hàng DNGO').toString(),
        totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
        status: (data['status'] ?? 'cho_xac_nhan').toString(),
        orderDate: orderDate,
        paymentStatus: data['paymentStatus']?.toString(),
        paymentMethod: data['paymentMethod']?.toString(),
      );
    }).toList();
    orders.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    return orders;
  }

  Future<OrderDetailEntity> getOrderDetail(String orderId) async {
    final doc = await _firestore.collection('orders').doc(orderId).get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Không tìm thấy đơn hàng $orderId');
    }
    final data = doc.data()!;
    final rawItems = data['items'] as List<dynamic>? ?? const [];
    final items = rawItems.whereType<Map>().map((raw) {
      final m = Map<String, dynamic>.from(raw);
      return OrderItemEntity(
        ingredientId: (m['ingredientId'] ?? m['ma_nguyen_lieu'] ?? '').toString(),
        stallId: (m['stallId'] ?? m['ma_gian_hang'] ?? '').toString(),
        name: (m['ingredientName'] ?? m['ten_nguyen_lieu'] ?? '').toString(),
        quantity: (m['quantity'] ?? m['so_luong'] as num?)?.toDouble() ?? 1,
        price: (m['price'] ?? m['gia_cuoi'] as num?)?.toDouble() ?? 0,
        unit: m['unit']?.toString(),
        imageUrl: m['imageUrl']?.toString(),
      );
    }).toList();

    final rawCreatedAt = data['createdAt'];
    final createdAt = rawCreatedAt is Timestamp
        ? rawCreatedAt.toDate()
        : DateTime.tryParse(rawCreatedAt?.toString() ?? '');
    final status = (data['status'] ?? 'cho_xac_nhan').toString();
    final rawTimeline = data['timeline'] as List<dynamic>? ?? const [];
    final parsedTimeline = rawTimeline
        .whereType<Map>()
        .map((e) => OrderTimelineEventEntity.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    final shipperLoc = data['shipperLocation'] is Map
        ? Map<String, dynamic>.from(data['shipperLocation'] as Map)
        : null;
    final recipient = data['recipient'] is Map
        ? Map<String, dynamic>.from(data['recipient'] as Map)
        : null;
    final resolvedAddress = (data['deliveryAddress'] ?? recipient?['address'])?.toString();

    return OrderDetailEntity(
      orderId: doc.id,
      status: status,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      items: items,
      timeline: OrderTimelineBuilder.normalize(
        parsedTimeline,
        currentStatus: status,
        createdAt: createdAt,
      ),
      shipperId: data['shipperId']?.toString(),
      shipperName: data['shipperName']?.toString(),
      shipperPhone: data['shipperPhone']?.toString(),
      recipientName:
          (data['buyerName'] ?? recipient?['name'])?.toString(),
      recipientPhone:
          (data['buyerPhone'] ?? recipient?['phone'])?.toString(),
      deliveryAddress: resolvedAddress,
      paymentMethod: data['paymentMethod']?.toString(),
      paymentStatus: data['paymentStatus']?.toString(),
      codAmount: (data['codAmount'] as num?)?.toDouble() ?? 0,
      codCollected: data['codCollected'] == true,
      marketId: data['marketId']?.toString(),
      shipperLat: (shipperLoc?['lat'] as num?)?.toDouble(),
      shipperLng: (shipperLoc?['lng'] as num?)?.toDouble(),
      deliveryLat: (data['deliveryLat'] as num?)?.toDouble(),
      deliveryLng: (data['deliveryLng'] as num?)?.toDouble(),
      proofImageUrl: data['proofImageUrl']?.toString(),
      deliveryFee: (data['deliveryFee'] as num?)?.toDouble() ?? 0,
      discountAmount: (data['discountAmount'] as num?)?.toDouble() ?? 0,
      voucherCode: data['voucherCode']?.toString(),
      createdAt: createdAt,
    );
  }

  Future<void> cancelOrder(String orderId) async {
    final nowIso = DateTime.now().toIso8601String();
    await _firestore.collection('orders').doc(orderId).update({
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
  }
}
