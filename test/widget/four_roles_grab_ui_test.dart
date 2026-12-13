import 'package:dngo/core/models/market_info_model.dart';
import 'package:dngo/core/models/seller_list_model.dart';
import 'package:dngo/core/services/market_manager_service.dart';
import 'package:dngo/feature/admin/home/presentation/cubit/admin_home_cubit.dart';
import 'package:dngo/feature/admin/home/presentation/screen/admin_home_screen.dart';
import 'package:dngo/feature/seller/order/presentation/cubit/order_state.dart';
import 'package:dngo/feature/shipper/domain/entities/shipper_entities.dart';
import 'package:dngo/feature/shipper/domain/repositories/shipper_repository.dart';
import 'package:dngo/feature/shipper/domain/usecases/shipper_usecases.dart';
import 'package:dngo/feature/shipper/presentation/cubit/shipper_cubit.dart';
import 'package:dngo/feature/shipper/presentation/screen/shipper_main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockMarketManagerService extends Mock implements MarketManagerService {}

class _FakeShipperRepo implements ShipperRepository {
  @override
  Future<List<ShipperOrderEntity>> getAvailableOrders({String? marketId}) async =>
      const [
        ShipperOrderEntity(
          orderId: 'DH-GRAB-01',
          marketId: 'C01',
          marketName: 'Chợ Bến Thành',
          buyerName: 'Lê Thị Khách',
          buyerPhone: '0909123456',
          deliveryAddress: '15 Lê Lợi, Quận 1',
          status: 'da_xac_nhan',
          totalAmount: 240000,
          isCod: true,
          stallIds: ['GH01'],
        ),
      ];

  @override
  Future<List<ShipperOrderEntity>> getMyActiveOrders() async => const [];

  @override
  Future<List<ShipperOrderEntity>> getDeliveryHistory() async => const [];

  @override
  Future<ShipperOrderEntity> acceptOrder(String orderId) async =>
      throw UnimplementedError();

  @override
  Future<ShipperOrderEntity> completeDelivery({
    required String orderId,
    required bool codCollected,
    String note = '',
    String? proofImageUrl,
  }) async =>
      throw UnimplementedError();

  @override
  Future<ShipperWalletSummaryEntity> getWalletSummary() async =>
      const ShipperWalletSummaryEntity(
        deliveredCount: 5,
        totalEarnings: 75000,
        pendingCodAmount: 150000,
        settledCodAmount: 300000,
      );

  @override
  Future<ShipperOrderEntity> markStallPickedUp({
    required String orderId,
    required String stallId,
  }) async =>
      throw UnimplementedError();

  @override
  Future<ShipperOrderEntity> reportDeliveryIssue({
    required String orderId,
    required String reason,
  }) async =>
      throw UnimplementedError();

  @override
  Future<ShipperOrderEntity> startShipping(String orderId) async =>
      throw UnimplementedError();

