import 'dart:async';
import 'package:dngo/core/offline/connectivity_service.dart';
import 'package:dngo/core/offline/local_database_service.dart';
import 'package:dngo/feature/shipper/data/models/shipper_models.dart';
import 'package:dngo/feature/shipper/data/repositories/shipper_repository_impl.dart';
import 'package:dngo/feature/shipper/domain/usecases/shipper_usecases.dart';
import 'package:dngo/feature/shipper/presentation/cubit/shipper_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeConnectivity implements ConnectivityService {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  @override
  bool get currentOnline => true;
  @override
  Future<bool> get isOnline async => true;
  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;
  @override
  Future<void> dispose() => _controller.close();
}

void main() {
  late LocalDatabaseService localDb;
  late ShipperRepositoryImpl repository;
  late ShipperCubit cubit;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    localDb = LocalDatabaseService(
      databaseFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await localDb.database;
    repository = ShipperRepositoryImpl(
      firebaseDataSource: null,
      localDb: localDb,
      connectivityService: _FakeConnectivity(),
      isFirebaseReady: () => false,
    );
    cubit = ShipperCubit(
      getAvailableOrders: GetAvailableShipperOrdersUseCase(repository),
      getActiveOrders: GetMyActiveShipperOrdersUseCase(repository),
      getHistory: GetShipperHistoryUseCase(repository),
      acceptOrder: AcceptShipperOrderUseCase(repository),
      markStallPickedUp: MarkStallPickedUpUseCase(repository),
      startShipping: StartShippingUseCase(repository),
      completeDelivery: CompleteDeliveryUseCase(repository),
      reportIssue: ReportDeliveryIssueUseCase(repository),
      getWallet: GetShipperWalletUseCase(repository),
      submitSettlement: SubmitCodSettlementUseCase(repository),
    );
  });

  tearDown(() async {
    await cubit.close();
    await localDb.close();
  });

  test('Shipper hoàn thành trọn vẹn vòng đời nhận đơn -> lấy sạp -> giao -> thu COD -> đối soát',
      () async {
    await cubit.loadDashboard();
    expect(cubit.state.availableOrders.length, 2);
    expect(cubit.state.activeOrders, isEmpty);
    expect(cubit.state.walletSummary?.pendingCodAmount, 195000);

    // 1. Nhận đơn DH-SHIP-101 (có 2 sạp GH01, GH02)
    await cubit.acceptOrder('DH-SHIP-101');
    expect(cubit.state.selectedTab, 1);
    expect(cubit.state.activeOrders.length, 1);
    expect(cubit.state.activeOrders.first.allStallsPickedUp, isFalse);

    // 2. Lấy hàng ở 2 sạp -> tự chuyển trạng thái da_lay_hang
    await cubit.markStallPickedUp('DH-SHIP-101', 'GH01');
    expect(cubit.state.activeOrders.first.allStallsPickedUp, isFalse);
    await cubit.markStallPickedUp('DH-SHIP-101', 'GH02');
    expect(cubit.state.activeOrders.first.allStallsPickedUp, isTrue);
    expect(cubit.state.activeOrders.first.status, 'da_lay_hang');

    // 3. Bắt đầu giao -> Hoàn tất thu COD
    await cubit.startShipping('DH-SHIP-101');
    expect(cubit.state.activeOrders.first.status, 'dang_giao');

    await cubit.completeDelivery(
      orderId: 'DH-SHIP-101',
      codCollected: true,
      note: 'Đã giao tận tay',
    );
    expect(cubit.state.activeOrders, isEmpty);
    expect(cubit.state.walletSummary?.deliveredCount, 2);
    expect(cubit.state.walletSummary?.pendingCodAmount, 195000 + 285000);

    // 4. Đối soát COD
    await cubit.submitCodSettlement(note: 'Nộp cuối ngày');
    expect(cubit.state.walletSummary?.pendingCodAmount, 0);
    expect(cubit.state.walletSummary?.settledCodAmount, 480000);
    expect(cubit.state.walletSummary?.settlements.length, 1);
  });

  test('Shipper báo cáo sự cố giao hàng chuyển đơn sang lịch sử giao_that_bai',
      () async {
    await cubit.loadDashboard();
    await cubit.acceptOrder('DH-SHIP-102');
    await cubit.reportIssue(orderId: 'DH-SHIP-102', reason: 'Khách không nghe máy');

    expect(cubit.state.activeOrders, isEmpty);
    expect(
      cubit.state.historyOrders.any(
        (o) => o.orderId == 'DH-SHIP-102' && o.status == 'giao_that_bai',
      ),
      isTrue,
    );
  });

  test('Shipper loại bỏ đơn Ghé chợ lấy khỏi danh sách đơn chờ nhận',
      () async {
    await localDb.putCache(
      key: 'shipper_available_orders',
      collection: 'shipper_orders',
      payload: {
        'items': [
          ShipperOrderModel(
            orderId: 'DH-PICKUP-01',
            marketId: 'C01',
            marketName: 'Chợ Bến Thành',
            buyerName: 'Khách A',
            buyerPhone: '0900000001',
            deliveryAddress: '[Ghé chợ lấy] Chợ Bến Thành — Cổng chính',
            status: 'da_xac_nhan',
            totalAmount: 95000,
            isCod: true,
          ).toJson(),
          ShipperOrderModel(
            orderId: 'DH-DELIVER-01',
            marketId: 'C01',
            marketName: 'Chợ Bến Thành',
            buyerName: 'Khách B',
            buyerPhone: '0900000002',
            deliveryAddress: '123 Hai Bà Trưng, Q.1',
            status: 'da_xac_nhan',
            totalAmount: 150000,
            isCod: true,
          ).toJson(),
        ],
      },
    );

    final available = await repository.getAvailableOrders();
    expect(available.map((o) => o.orderId), ['DH-DELIVER-01']);
  });
}
