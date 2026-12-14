import 'package:dngo/core/usecase/usecase.dart';
import 'package:dngo/feature/admin/approval/domain/entities/pending_account_entity.dart';
import 'package:dngo/feature/admin/approval/domain/repositories/account_approval_repository.dart';
import 'package:dngo/feature/admin/approval/domain/usecases/account_approval_usecases.dart';
import 'package:dngo/feature/admin/tax_ledger/domain/entities/csv_export_result.dart';
import 'package:dngo/feature/auth/domain/entities/auth_user_entity.dart';
import 'package:dngo/feature/auth/domain/repositories/auth_repository.dart';
import 'package:dngo/feature/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/entities/ai_scan_result_entity.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/repositories/on_device_ai_repository.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/usecases/ai_scanner_usecases.dart';
import 'package:dngo/feature/buyer/ai_scanner/presentation/cubit/ai_scanner_cubit.dart';
import 'package:dngo/feature/buyer/cart/domain/entities/cart_entity.dart';
import 'package:dngo/feature/buyer/cart/domain/repositories/cart_repository.dart';
import 'package:dngo/feature/buyer/cart/domain/usecases/cart_usecases.dart';
import 'package:dngo/feature/buyer/home/domain/entities/ai_chat_entity.dart';
import 'package:dngo/feature/buyer/home/domain/entities/market_deal_entity.dart';
import 'package:dngo/feature/buyer/ingredient/domain/entities/ingredient_entity.dart';
import 'package:dngo/feature/buyer/ingredient/domain/repositories/ingredient_repository.dart';
import 'package:dngo/feature/buyer/ingredient/domain/usecases/get_categories_usecase.dart';
import 'package:dngo/feature/buyer/ingredient/domain/usecases/get_ingredient_detail_usecase.dart';
import 'package:dngo/feature/buyer/ingredient/domain/usecases/get_ingredients_usecase.dart';
import 'package:dngo/feature/buyer/order/domain/entities/order_entity.dart';
import 'package:dngo/feature/buyer/order/domain/repositories/order_repository.dart';
import 'package:dngo/feature/buyer/order/domain/usecases/order_usecases.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAccountApprovalRepo extends Mock
    implements AccountApprovalRepository {}

class _MockIngredientRepo extends Mock implements IngredientRepository {}

class _MockCartRepo extends Mock implements CartRepository {}

class _MockOrderRepo extends Mock implements OrderRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockOnDeviceAiRepo extends Mock implements OnDeviceAiRepository {}

class _MockAnalyzeImageUseCase extends Mock
    implements AnalyzeIngredientImageUseCase {}

class _MockScanListImageUseCase extends Mock
    implements ScanShoppingListImageUseCase {}

class _MockParseListTextUseCase extends Mock
    implements ParseShoppingListTextUseCase {}

class _MockGetScanHistoryUseCase extends Mock
    implements GetAiScanHistoryUseCase {}

