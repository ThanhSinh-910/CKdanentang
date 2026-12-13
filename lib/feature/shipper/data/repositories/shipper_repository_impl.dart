import '../../../../core/config/firebase_bootstrap.dart';
import '../../../../core/offline/connectivity_service.dart';
import '../../../../core/offline/local_database_service.dart';
import '../../../buyer/order/domain/entities/order_entity.dart';
import '../../domain/entities/shipper_entities.dart';
import '../../domain/repositories/shipper_repository.dart';
import '../datasources/firebase_shipper_datasource.dart';
import '../models/shipper_models.dart';

class ShipperRepositoryImpl implements ShipperRepository {
  static const String _cacheAvailableKey = 'shipper_available_orders';
  static const String _cacheActiveKey = 'shipper_active_orders';
  static const String _cacheHistoryKey = 'shipper_history_orders';
  static const String _cacheSettlementsKey = 'shipper_cod_settlements';

  final FirebaseShipperDataSource? _firebaseDataSource;
  final LocalDatabaseService _localDb;
  final ConnectivityService _connectivityService;
  final bool Function()? _isFirebaseReady;

  ShipperRepositoryImpl({
    FirebaseShipperDataSource? firebaseDataSource,
    required LocalDatabaseService localDb,
    required ConnectivityService connectivityService,
    bool Function()? isFirebaseReady,
  })  : _firebaseDataSource = firebaseDataSource,
        _localDb = localDb,
        _connectivityService = connectivityService,
        _isFirebaseReady = isFirebaseReady;

  bool get _useFirebase =>
      (_isFirebaseReady?.call() ?? FirebaseBootstrap.isInitialized) &&
      _firebaseDataSource != null;