  @override
  Future<CodSettlementEntity> submitCodSettlement({
    required double amount,
    required List<String> orderIds,
    String note = '',
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> updateShipperLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) async {}
}

void main() {
  group('4 Roles Grab-grade UI & Functionality', () {
    test('SellerOrderState lọc tìm kiếm theo mã/khách/món, thanh toán và sắp xếp',
        () {
      const o1 = SellerOrder(
        id: '1',
        orderId: 'DH-001',
        customerName: 'Nguyễn An',
        customerPhone: '0901111111',
        customerAddress: 'Q1',
        orderTime: '5 phút trước',
        products: [
          OrderProduct(
            maNguyenLieu: 'NL1',
            name: 'Thịt bò Úc',
            quantity: 1,
            price: 150000,
            total: 150000,
          ),
        ],
        amount: 150000,
        status: OrderStatus.pending,
        paymentMethod: 'COD',
        isPaid: false,
      );
      const o2 = SellerOrder(
        id: '2',
        orderId: 'DH-002',
        customerName: 'Trần Bình',
        customerPhone: '0902222222',
        customerAddress: 'Q3',
        orderTime: '2 phút trước',
        products: [
          OrderProduct(
            maNguyenLieu: 'NL2',
            name: 'Tôm sú tươi',
            quantity: 2,
            price: 180000,
            total: 360000,
          ),
        ],
        amount: 360000,
        status: OrderStatus.pending,
        paymentMethod: 'VietQR',
        isPaid: true,
      );

      const base = SellerOrderState(
        orders: [o1, o2],
        selectedTab: OrderStatus.pending,
      );

      expect(base.filteredOrders.length, 2);

      // Tìm theo tên sản phẩm
      expect(
        base.copyWith(searchQuery: 'tôm sú').filteredOrders.single.orderId,
        'DH-002',
      );
      // Lọc đã thanh toán
      expect(
        base.copyWith(paymentFilter: 'paid').filteredOrders.single.orderId,
        'DH-002',
      );
      // Lọc chưa thu COD
      expect(
        base.copyWith(paymentFilter: 'unpaid').filteredOrders.single.orderId,
        'DH-001',
      );
      // Sắp xếp giá trị cao nhất trước
      final sorted = base.copyWith(sortByHighValue: true).filteredOrders;
      expect(sorted.first.orderId, 'DH-002');
      expect(sorted.last.orderId, 'DH-001');
    });

    testWidgets(
        'ShipperMainScreen hiển thị banner hiệu suất & chuyển Trực tuyến / Nghỉ ca',
        (tester) async {
      final repo = _FakeShipperRepo();
      final cubit = ShipperCubit(
        getAvailableOrders: GetAvailableShipperOrdersUseCase(repo),
        getActiveOrders: GetMyActiveShipperOrdersUseCase(repo),
        getHistory: GetShipperHistoryUseCase(repo),
        acceptOrder: AcceptShipperOrderUseCase(repo),
        markStallPickedUp: MarkStallPickedUpUseCase(repo),
        startShipping: StartShippingUseCase(repo),
        completeDelivery: CompleteDeliveryUseCase(repo),
        reportIssue: ReportDeliveryIssueUseCase(repo),
        getWallet: GetShipperWalletUseCase(repo),
        submitSettlement: SubmitCodSettlementUseCase(repo),
      );

      await tester.pumpWidget(
        MaterialApp(home: ShipperMainScreen(cubit: cubit)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trực tuyến'), findsOneWidget);
      expect(find.text('5 đơn'), findsOneWidget);
      expect(find.text('DH-GRAB-01'), findsOneWidget);

      await tester.tap(find.text('Trực tuyến'));
      await tester.pumpAndSettle();

      expect(find.text('Nghỉ ca'), findsOneWidget);
      expect(find.text('Bạn đang ở chế độ Nghỉ ca'), findsOneWidget);
      expect(find.text('DH-GRAB-01'), findsNothing);
    });

    testWidgets('AdminHomeView hiển thị 4 thẻ KPI GrabOps và 4 module điều hành nhanh',
        (tester) async {
      final mockMarket = _MockMarketManagerService();
      when(() => mockMarket.getMarketInfo()).thenAnswer(
        (_) async => MarketInfoResponse(
          success: true,
          data: MarketInfoModel(
            maCho: 'C01',
            tenCho: 'Chợ Bến Thành',
            maKhuVuc: 'KV01',
            khuVuc: 'Quận 1',
            diaChi: 'Q1, TP.HCM',
            hinhAnh: '',
            gridCellWidth: 100,
            gridCellHeight: 100,
            gridColumns: 10,
            gridRows: 10,
          ),
        ),
      );
      when(() => mockMarket.getSellers(
            page: any(named: 'page'),
            limit: any(named: 'limit'),
          )).thenAnswer(
        (_) async => SellerListResponse(
          success: true,
          sellers: [
            SellerInfo(
              maNguoiDung: 'S1',
              tenNguoiDung: 'Cô Ba',
              tinhTrang: false,
            ),
          ],
          pagination:
              SellerPagination(page: 1, limit: 100, total: 1, totalPages: 1),
        ),
      );

      final cubit = AdminHomeCubit(service: mockMarket);
      await cubit.loadData();
      cubit.emit(cubit.state.copyWith(pendingApprovals: 3, openDisputes: 2));

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AdminHomeCubit>.value(
            value: cubit,
            child: const AdminHomeView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trung tâm Điều hành Chợ'), findsOneWidget);
      expect(find.text('Chờ duyệt đối tác'), findsOneWidget);
      expect(find.text('Khiếu nại đang mở'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Sơ đồ chợ'), findsOneWidget);
      expect(find.text('Thu thuế & CSV'), findsOneWidget);

      await cubit.close();
    });
  });
}
