import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/shipper_entities.dart';
import '../models/shipper_models.dart';

class FirebaseShipperDataSource {
  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuth? _injectedAuth;

  FirebaseShipperDataSource({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _injectedFirestore = firestore,
        _injectedAuth = auth;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  String get _uid => _auth.currentUser?.uid ?? 'SHIPPER_001';

  Future<List<ShipperOrderModel>> getAvailableOrders({String? marketId}) async {
    final snapshot = await _firestore
        .collection('orders')
        .where('status', whereIn: ['cho_xac_nhan', 'da_xac_nhan'])
        .limit(30)
        .get();
    final orders = snapshot.docs
        .where((doc) {
          final data = doc.data();
          final deliveryMode = (data['deliveryMode'] ?? '').toString();
          final addr = (data['deliveryAddress'] ?? '').toString();
          return deliveryMode != 'market_pickup' &&
              !addr.contains('[Ghé chợ lấy]');
        })
        .map((doc) => ShipperOrderModel.fromJson(doc.data(), id: doc.id))
        .where((o) => o.shipperId == null || o.shipperId!.isEmpty)
        .where((o) =>
            marketId == null || marketId.isEmpty || o.marketId == marketId)
        .toList();
    return orders;
  }

  Future<List<ShipperOrderModel>> getMyActiveOrders() async {
    final uid = _uid;
    final snapshot = await _firestore
        .collection('orders')
        .where('shipperId', isEqualTo: uid)
        .limit(40)
        .get();
    const activeStatuses = {'shipper_da_nhan', 'da_lay_hang', 'dang_giao'};
    return snapshot.docs
        .map((doc) => ShipperOrderModel.fromJson(doc.data(), id: doc.id))
        .where((o) => activeStatuses.contains(o.status))
        .toList();
  }

  Future<List<ShipperOrderModel>> getDeliveryHistory() async {
    final uid = _uid;
    final snapshot = await _firestore
        .collection('orders')
        .where('shipperId', isEqualTo: uid)
        .limit(50)
        .get();
    const doneStatuses = {'da_giao', 'hoan_thanh', 'giao_that_bai'};
    return snapshot.docs
        .map((doc) => ShipperOrderModel.fromJson(doc.data(), id: doc.id))
        .where((o) => doneStatuses.contains(o.status))
        .toList();
  }

  Future<ShipperOrderModel> acceptOrder(String orderId) async {
    final user = _auth.currentUser;
    final uid = user?.uid ?? 'SHIPPER_001';
    final name = user?.displayName ?? 'Shipper DNGO';
    final nowIso = DateTime.now().toIso8601String();

    await _firestore.collection('orders').doc(orderId).update({
      'status': 'shipper_da_nhan',
      'shipperId': uid,
      'shipperName': name,
      'shipperPhone': '0907654321',
      'updatedAt': FieldValue.serverTimestamp(),
      'timeline': FieldValue.arrayUnion([
        {
          'id': 'evt_accept_${DateTime.now().millisecondsSinceEpoch}',
          'kind': 'shipper_accepted',
          'title': 'Shipper đã nhận đơn',
          'status': 'shipper_da_nhan',
          'actorRole': 'shipper',
          'timestamp': nowIso,
          'note': '$name đã tiếp nhận đơn giao hàng',
        },
      ]),
    });

    final updated = await _firestore.collection('orders').doc(orderId).get();
    return ShipperOrderModel.fromJson(updated.data() ?? {}, id: updated.id);
  }

  Future<ShipperOrderModel> markStallPickedUp({
    required String orderId,
    required String stallId,
  }) async {
    final docRef = _firestore.collection('orders').doc(orderId);
    final current = await docRef.get();
    final model = ShipperOrderModel.fromJson(current.data() ?? {}, id: current.id);
    final updatedPicked = <String>{...model.pickedUpStallIds, stallId}.toList();
    final allPicked = model.stallIds.isNotEmpty &&
        model.stallIds.every((id) => updatedPicked.contains(id));
    final nextStatus = allPicked ? 'da_lay_hang' : model.status;
    final nowIso = DateTime.now().toIso8601String();

    await docRef.update({
      'pickedUpStallIds': updatedPicked,
      'status': nextStatus,
      'updatedAt': FieldValue.serverTimestamp(),
      if (allPicked)
        'timeline': FieldValue.arrayUnion([
          {
            'id': 'evt_picked_${DateTime.now().millisecondsSinceEpoch}',
            'kind': 'picked_up',
            'title': 'Shipper đã lấy đủ hàng tại các sạp',
            'status': 'da_lay_hang',
            'actorRole': 'shipper',
            'timestamp': nowIso,
            'note': 'Đã lấy tại ${updatedPicked.length} gian hàng',
          },
        ]),
    });

    final updated = await docRef.get();
    return ShipperOrderModel.fromJson(updated.data() ?? {}, id: updated.id);
  }

  Future<ShipperOrderModel> startShipping(String orderId) async {
    final docRef = _firestore.collection('orders').doc(orderId);
    final nowIso = DateTime.now().toIso8601String();
    await docRef.update({
      'status': 'dang_giao',
      'updatedAt': FieldValue.serverTimestamp(),
      'timeline': FieldValue.arrayUnion([
        {
          'id': 'evt_shipping_${DateTime.now().millisecondsSinceEpoch}',
          'kind': 'shipping',
          'title': 'Shipper đang trên đường giao hàng',
          'status': 'dang_giao',
          'actorRole': 'shipper',
          'timestamp': nowIso,
          'note': '',
        },
      ]),
    });
    final updated = await docRef.get();
    return ShipperOrderModel.fromJson(updated.data() ?? {}, id: updated.id);
  }

  Future<void> updateShipperLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) async {
    await _firestore.collection('orders').doc(orderId).update({
      'shipperLocation': {
        'lat': lat,
        'lng': lng,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<ShipperOrderModel> completeDelivery({
    required String orderId,
    required bool codCollected,
    String note = '',
    String? proofImageUrl,
  }) async {
    final docRef = _firestore.collection('orders').doc(orderId);
    final nowIso = DateTime.now().toIso8601String();
    await docRef.update({
      'status': 'da_giao',
      'codCollected': codCollected,
      if (codCollected) 'paymentStatus': 'da_thanh_toan',
      'deliveryNote': note,
      if (proofImageUrl != null && proofImageUrl.isNotEmpty)
        'proofImageUrl': proofImageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
      'timeline': FieldValue.arrayUnion([
        {
          'id': 'evt_delivered_${DateTime.now().millisecondsSinceEpoch}',
          'kind': 'delivered',
          'title': 'Đã giao hàng thành công',
          'status': 'da_giao',
          'actorRole': 'shipper',
          'timestamp': nowIso,
          'note': note.isNotEmpty
              ? note
              : (codCollected ? 'Đã thu tiền mặt COD' : 'Hoàn tất giao hàng'),
        },
      ]),
    });
    final updated = await docRef.get();
    return ShipperOrderModel.fromJson(updated.data() ?? {}, id: updated.id);
  }

  Future<ShipperOrderModel> reportDeliveryIssue({
    required String orderId,
    required String reason,
  }) async {
    final docRef = _firestore.collection('orders').doc(orderId);
    final nowIso = DateTime.now().toIso8601String();
    await docRef.update({
      'status': 'giao_that_bai',
      'deliveryNote': reason,
      'updatedAt': FieldValue.serverTimestamp(),
      'timeline': FieldValue.arrayUnion([
        {
          'id': 'evt_failed_${DateTime.now().millisecondsSinceEpoch}',
          'kind': 'delivery_failed',
          'title': 'Giao hàng gặp sự cố',
          'status': 'giao_that_bai',
          'actorRole': 'shipper',
          'timestamp': nowIso,
          'note': reason,
        },
      ]),
    });
    final updated = await docRef.get();
    return ShipperOrderModel.fromJson(updated.data() ?? {}, id: updated.id);
  }

  Future<List<CodSettlementEntity>> getSettlements() async {
    final uid = _uid;
    final snapshot = await _firestore
        .collection('cod_settlements')
        .where('shipperId', isEqualTo: uid)
        .limit(30)
        .get();
    return snapshot.docs
        .map((d) => CodSettlementModel.fromJson(d.data(), id: d.id))
        .toList();
  }

  Future<CodSettlementEntity> submitCodSettlement({
    required double amount,
    required List<String> orderIds,
    String note = '',
  }) async {
    final uid = _uid;
    final ref = _firestore.collection('cod_settlements').doc();
    final batch = _firestore.batch();
    batch.set(ref, {
      'id': ref.id,
      'shipperId': uid,
      'amount': amount,
      'orderIds': orderIds,
      'note': note,
      'status': 'da_doi_soat',
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final orderId in orderIds) {
      batch.update(_firestore.collection('orders').doc(orderId), {
        'codSettled': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return CodSettlementEntity(
      id: ref.id,
      shipperId: uid,
      amount: amount,
      orderIds: orderIds,
      note: note,
      status: 'da_doi_soat',
      createdAt: DateTime.now(),
    );
  }
}
