import 'package:dngo/core/models/seller_order_model.dart';
import 'package:dngo/core/services/revenue_service.dart';
import 'package:dngo/core/services/seller_order_service.dart';
import 'package:dngo/feature/seller/ingredient/presentation/cubit/ingredient_state.dart';
import 'package:dngo/feature/seller/order/presentation/cubit/order_cubit.dart';
import 'package:dngo/feature/seller/revenue/presentation/cubit/revenue_cubit.dart';
import 'package:dngo/feature/seller/revenue/presentation/cubit/revenue_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRevenueService extends Mock implements RevenueService {}

class MockSellerOrderService extends Mock implements SellerOrderService {}

void main() {
  group('Seller Cubits', () {
    late MockRevenueService mockRevenueService;
    late MockSellerOrderService mockOrderService;

    setUp(() {
      mockRevenueService = MockRevenueService();
      mockOrderService = MockSellerOrderService();
    });

    test('SellerRevenueCubit loads revenue, toggles chart, and handles settlement',
        () async {
      when(() => mockRevenueService.getRevenue(
            fromDate: any(named: 'fromDate'),
            toDate: any(named: 'toDate'),
          )).thenAnswer((_) async => {
            'tong_doanh_thu': 350000,
            'chi_tiet': [
              {'ngay': '2026-12-08', 'doanh_thu': 350000},
            ],
            'phan_tram_thay_doi': 12.5,
          });
      when(() => mockOrderService.getOrders(
            page: any(named: 'page'),
            limit: any(named: 'limit'),
            maGianHang: any(named: 'maGianHang'),
            status: any(named: 'status'),
          )).thenAnswer((_) async => SellerOrdersResponse(
            success: true,
            items: [
              SellerOrderModel(
                maDonHang: 'DH100',
                tongTien: 350000,
                tinhTrangDonHang: 'hoan_tat',
                thoiGianGiaoHang: DateTime.now(),
                chiTietDonHang: const [],
              ),
              SellerOrderModel(
                maDonHang: 'DH101',
                tongTien: 120000,
                tinhTrangDonHang: 'dang_giao',
                thoiGianGiaoHang: DateTime.now(),
                chiTietDonHang: const [],
              ),
            ],
            pagination: PaginationInfo(
              page: 1,
              limit: 100,
              total: 2,
              totalPages: 1,
            ),
          ));

      final cubit = SellerRevenueCubit(
        revenueService: mockRevenueService,
        orderService: mockOrderService,
      );

      // Trước khi có số dư chờ đối soát -> báo lỗi hợp lệ
      cubit.requestSettlement();
      expect(cubit.state.errorMessage, isNotNull);

      await cubit.loadRevenue();
      expect(cubit.state.paidBalance, 350000);
      expect(cubit.state.pendingBalance, 120000);
      expect(cubit.state.dailyRevenue['2026-12-08'], 350000);

      cubit.toggleChartType();
      expect(cubit.state.chartType, ChartType.column);

      cubit.requestSettlement();
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.settlementMessage, contains('120000'));

      await cubit.close();
    });

    test('SellerOrderCubit loads orders from SellerOrderService', () async {
      when(() => mockOrderService.getOrders(
            page: any(named: 'page'),
            limit: any(named: 'limit'),
            maGianHang: any(named: 'maGianHang'),
            status: any(named: 'status'),
          )).thenAnswer((_) async => SellerOrdersResponse(
            success: true,
            items: [
              SellerOrderModel(
                maDonHang: 'DH200',
                tongTien: 180000,
                tinhTrangDonHang: 'cho_xac_nhan',
                chiTietDonHang: const [],
              ),
            ],
            pagination: PaginationInfo(
              page: 1,
              limit: 20,
              total: 1,
              totalPages: 1,
            ),
          ));

      final cubit = SellerOrderCubit(orderService: mockOrderService);
      await cubit.loadOrders();

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.orders, hasLength(1));
      expect(cubit.state.orders.first.orderId, 'DH200');
      await cubit.close();
    });

    test('SellerIngredient.fromJson computes discountPercent when missing/zero',
        () {
      final ingredient = SellerIngredient.fromJson({
        'ma_nguyen_lieu': 'NL23',
        'ten_nguyen_lieu': 'Nghêu lụa sống sạch cát',
        'gia_goc': 65000,
        'gia_cuoi': '59000',
        'don_vi_ban': 'Kg',
        'so_luong_ban': 45,
        'phan_tram_giam_gia': 0,
      });

      expect(ingredient.price, 65000);
      expect(ingredient.finalPrice, 59000);
      expect(ingredient.discountPercent, 9);
    });
  });
}