class _MockAddToCartUseCase extends Mock implements AddToCartUseCase {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const AnalyzeIngredientImageParams(imagePath: 'dummy.jpg'),
    );
    registerFallbackValue(
      const AddToCartParams(ingredientId: 'NL01', stallId: 'GH01', quantity: 1),
    );
  });

  group('Domain Entities & UseCases Coverage', () {
    test('PendingAccountEntity & AccountApprovalUseCases', () async {
      final repo = _MockAccountApprovalRepo();
      const seller = PendingAccountEntity(
        uid: 'u1',
        username: 'seller1',
        fullName: 'Cô Lan',
        role: 'nguoi_ban',
        phone: '0905111222',
        marketId: 'DN01',
      );
      const shipper = PendingAccountEntity(
        uid: 'u2',
        username: 'ship1',
        fullName: 'Shipper A',
        role: 'shipper',
        phone: '0905333444',
        marketId: 'DN02',
      );
      const custom = PendingAccountEntity(
        uid: 'u3',
        username: 'custom1',
        fullName: 'User C',
        role: 'other',
        phone: '0905555666',
        marketId: 'HCM01',
      );
      const emptyMarket = PendingAccountEntity(
        uid: 'u4',
        username: 'empty1',
        fullName: 'User D',
        role: 'nguoi_mua',
        phone: '0905777888',
      );

      expect(seller.roleLabel, 'Người bán');
      expect(seller.marketName, 'Chợ Hàn');
      expect(shipper.roleLabel, 'Shipper');
      expect(shipper.marketName, 'Chợ Bắc Mỹ An');
      expect(custom.roleLabel, 'other');
      expect(custom.marketName, 'Chợ Bến Thành (HCM01)');
      expect(emptyMarket.marketName, 'Chợ Bến Thành');
      expect(seller.props, contains('u1'));

      when(() => repo.getPendingAccounts()).thenAnswer((_) async => [seller]);
      when(() => repo.approveAccount('u1')).thenAnswer((_) async {});
      when(() => repo.rejectAccount('u2')).thenAnswer((_) async {});

      final pending = await GetPendingAccountsUseCase(repo)(const NoParams());
      expect(pending, [seller]);
      await ApproveAccountUseCase(repo)('u1');
      await RejectAccountUseCase(repo)('u2');
      verify(() => repo.approveAccount('u1')).called(1);
      verify(() => repo.rejectAccount('u2')).called(1);
    });

    test('MarketDealEntity, CsvExportResult & AiChatEntity', () {
      const sale = FlashSaleItem(
        ingredientId: 'NL01',
        stallId: 'GH01',
        name: 'Đùi gà',
        stallName: 'Cô Lan',
        imageUrl: '',
        originalPrice: 60000,
        salePrice: 45000,
        discountPercent: 25,
        unit: 'Kg',
        remainingStock: 5,
      );
      const ing = MealComboIngredient(
        ingredientId: 'NL01',
        stallId: 'GH01',
        stallName: 'Cô Lan',
        name: 'Đùi gà',
        imageUrl: '',
        price: 45000,
        quantity: 2,
      );
      const combo = BudgetMealCombo(
        id: 'C1',
        title: 'Mâm 100k',
        subtitle: '2 người',
        servings: 2,
        budgetLabel: '100k',
        totalPrice: 90000,
        dishes: ['Gà kho'],
        aiPrompt: 'Nấu gà kho',
        ingredients: [ing],
      );
      const csv = CsvExportResult(
        savedFilePath: '/tmp/tax.csv',
        copiedToClipboard: true,
        csvContent: 'a,b\n1,2',
      );
      const shop = AiShopEntity(id: 'GH01', name: 'Cô Lan');

      expect(sale.props, contains('NL01'));
      expect(ing.subtotal, 90000);
      expect(ing.props, contains(2));
      expect(combo.props, contains('C1'));
      expect(DefaultMarketDeals.defaultFlashSales, isNotEmpty);
      expect(csv.copiedToClipboard, isTrue);
      expect(shop.name, 'Cô Lan');
    });

    test('IngredientEntity, CartUseCases, OrderUseCases & AuthUseCase',
        () async {
      final ingRepo = _MockIngredientRepo();
      final cartRepo = _MockCartRepo();
      final orderRepo = _MockOrderRepo();
      final authRepo = _MockAuthRepo();

      const seller = StallSellerEntity(
        stallId: 'GH01',
        stallName: 'Cô Lan',
        position: 'A01',
        originalPrice: 50000,
        finalPrice: 45000,
        stockQuantity: 10,
      );
      const ing = IngredientEntity(
        id: 'NL01',
        name: 'Thịt gà',
        categoryId: 'CAT1',
        categoryName: 'Gia cầm',
        sellers: [seller],
      );
      const cat = CategoryEntity(id: 'CAT1', name: 'Gia cầm');
      expect(seller.isInStock, isTrue);
      expect(seller.isOpen, isTrue);
      expect(cat.name, 'Gia cầm');

      when(() => ingRepo.getCategories(page: 1, limit: 20))
          .thenAnswer((_) async => [cat]);
      when(() => ingRepo.getIngredients(
            page: 1,
            limit: 10,
            categoryId: 'CAT1',
            marketId: 'DN01',
          )).thenAnswer((_) async => [ing]);
      when(() => ingRepo.getIngredientDetail('NL01'))
          .thenAnswer((_) async => ing);

      expect(
        await GetCategoriesUseCase(ingRepo)(const GetCategoriesParams()),
        [cat],
      );
      expect(
        await GetIngredientsUseCase(ingRepo)(
          const GetIngredientsParams(
            limit: 10,
            categoryId: 'CAT1',
            marketId: 'DN01',
          ),
        ),
        [ing],
      );
      expect(await GetIngredientDetailUseCase(ingRepo)('NL01'), ing);

      const cartItem = CartItemEntity(
        id: 'ci1',
        ingredientId: 'NL01',
        stallId: 'GH01',
        stallName: 'Cô Lan',
        ingredientName: 'Thịt gà',
        price: 45000,
        quantity: 2,
      );
      expect(cartItem.subtotal, 90000);
      when(() => cartRepo.updateQuantity(
            ingredientId: 'NL01',
            stallId: 'GH01',
            cartId: 'C1',
            quantity: 3,
          )).thenAnswer((_) async {});
      when(() => cartRepo.removeItem(
            ingredientId: 'NL01',
            stallId: 'GH01',
            cartId: 'C1',
          )).thenAnswer((_) async {});
      when(() => cartRepo.checkout(
            selectedItems: any(named: 'selectedItems'),
            paymentMethod: any(named: 'paymentMethod'),
            deliveryAddress: any(named: 'deliveryAddress'),
            recipient: any(named: 'recipient'),
            timeSlotId: any(named: 'timeSlotId'),
            deliveryFee: any(named: 'deliveryFee'),
            discountAmount: any(named: 'discountAmount'),
            voucherCode: any(named: 'voucherCode'),
            deliveryLat: any(named: 'deliveryLat'),
            deliveryLng: any(named: 'deliveryLng'),
            distanceKm: any(named: 'distanceKm'),
            marketId: any(named: 'marketId'),
            marketName: any(named: 'marketName'),
            deliveryMode: any(named: 'deliveryMode'),
          )).thenAnswer((_) async => 'ORD_1');

      await UpdateCartItemUseCase(cartRepo)(
        const UpdateCartItemParams(
          ingredientId: 'NL01',
          stallId: 'GH01',
          cartId: 'C1',
          quantity: 3,
        ),
      );
      await RemoveCartItemUseCase(cartRepo)(
        const RemoveCartItemParams(
          ingredientId: 'NL01',
          stallId: 'GH01',
          cartId: 'C1',
        ),
      );
      final checkout = CheckoutCartUseCase(cartRepo);
      expect(await checkout([{'id': 'NL01'}]), 'ORD_1');
      expect(
        await checkout.callWithDetails(selectedItems: [{'id': 'NL01'}]),
        'ORD_1',
      );

      final summary = OrderSummaryEntity(
        orderId: 'ORD_1',
        shopName: 'Cô Lan',
        totalAmount: 90000,
        status: 'da_giao',
        orderDate: DateTime(2026, 12, 14),
      );
      const detail = OrderDetailEntity(
        orderId: 'ORD_1',
        status: 'da_giao',
        totalAmount: 90000,
        items: [],
      );
      when(() => orderRepo.getOrders(page: 1, limit: 20))
          .thenAnswer((_) async => [summary]);
      when(() => orderRepo.getOrderDetail('ORD_1'))
          .thenAnswer((_) async => detail);
      when(() => orderRepo.cancelOrder('ORD_1')).thenAnswer((_) async {});
      when(() => orderRepo.reorder('ORD_1')).thenAnswer((_) async => 'ORD_2');

      expect(await GetOrdersUseCase(orderRepo)(const GetOrdersParams()), [summary]);
      expect(await GetOrderDetailUseCase(orderRepo)('ORD_1'), detail);
      await CancelOrderUseCase(orderRepo)('ORD_1');
      expect(await ReorderUseCase(orderRepo)('ORD_1'), 'ORD_2');

      const user = AuthUserEntity(
        uid: 'u1',
        username: 'nguoimua',
        fullName: 'Minh Anh',
        role: 'nguoi_mua',
      );
      when(() => authRepo.getCurrentUser()).thenAnswer((_) async => user);
      expect(await GetCurrentUserUseCase(authRepo)(const NoParams()), user);
    });
  });

  group('AiScanner UseCases & Cubit Branches Coverage', () {
    test('ScanShoppingListImageUseCase & AiScannerCubit error/batch flows',
        () async {
      final aiRepo = _MockOnDeviceAiRepo();
      final scanResult = AiScanResultEntity(
        id: 'scan1',
        mode: AiScanMode.receiptOcr,
        sourceLabel: 'receipt.jpg',
        createdAt: DateTime(2026, 12, 14),
        matchedIngredients: [
          MatchedIngredientEntity(
            ingredient: const IngredientEntity(
              id: 'NL01',
              name: 'Cà chua',
              categoryId: 'C1',
              categoryName: 'Rau củ',
              finalPrice: 25000,
            ),
            matchScore: 0.95,
            matchedBy: 'ocr',
          ),
        ],
      );
      when(() => aiRepo.scanShoppingListImage(imagePath: 'receipt.jpg'))
          .thenAnswer((_) async => scanResult);

      final scanUseCase = ScanShoppingListImageUseCase(aiRepo);
      expect(await scanUseCase('receipt.jpg'), scanResult);

      final mockAnalyze = _MockAnalyzeImageUseCase();
      final mockScanList = _MockScanListImageUseCase();
      final mockParseText = _MockParseListTextUseCase();
      final mockHistory = _MockGetScanHistoryUseCase();
      final mockAddCart = _MockAddToCartUseCase();

      when(() => mockAnalyze(any())).thenAnswer((_) async => scanResult);
      when(() => mockHistory(const NoParams())).thenAnswer((_) async => []);
      when(() => mockScanList('receipt.jpg'))
          .thenAnswer((_) async => scanResult);
      when(() => mockParseText('err')).thenThrow(Exception('ocr fail'));
      when(() => mockAddCart(any())).thenAnswer((_) async {});

      final cubitNoCart = AiScannerCubit(
        analyzeImageUseCase: mockAnalyze,
        scanListImageUseCase: mockScanList,
        parseListTextUseCase: mockParseText,
        getHistoryUseCase: mockHistory,
      );
      await cubitNoCart.addMatchedToCart(scanResult.matchedIngredients.first);
      expect(
        cubitNoCart.state.errorMessage,
        contains('Chưa khởi tạo chức năng giỏ hàng'),
      );

      cubitNoCart.switchMode(AiScanMode.receiptOcr);
      await cubitNoCart.scanImage('receipt.jpg');
      expect(cubitNoCart.state.result, scanResult);

      when(() => mockScanList('bad.jpg')).thenThrow(Exception('decode fail'));
      await cubitNoCart.scanImage('bad.jpg');
      expect(cubitNoCart.state.errorMessage, contains('Không thể phân tích ảnh'));

      await cubitNoCart.analyzeShoppingText('err');
      expect(
        cubitNoCart.state.errorMessage,
        contains('Không thể bóc tách danh sách'),
      );
      await cubitNoCart.close();

      final cubitWithCart = AiScannerCubit(
        analyzeImageUseCase: mockAnalyze,
        scanListImageUseCase: mockScanList,
        parseListTextUseCase: mockParseText,
        getHistoryUseCase: mockHistory,
        addToCartUseCase: mockAddCart,
      );
      await cubitWithCart.scanImage('receipt.jpg');
      expect(await cubitWithCart.addAllMatchedToCart(), 1);
      expect(cubitWithCart.state.successMessage, contains('Đã thêm tất cả 1'));

      when(() => mockAddCart(any())).thenThrow(Exception('cart err'));
      await cubitWithCart.addMatchedToCart(scanResult.matchedIngredients.first);
      expect(cubitWithCart.state.errorMessage, contains('Không thể thêm'));
      expect(await cubitWithCart.addAllMatchedToCart(), 0);
      expect(
        cubitWithCart.state.errorMessage,
        contains('Không thể thêm tất cả'),
      );
      await cubitWithCart.close();
    });
  });
}
