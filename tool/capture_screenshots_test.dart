// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'dart:io';

import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/models/cart_response.dart' as api;
import 'package:dngo/core/models/market_info_model.dart';
import 'package:dngo/core/models/seller_list_model.dart';
import 'package:dngo/core/models/seller_order_model.dart';
import 'package:dngo/core/services/auth/auth_service.dart';
import 'package:dngo/core/services/cart_api_service.dart';
import 'package:dngo/core/services/home_state_service.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/core/services/market_manager_service.dart';
import 'package:dngo/core/services/nguyen_lieu_service.dart';
import 'package:dngo/core/services/seller_order_service.dart';
import 'package:dngo/core/services/theme_service.dart';
import 'package:dngo/core/theme/app_theme.dart';
import 'package:dngo/feature/admin/home/presentation/cubit/admin_home_cubit.dart';
import 'package:dngo/feature/admin/home/presentation/screen/admin_home_screen.dart';
import 'package:dngo/feature/admin/tax_ledger/domain/entities/market_finance_entities.dart';
import 'package:dngo/feature/admin/tax_ledger/domain/repositories/market_finance_repository.dart';
import 'package:dngo/feature/admin/tax_ledger/domain/usecases/market_finance_usecases.dart';
import 'package:dngo/feature/admin/tax_ledger/presentation/cubit/admin_finance_cubit.dart';
import 'package:dngo/feature/admin/tax_ledger/presentation/screen/admin_tax_screen.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/entities/ai_scan_result_entity.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/repositories/on_device_ai_repository.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/usecases/ai_scanner_usecases.dart';
import 'package:dngo/feature/buyer/ai_scanner/presentation/cubit/ai_scanner_cubit.dart';
import 'package:dngo/feature/buyer/ai_scanner/presentation/screen/ai_scanner_screen.dart';
import 'package:dngo/feature/buyer/cart/domain/repositories/cart_repository.dart';
import 'package:dngo/feature/buyer/cart/domain/usecases/cart_usecases.dart';
import 'package:dngo/feature/buyer/cart/presentation/cubit/cart_cubit.dart';
import 'package:dngo/feature/buyer/cart/presentation/screen/cart_page.dart';
import 'package:dngo/feature/buyer/home/domain/entities/ai_chat_entity.dart';
import 'package:dngo/feature/buyer/home/domain/repositories/ai_chat_repository.dart';
import 'package:dngo/feature/buyer/home/domain/usecases/send_ai_message_usecase.dart';
import 'package:dngo/feature/buyer/home/presentation/screen/home_screen.dart';
import 'package:dngo/feature/buyer/ingredient/domain/entities/ingredient_entity.dart';
import 'package:dngo/feature/login/presentation/cubit/login_cubit.dart';
import 'package:dngo/feature/login/presentation/screen/login_page.dart';
import 'package:dngo/feature/seller/order/presentation/cubit/order_cubit.dart';
import 'package:dngo/feature/seller/order/presentation/screen/order_screen.dart';
import 'package:dngo/feature/shipper/domain/entities/shipper_entities.dart';
import 'package:dngo/feature/shipper/domain/repositories/shipper_repository.dart';
import 'package:dngo/feature/shipper/domain/usecases/shipper_usecases.dart';
import 'package:dngo/feature/shipper/presentation/cubit/shipper_cubit.dart';
import 'package:dngo/feature/shipper/presentation/screen/shipper_main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthService extends Mock implements AuthService {}

class _MockAiChatRepository extends Mock implements AiChatRepository {}

class _MockOnDeviceAiRepository extends Mock implements OnDeviceAiRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCartApiService extends Mock implements CartApiService {}

class _MockNguyenLieuService extends Mock implements NguyenLieuService {}

class _MockMarketManagerService extends Mock implements MarketManagerService {}

class _MockSellerOrderService extends Mock implements SellerOrderService {}