  @override
  Future<List<ShipperOrderEntity>> getAvailableOrders({String? marketId}) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        final remote = await _firebaseDataSource!.getAvailableOrders(
          marketId: marketId,
        );
        await _saveOrderList(_cacheAvailableKey, remote);
        return remote;
      } catch (_) {}
    }

    final cached = await _readOrderList(_cacheAvailableKey);
    if (cached != null) {
      return _filterByMarket(cached, marketId);
    }

    final seeded = _defaultDemoAvailableOrders();
    await _saveOrderList(_cacheAvailableKey, seeded);
    return _filterByMarket(seeded, marketId);
  }

  @override
  Future<List<ShipperOrderEntity>> getMyActiveOrders() async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        final remote = await _firebaseDataSource!.getMyActiveOrders();
        await _saveOrderList(_cacheActiveKey, remote);
        return remote;
      } catch (_) {}
    }
    final cached = await _readOrderList(_cacheActiveKey);
    if (cached != null) return cached;
    final seeded = _defaultDemoActiveOrders();
    await _saveOrderList(_cacheActiveKey, seeded);
    return seeded;
  }

  @override
  Future<List<ShipperOrderEntity>> getDeliveryHistory() async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        final remote = await _firebaseDataSource!.getDeliveryHistory();
        await _saveOrderList(_cacheHistoryKey, remote);
        return remote;
      } catch (_) {}
    }
    final cached = await _readOrderList(_cacheHistoryKey);
    if (cached != null) return cached;
    final seeded = _defaultDemoHistoryOrders();
    await _saveOrderList(_cacheHistoryKey, seeded);
    return seeded;
  }

  @override
  Future<ShipperOrderEntity> acceptOrder(String orderId) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        return await _firebaseDataSource!.acceptOrder(orderId);
      } catch (_) {}
    }

    final available = await getAvailableOrders();
    final target = available.where((o) => o.orderId == orderId).firstOrNull;
    if (target == null) {
      throw Exception('Không tìm thấy đơn hàng $orderId');
    }

    final updated = target.copyWith(
      status: 'shipper_da_nhan',
      shipperId: 'SHIPPER_001',
      timeline: [
        ...target.timeline,
        OrderTimelineEventEntity(
          id: 'evt_accept_${DateTime.now().millisecondsSinceEpoch}',
          kind: 'shipper_accepted',
          title: 'Shipper đã nhận đơn',
          status: 'shipper_da_nhan',
          actorRole: 'shipper',
          timestamp: DateTime.now(),
        ),
      ],
    );

    final nextAvailable =
        available.where((o) => o.orderId != orderId).toList();
    final active = await getMyActiveOrders();
    await _saveOrderList(_cacheAvailableKey, nextAvailable);
    await _saveOrderList(_cacheActiveKey, [updated, ...active]);
    return updated;
  }

  @override
  Future<ShipperOrderEntity> markStallPickedUp({
    required String orderId,
    required String stallId,
  }) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        return await _firebaseDataSource!.markStallPickedUp(
          orderId: orderId,
          stallId: stallId,
        );
      } catch (_) {}
    }

    final active = await getMyActiveOrders();
    final idx = active.indexWhere((o) => o.orderId == orderId);
    if (idx < 0) throw Exception('Không tìm thấy đơn đang giao $orderId');

    final current = active[idx];
    final nextPicked = <String>{...current.pickedUpStallIds, stallId}.toList();
    final allPicked = current.stallIds.isNotEmpty &&
        current.stallIds.every((id) => nextPicked.contains(id));
    final nextStatus = allPicked ? 'da_lay_hang' : current.status;
    final nextTimeline = allPicked
        ? [
            ...current.timeline,
            OrderTimelineEventEntity(
              id: 'evt_picked_${DateTime.now().millisecondsSinceEpoch}',
              kind: 'picked_up',
              title: 'Shipper đã lấy đủ hàng tại các sạp',
              status: 'da_lay_hang',
              actorRole: 'shipper',
              timestamp: DateTime.now(),
            ),
          ]
        : current.timeline;

    final updated = current.copyWith(
      pickedUpStallIds: nextPicked,
      status: nextStatus,
      timeline: nextTimeline,
    );
    final nextList = [...active]..[idx] = updated;
    await _saveOrderList(_cacheActiveKey, nextList);
    return updated;
  }

  @override
  Future<ShipperOrderEntity> startShipping(String orderId) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        return await _firebaseDataSource!.startShipping(orderId);
      } catch (_) {}
    }

    final active = await getMyActiveOrders();
    final idx = active.indexWhere((o) => o.orderId == orderId);
    if (idx < 0) throw Exception('Không tìm thấy đơn $orderId');

    final current = active[idx];
    final updated = current.copyWith(
      status: 'dang_giao',
      timeline: [
        ...current.timeline,
        OrderTimelineEventEntity(
          id: 'evt_ship_${DateTime.now().millisecondsSinceEpoch}',
          kind: 'shipping',
          title: 'Đang giao hàng tới khách',
          status: 'dang_giao',
          actorRole: 'shipper',
          timestamp: DateTime.now(),
        ),
      ],
    );
    final nextList = [...active]..[idx] = updated;
    await _saveOrderList(_cacheActiveKey, nextList);
    return updated;
  }

  @override
  Future<void> updateShipperLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        await _firebaseDataSource!.updateShipperLocation(
          orderId: orderId,
          lat: lat,
          lng: lng,
        );
      } catch (_) {}
    }

    final active = await getMyActiveOrders();
    final idx = active.indexWhere((o) => o.orderId == orderId);
    if (idx >= 0) {
      final updated = active[idx].copyWith(shipperLat: lat, shipperLng: lng);
      final next = [...active]..[idx] = updated;
      await _saveOrderList(_cacheActiveKey, next);
    }
  }

  @override
  Future<ShipperOrderEntity> completeDelivery({
    required String orderId,
    required bool codCollected,
    String note = '',
    String? proofImageUrl,
  }) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        return await _firebaseDataSource!.completeDelivery(
          orderId: orderId,
          codCollected: codCollected,
          note: note,
          proofImageUrl: proofImageUrl,
        );
      } catch (_) {}
    }

    final active = await getMyActiveOrders();
    final current = active.where((o) => o.orderId == orderId).firstOrNull;
    if (current == null) throw Exception('Không tìm thấy đơn $orderId');

    final updated = current.copyWith(
      status: 'da_giao',
      codCollected: codCollected,
      deliveryNote: note,
      proofImageUrl: proofImageUrl,
      timeline: [
        ...current.timeline,
        OrderTimelineEventEntity(
          id: 'evt_done_${DateTime.now().millisecondsSinceEpoch}',
          kind: 'delivered',
          title: 'Đã giao hàng thành công',
          status: 'da_giao',
          actorRole: 'shipper',
          timestamp: DateTime.now(),
          note: note,
        ),
      ],
    );

    final nextActive = active.where((o) => o.orderId != orderId).toList();
    final history = await getDeliveryHistory();
    await _saveOrderList(_cacheActiveKey, nextActive);
    await _saveOrderList(_cacheHistoryKey, [updated, ...history]);
    return updated;
  }

  @override
  Future<ShipperOrderEntity> reportDeliveryIssue({
    required String orderId,
    required String reason,
  }) async {
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        return await _firebaseDataSource!.reportDeliveryIssue(
          orderId: orderId,
          reason: reason,
        );
      } catch (_) {}
    }

    final active = await getMyActiveOrders();
    final current = active.where((o) => o.orderId == orderId).firstOrNull;
    if (current == null) throw Exception('Không tìm thấy đơn $orderId');

    final updated = current.copyWith(
      status: 'giao_that_bai',
      deliveryNote: reason,
      timeline: [
        ...current.timeline,
        OrderTimelineEventEntity(
          id: 'evt_fail_${DateTime.now().millisecondsSinceEpoch}',
          kind: 'delivery_failed',
          title: 'Giao hàng gặp sự cố',
          status: 'giao_that_bai',
          actorRole: 'shipper',
          timestamp: DateTime.now(),
          note: reason,
        ),
      ],
    );

    final nextActive = active.where((o) => o.orderId != orderId).toList();
    final history = await getDeliveryHistory();
    await _saveOrderList(_cacheActiveKey, nextActive);
    await _saveOrderList(_cacheHistoryKey, [updated, ...history]);
    return updated;
  }

  @override
  Future<ShipperWalletSummaryEntity> getWalletSummary() async {
    final history = await getDeliveryHistory();
    final delivered =
        history.where((o) => o.status == 'da_giao' || o.status == 'hoan_thanh');
    final totalEarnings =
        delivered.fold<double>(0, (sum, o) => sum + o.deliveryFee);

    final pendingCodOrders = delivered
        .where((o) => o.isCod && o.codCollected && !o.codSettled)
        .toList();
    final pendingCodAmount =
        pendingCodOrders.fold<double>(0, (sum, o) => sum + o.totalAmount);

    final settledCodAmount = delivered
        .where((o) => o.isCod && o.codCollected && o.codSettled)
        .fold<double>(0, (sum, o) => sum + o.totalAmount);

    List<CodSettlementEntity> settlements = await _readSettlements();
    final online = await _connectivityService.isOnline;
    if (_useFirebase && online) {
      try {
        settlements = await _firebaseDataSource!.getSettlements();
        await _saveSettlements(settlements);
      } catch (_) {}
    }

    return ShipperWalletSummaryEntity(
      deliveredCount: delivered.length,
      totalEarnings: totalEarnings,
      pendingCodAmount: pendingCodAmount,
      settledCodAmount: settledCodAmount,
      pendingCodOrderIds: pendingCodOrders.map((e) => e.orderId).toList(),
      settlements: settlements,
    );
  }

  @override
  Future<CodSettlementEntity> submitCodSettlement({
    required double amount,
    required List<String> orderIds,
    String note = '',
  }) async {
    final online = await _connectivityService.isOnline;
    CodSettlementEntity created;
    if (_useFirebase && online) {
      created = await _firebaseDataSource!.submitCodSettlement(
        amount: amount,
        orderIds: orderIds,
        note: note,
      );
    } else {
      created = CodSettlementEntity(
        id: 'STL-${DateTime.now().millisecondsSinceEpoch}',
        shipperId: 'SHIPPER_001',
        amount: amount,
        orderIds: orderIds,
        note: note,
        status: 'da_doi_soat',
        createdAt: DateTime.now(),
      );
    }

    final history = await getDeliveryHistory();
    final updatedHistory = history
        .map((o) => orderIds.contains(o.orderId)
            ? o.copyWith(codSettled: true)
            : o)
        .toList();
    await _saveOrderList(_cacheHistoryKey, updatedHistory);

    final existing = await _readSettlements();
    await _saveSettlements([created, ...existing]);
    return created;
  }

  List<ShipperOrderEntity> _filterByMarket(
    List<ShipperOrderEntity> orders,
    String? marketId,
  ) {
    final deliveryOrders = orders
        .where((o) => !o.deliveryAddress.contains('[Ghé chợ lấy]'))
        .toList();
    if (marketId == null || marketId.isEmpty || marketId == 'ALL') {
      return deliveryOrders;
    }
    return deliveryOrders.where((o) => o.marketId == marketId).toList();
  }

  Future<void> _saveOrderList(
    String key,
    List<ShipperOrderEntity> orders,
  ) async {
    await _localDb.putCache(
      key: key,
      collection: 'shipper_orders',
      payload: {
        'items': orders
            .map((e) => ShipperOrderModel.fromEntity(e).toJson())
            .toList(),
      },
    );
  }

  Future<List<ShipperOrderEntity>?> _readOrderList(String key) async {
    final raw = await _localDb.getCache(key);
    final items = raw?['items'];
    if (items is! List) return null;
    return items
        .whereType<Map>()
        .map((m) => ShipperOrderModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> _saveSettlements(List<CodSettlementEntity> list) async {
    await _localDb.putCache(
      key: _cacheSettlementsKey,
      collection: 'shipper_settlements',
      payload: {
        'items': list
            .map((e) => CodSettlementModel(
                  id: e.id,
                  shipperId: e.shipperId,
                  amount: e.amount,
                  orderIds: e.orderIds,
                  note: e.note,
                  status: e.status,
                  createdAt: e.createdAt,
                ).toJson())
            .toList(),
      },
    );
  }

  Future<List<CodSettlementEntity>> _readSettlements() async {
    final raw = await _localDb.getCache(_cacheSettlementsKey);
    final items = raw?['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map((m) => CodSettlementModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  List<ShipperOrderEntity> _defaultDemoAvailableOrders() {
    final now = DateTime.now();
    return [
      ShipperOrderModel(
        orderId: 'DH-SHIP-101',
        marketId: 'C01',
        marketName: 'Chợ Bến Thành',
        buyerName: 'Nguyễn Văn Người Mua',
        buyerPhone: '0912345678',
        deliveryAddress: '123 Hai Bà Trưng, Quận 1, TP.HCM',
        status: 'da_xac_nhan',
        totalAmount: 285000,
        deliveryFee: 18000,
        isCod: true,
        stallIds: const ['GH01', 'GH02'],
        pickedUpStallIds: const [],
        createdAt: now.subtract(const Duration(minutes: 25)),
        items: const [
          ShipperOrderItemModel(
            ingredientId: 'NL01',
            stallId: 'GH01',
            stallName: 'Sạp Thịt Cô Ba',
            name: 'Thịt ba chỉ bò Úc',
            quantity: 1,
            price: 220000,
            unit: 'Kg',
          ),
          ShipperOrderItemModel(
            ingredientId: 'NL04',
            stallId: 'GH02',
            stallName: 'Vựa Rau Sạch Chú Bảy',
            name: 'Cà chua bi Đà Lạt',
            quantity: 1,
            price: 35000,
            unit: 'Kg',
          ),
        ],
        timeline: [
          OrderTimelineEventEntity(
            id: 'e1',
            kind: 'placed',
            title: 'Người mua đã đặt đơn',
            status: 'cho_xac_nhan',
            actorRole: 'buyer',
            timestamp: now.subtract(const Duration(minutes: 25)),
          ),
          OrderTimelineEventEntity(
            id: 'e2',
            kind: 'confirmed',
            title: 'Tiểu thương đã xác nhận chuẩn bị hàng',
            status: 'da_xac_nhan',
            actorRole: 'seller',
            timestamp: now.subtract(const Duration(minutes: 15)),
          ),
        ],
      ),
      ShipperOrderModel(
        orderId: 'DH-SHIP-102',
        marketId: 'DN01',
        marketName: 'Chợ Hàn',
        buyerName: 'Lê Thị Minh Châu',
        buyerPhone: '0935112233',
        deliveryAddress: '45 Trần Phú, Hải Châu, Đà Nẵng',
        status: 'da_xac_nhan',
        totalAmount: 237500,
        deliveryFee: 15000,
        isCod: false,
        stallIds: const ['GH03'],
        pickedUpStallIds: const [],
        createdAt: now.subtract(const Duration(minutes: 12)),
        items: const [
          ShipperOrderItemModel(
            ingredientId: 'NL05',
            stallId: 'GH03',
            stallName: 'Hải Sản Tươi Sống Đại Dương',
            name: 'Tôm sú sống tự nhiên',
            quantity: 1,
            price: 237500,
            unit: 'Kg',
          ),
        ],
      ),
    ];
  }

  List<ShipperOrderEntity> _defaultDemoActiveOrders() => const [];

  List<ShipperOrderEntity> _defaultDemoHistoryOrders() {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return [
      ShipperOrderModel(
        orderId: 'DH-SHIP-099',
        marketId: 'C01',
        marketName: 'Chợ Bến Thành',
        buyerName: 'Phạm Hoàng Nam',
        buyerPhone: '0908111222',
        deliveryAddress: '88 Nguyễn Huệ, Quận 1, TP.HCM',
        status: 'da_giao',
        totalAmount: 195000,
        deliveryFee: 15000,
        isCod: true,
        codCollected: true,
        codSettled: false,
        shipperId: 'SHIPPER_001',
        stallIds: const ['GH01'],
        pickedUpStallIds: const ['GH01'],
        createdAt: yesterday,
        items: const [
          ShipperOrderItemModel(
            ingredientId: 'NL02',
            stallId: 'GH01',
            stallName: 'Sạp Thịt Cô Ba',
            name: 'Thịt heo ba rọi rút sườn',
            quantity: 1,
            price: 133000,
            unit: 'Kg',
          ),
        ],
      ),
    ];
  }
}