class _FakeShipperRepo implements ShipperRepository {
  @override
  Future<List<ShipperOrderEntity>> getAvailableOrders({String? marketId}) async =>
      const [
        ShipperOrderEntity(
          orderId: 'DN-0824',
          marketId: 'DN01',
          marketName: 'Chợ Hàn',
          buyerName: 'Minh Anh',
          buyerPhone: '0905123456',
          deliveryAddress: '24 Lê Duẩn, Hải Châu, Đà Nẵng',
          status: 'da_xac_nhan',
          totalAmount: 185000,
          deliveryFee: 15000,
          isCod: true,
          stallIds: ['GH01', 'GH02'],
        ),
        ShipperOrderEntity(
          orderId: 'DN-0825',
          marketId: 'DN01',
          marketName: 'Chợ Hàn',
          buyerName: 'Trần Quốc Bảo',
          buyerPhone: '0914998877',
          deliveryAddress: '112 Nguyễn Văn Linh, Hải Châu, Đà Nẵng',
          status: 'da_xac_nhan',
          totalAmount: 240000,
          deliveryFee: 18000,
          isCod: false,
          stallIds: ['GH03'],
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
        deliveredCount: 14,
        totalEarnings: 245000,
        pendingCodAmount: 320000,
        settledCodAmount: 1250000,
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

class _FakeFinanceRepo implements MarketFinanceRepository {
  @override
  Future<TaxOverviewSummaryEntity> getTaxOverview(String month) async {
    final now = DateTime(2026, 12, 14);
    return TaxOverviewSummaryEntity(
      month: month,
      stalls: [
        StallTaxStatusEntity(
          stallId: 'GH01',
          stallCode: 'A-12',
          stallName: 'Gia cầm cô Lan',
          ownerName: 'Nguyễn Thị Lan',
          category: 'Thịt gia cầm',
          monthlyTax: 600000,
          month: month,
          isPaid: true,
          latestReceiptId: 'HD-018',
          paidAt: now,
        ),
        StallTaxStatusEntity(
          stallId: 'GH02',
          stallCode: 'B-05',
          stallName: 'Vựa Rau Sạch Chú Bảy',
          ownerName: 'Lê Văn Bảy',
          category: 'Rau củ quả',
          monthlyTax: 450000,
          month: month,
          isPaid: false,
        ),
        StallTaxStatusEntity(
          stallId: 'GH03',
          stallCode: 'C-02',
          stallName: 'Hải sản Tươi Cửa Đại',
          ownerName: 'Phạm Thị Hồng',
          category: 'Hải sản',
          monthlyTax: 750000,
          month: month,
          isPaid: true,
          latestReceiptId: 'HD-019',
          paidAt: now,
        ),
      ],
      receipts: [
        TaxReceiptEntity(
          receiptId: 'HD-018',
          stallId: 'GH01',
          stallCode: 'A-12',
          stallName: 'Gia cầm cô Lan',
          ownerName: 'Nguyễn Thị Lan',
          month: month,
          amount: 600000,
          paymentMethod: 'Chuyển khoản',
          collectorName: 'BQL Chợ Hàn',
          createdAt: now,
        ),
      ],
      totalExpected: 1800000,
      totalCollected: 1350000,
      paidCount: 2,
      unpaidCount: 1,
    );
  }

  @override
  Future<TaxReceiptEntity> collectTax({
    required StallTaxStatusEntity stall,
    required String paymentMethod,
    String note = '',
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<MarketLedgerEntryEntity>> getLedgerEntries() async => const [];

  @override
  Future<MarketLedgerEntryEntity> addLedgerEntry({
    required String title,
    required String category,
    required double amount,
    required bool isIncome,
    String note = '',
  }) async =>
      throw UnimplementedError();
}

Future<void> _loadRealFonts() async {
  const fontBase = r'C:\flutter_windows_3.41.8-stable\flutter\bin\cache\artifacts\material_fonts';
  const winFonts = r'C:\Windows\Fonts';

  Future<ByteData> readFont(String path) async {
    final bytes = await File(path).readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  final roboto = FontLoader('Roboto')
    ..addFont(readFont('$fontBase\\roboto-regular.ttf'))
    ..addFont(readFont('$fontBase\\roboto-medium.ttf'))
    ..addFont(readFont('$fontBase\\roboto-bold.ttf'))
    ..addFont(readFont('$winFonts\\seguisym.ttf'));
  await roboto.load();

  final inter = FontLoader('Inter')
    ..addFont(readFont('$winFonts\\segoeui.ttf'))
    ..addFont(readFont('$winFonts\\segoeuib.ttf'))
    ..addFont(readFont('$winFonts\\seguisym.ttf'));
  await inter.load();

  final fraunces = FontLoader('Fraunces')
    ..addFont(readFont('$winFonts\\segoeuib.ttf'));
  await fraunces.load();

  final materialIcons = FontLoader('MaterialIcons')
    ..addFont(readFont('$fontBase\\materialicons-regular.otf'));
  await materialIcons.load();
}

Future<void> _configurePhoneViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2.0;
}

Widget _wrapApp(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: themeMode,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadRealFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearDependencies();
    HomeStateService.reset();

    final storage = await LocalStorageService.getInstance();
    await storage.prefs.clear();
    getIt.registerSingleton<LocalStorageService>(storage);
    getIt.registerSingleton<ThemeService>(ThemeService(localStorage: storage));

    final mockAuth = _MockAuthService();
    when(() => mockAuth.getUserData()).thenAnswer((_) async => null);
    getIt.registerSingleton<AuthService>(mockAuth);
  });

  tearDown(() async {
    HomeStateService.reset();
    await clearDependencies();
  });

  testWidgets('01 & 02 Login Light and Dark', (tester) async {
    await _configurePhoneViewport(tester);
    final cubit = LoginCubit(authService: getIt<AuthService>());

    await tester.pumpWidget(
      _wrapApp(
        BlocProvider.value(value: cubit, child: const LoginView()),
        themeMode: ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/01_login_light.png'),
    );

    await tester.pumpWidget(
      _wrapApp(
        BlocProvider.value(value: cubit, child: const LoginView()),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/02_login_dark.png'),
    );
    await cubit.close();
  });

  testWidgets('03 & 05 Buyer Home + Bếp AI Light & Dark', (tester) async {
    await _configurePhoneViewport(tester);
    final mockAi = _MockAiChatRepository();
    when(() => mockAi.sendMessage(
          message: any(named: 'message'),
          sessionId: any(named: 'sessionId'),
          history: any(named: 'history'),
        )).thenAnswer(
      (_) async => const AiReplyEntity(
        reply:
            'Gợi ý Bún bò Huế cho 4 người (~145.000đ):\n• Bắp bò Úc 500g (Chợ Hàn)\n• Chả cua Huế 300g\n• Sả, hành tím, rau thơm tươi.',
        sessionId: 'demo-s1',
      ),
    );
    getIt.registerSingleton<SendAiMessageUseCase>(SendAiMessageUseCase(mockAi));

    await tester.pumpWidget(_wrapApp(const HomeScreen(), themeMode: ThemeMode.light));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Gợi ý mâm cơm tối nay 150k');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/03_buyer_home_light.png'),
    );

    await tester.pumpWidget(_wrapApp(const HomeScreen(), themeMode: ThemeMode.dark));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/05_buyer_home_dark.png'),
    );
  });

  testWidgets('04 Buyer On-Device AI Scanner with Latency Badge', (tester) async {
    await _configurePhoneViewport(tester);
    final mockAi = _MockOnDeviceAiRepository();
    final mockCart = _MockCartRepository();

    const sampleIngredient = IngredientEntity(
      id: 'NL02',
      name: 'Cà chua Đà Lạt',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 25000,
      sellers: [
        StallSellerEntity(
          stallId: 'GH02',
          stallName: 'Vựa Rau Sạch Chú Bảy',
          position: 'B-05',
          originalPrice: 25000,
          finalPrice: 25000,
        ),
      ],
    );

    when(() => mockAi.getScanHistory()).thenAnswer((_) async => const []);
    when(() => mockAi.analyzeIngredientImage(
          imagePath: 'sample_tomato.jpg',
          hintName: 'tomato',
        )).thenAnswer(
      (_) async => AiScanResultEntity(
        id: 'scan_demo',
        mode: AiScanMode.imageLabeling,
        sourceLabel: 'tomato',
        detectedLabels: const [
          DetectedLabelEntity(
            label: 'Tomato',
            vietnameseName: 'cà chua',
            confidence: 0.94,
          ),
          DetectedLabelEntity(
            label: 'Vegetable',
            vietnameseName: 'rau củ',
            confidence: 0.87,
          ),
        ],
        matchedIngredients: const [
          MatchedIngredientEntity(
            ingredient: sampleIngredient,
            matchScore: 0.94,
            matchedBy: 'Tomato (cà chua)',
          ),
        ],
        createdAt: DateTime(2026, 12, 14),
        engineName: 'Google ML Kit Image Labeling (On-Device)',
        inferenceLatencyMs: 2,
      ),
    );

    final cubit = AiScannerCubit(
      analyzeImageUseCase: AnalyzeIngredientImageUseCase(mockAi),
      scanListImageUseCase: ScanShoppingListImageUseCase(mockAi),
      parseListTextUseCase: ParseShoppingListTextUseCase(mockAi),
      getHistoryUseCase: GetAiScanHistoryUseCase(mockAi),
      addToCartUseCase: AddToCartUseCase(mockCart),
    );

    await tester.pumpWidget(
      _wrapApp(BlocProvider.value(value: cubit, child: const AiScannerView())),
    );
    await tester.tap(find.text('Mẫu: Cà chua'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/04_buyer_ai_scanner_light.png'),
    );
    await cubit.close();
  });

  testWidgets('06 Buyer Cart Dark Mode', (tester) async {
    await _configurePhoneViewport(tester);
    final mockCartApi = _MockCartApiService();
    final mockNl = _MockNguyenLieuService();
    when(() => mockCartApi.getCart()).thenAnswer(
      (_) async => api.CartResponse.fromJson({
        'success': true,
        'cart': {
          'ma_don_hang': 'DN-0824',
          'tong_tien': 125000,
          'tong_tien_goc': 140000,
          'tiet_kiem': 15000,
          'so_mat_hang': 2,
        },
        'items': [
          {
            'ma_nguyen_lieu': 'NL01',
            'ma_gian_hang': 'GH01',
            'ten_gian_hang': 'Gia cầm cô Lan • Chợ Hàn',
            'ten_nguyen_lieu': 'Đùi gà tươi thả vườn',
            'hinh_anh': '',
            'gia_cuoi': 48000,
            'so_luong': 2,
          },
          {
            'ma_nguyen_lieu': 'NL09',
            'ma_gian_hang': 'GH02',
            'ten_gian_hang': 'Vựa Rau Chú Bảy • Chợ Hàn',
            'ten_nguyen_lieu': 'Cà chua Đà Lạt sạch',
            'hinh_anh': '',
            'gia_cuoi': 29000,
            'so_luong': 1,
          },
        ],
      }),
    );

    final cubit = CartCubit(
      cartApiService: mockCartApi,
      nguyenLieuService: mockNl,
    )..loadCart();

    await tester.pumpWidget(
      _wrapApp(
        BlocProvider.value(value: cubit, child: const CartView()),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/06_buyer_cart_dark.png'),
    );
    await cubit.close();
  });

  testWidgets('07 Seller Orders Light', (tester) async {
    await _configurePhoneViewport(tester);
    final mockSellerOrder = _MockSellerOrderService();
    final now = DateTime.now();
    when(
      () => mockSellerOrder.getOrders(
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        status: any(named: 'status'),
        maGianHang: any(named: 'maGianHang'),
      ),
    ).thenAnswer(
      (_) async => SellerOrdersResponse(
        success: true,
        pagination: PaginationInfo(page: 1, limit: 50, total: 2, totalPages: 1),
        items: [
          SellerOrderModel(
            maDonHang: 'DN-0824',
            tongTien: 185000,
            tinhTrangDonHang: 'chua_xac_nhan',
            thoiGianGiaoHang: now,
            diaChiGiaoHang: DeliveryAddress(
              name: 'Minh Anh',
              phone: '0905 123 456',
              address: '24 Lê Duẩn, Hải Châu, Đà Nẵng',
            ),
            nguoiMua: BuyerInfo(
              maNguoiMua: 'U01',
              tenNguoiDung: 'Minh Anh',
              sdt: '0905 123 456',
            ),
            thanhToan: PaymentInfo(
              maThanhToan: 'TT01',
              hinhThucThanhToan: 'tien_mat',
              tinhTrangThanhToan: 'chua_thanh_toan',
            ),
            chiTietDonHang: [
              OrderDetailItem(
                maNguyenLieu: 'NL01',
                maGianHang: 'GH01',
                soLuong: 2,
                giaCuoi: 48000,
                thanhTien: 96000,
                tenNguyenLieu: 'Đùi gà tươi thả vườn (500g)',
              ),
              OrderDetailItem(
                maNguyenLieu: 'NL02',
                maGianHang: 'GH01',
                soLuong: 1,
                giaCuoi: 89000,
                thanhTien: 89000,
                tenNguyenLieu: 'Ức gà phi lê tươi',
              ),
            ],
          ),
          SellerOrderModel(
            maDonHang: 'DN-0821',
            tongTien: 145000,
            tinhTrangDonHang: 'da_xac_nhan',
            thoiGianGiaoHang: now,
            diaChiGiaoHang: DeliveryAddress(
              name: 'Trần Quốc Bảo',
              phone: '0914 998 877',
              address: '112 Nguyễn Văn Linh, Đà Nẵng',
            ),
            nguoiMua: BuyerInfo(
              maNguoiMua: 'U02',
              tenNguoiDung: 'Trần Quốc Bảo',
              sdt: '0914 998 877',
            ),
            thanhToan: PaymentInfo(
              maThanhToan: 'TT02',
              hinhThucThanhToan: 'vietqr',
              tinhTrangThanhToan: 'da_thanh_toan',
            ),
            chiTietDonHang: [
              OrderDetailItem(
                maNguyenLieu: 'NL03',
                maGianHang: 'GH01',
                soLuong: 1,
                giaCuoi: 145000,
                thanhTien: 145000,
                tenNguyenLieu: 'Ba rọi heo rút sườn',
              ),
            ],
          ),
        ],
      ),
    );
    final cubit = SellerOrderCubit(orderService: mockSellerOrder);

    await tester.pumpWidget(
      _wrapApp(BlocProvider.value(value: cubit, child: const SellerOrderView())),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/07_seller_orders_light.png'),
    );
    await cubit.close();
  });

  testWidgets('08 Shipper Dashboard Light', (tester) async {
    await _configurePhoneViewport(tester);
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

    await tester.pumpWidget(_wrapApp(ShipperMainScreen(cubit: cubit)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/08_shipper_home_light.png'),
    );
    await cubit.close();
  });

  testWidgets('09 & 10 Admin Tax Light & Admin Home Dark', (tester) async {
    await _configurePhoneViewport(tester);
    final financeRepo = _FakeFinanceRepo();
    final financeCubit = AdminFinanceCubit(
      getTaxOverview: GetTaxOverviewUseCase(financeRepo),
      collectTax: CollectStallTaxUseCase(financeRepo),
      getLedger: GetMarketLedgerUseCase(financeRepo),
      addLedgerEntry: AddMarketLedgerEntryUseCase(financeRepo),
      generateTaxCsv: const GenerateTaxCsvUseCase(),
    );

    await tester.pumpWidget(_wrapApp(AdminTaxScreen(cubit: financeCubit)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/09_admin_tax_light.png'),
    );
    await financeCubit.close();

    final mockMarket = _MockMarketManagerService();
    when(() => mockMarket.getMarketInfo()).thenAnswer(
      (_) async => MarketInfoResponse(
        success: true,
        data: MarketInfoModel(
          maCho: 'DN01',
          tenCho: 'Chợ Hàn',
          maKhuVuc: 'KV02',
          khuVuc: 'Hải Châu, Đà Nẵng',
          diaChi: '119 Trần Phú, Hải Châu',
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
            tenNguoiDung: 'Gia cầm cô Lan',
            tinhTrang: false,
          ),
          SellerInfo(
            maNguoiDung: 'S2',
            tenNguoiDung: 'Vựa Rau Chú Bảy',
            tinhTrang: true,
          ),
        ],
        pagination: SellerPagination(page: 1, limit: 100, total: 2, totalPages: 1),
      ),
    );

    final adminCubit = AdminHomeCubit(service: mockMarket);
    await adminCubit.loadData();
    adminCubit.emit(
      adminCubit.state.copyWith(
        ordersToday: 346,
        pendingApprovals: 5,
        openDisputes: 2,
      ),
    );

    await tester.pumpWidget(
      _wrapApp(
        BlocProvider.value(value: adminCubit, child: const AdminHomeView()),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../deliverables/screenshots/10_admin_home_dark.png'),
    );
    await adminCubit.close();
  });
}
