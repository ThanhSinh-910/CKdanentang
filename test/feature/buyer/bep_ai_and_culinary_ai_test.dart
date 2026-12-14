import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/services/auth/auth_service.dart';
import 'package:dngo/core/services/chat_ai_service.dart';
import 'package:dngo/core/services/home_state_service.dart';
import 'package:dngo/core/services/llm_chatbot_service.dart';
import 'package:dngo/core/services/market_manager_service.dart';
import 'package:dngo/core/models/market_info_model.dart';
import 'package:dngo/core/models/seller_list_model.dart';
import 'package:dngo/feature/admin/main/presentation/screen/admin_main_screen.dart';
import 'package:dngo/feature/buyer/bep_ai/presentation/screen/bep_ai_screen.dart';
import 'package:dngo/feature/buyer/cart/domain/usecases/cart_usecases.dart';
import 'package:dngo/feature/buyer/home/domain/entities/ai_chat_entity.dart';
import 'package:dngo/feature/buyer/home/domain/repositories/ai_chat_repository.dart';
import 'package:dngo/feature/buyer/home/domain/usecases/send_ai_message_usecase.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthService extends Mock implements AuthService {}

class _MockAiChatRepository extends Mock implements AiChatRepository {}

class _MockAddToCartUseCase extends Mock implements AddToCartUseCase {}

class _MockMarketManagerService extends Mock implements MarketManagerService {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const AddToCartParams(
        ingredientId: 'NL01',
        stallId: 'GH01',
        quantity: 1,
      ),
    );
  });

  group('ChatAIService Multi-Turn Culinary RAG', () {
    test(
        'trả về công thức, calo, ngân sách và giữ ngữ cảnh lịch sử đa lượt (cách nấu chi tiết / đổi món / tủ lạnh / calo)',
        () async {
      final service = ChatAIService();

      final first = await service.sendMessage(
        message: 'Bữa tối 150k cho 4 người nấu Bún bò Huế',
      );
      expect(first.success, isTrue);
      expect(first.message, contains('Bún bò Huế'));
      expect(first.message, contains('kcal/suất'));
      expect(first.message, contains('Các bước thực hiện'));
      expect(first.suggestions, isNotNull);
      expect(first.suggestions!.nguyenLieu, isNotEmpty);

      final history = [
        {'role': 'user', 'content': 'Bữa tối 150k cho 4 người nấu Bún bò Huế'},
        {'role': 'assistant', 'content': first.message},
      ];

      final followUpRecipe = await service.sendMessage(
        message: 'Cách nấu chi tiết',
        history: history,
      );
      expect(followUpRecipe.message, contains('Công thức chi tiết'));
      expect(followUpRecipe.message, contains('Bún bò Huế'));

      final switchDish = await service.sendMessage(
        message: 'Đổi thực đơn khác đi',
        history: history,
      );
      expect(switchDish.message, isNotEmpty);
      expect(
        switchDish.suggestions!.monAn.first.tenMonAn,
        isNot(equals('Bún bò Huế chuẩn vị')),
      );

      final calorieAsk = await service.sendMessage(
        message: 'Ước tính calo cho bữa này',
        history: history,
      );
      expect(calorieAsk.message, contains('Phân tích dinh dưỡng'));
      expect(calorieAsk.message, contains('kcal'));

      final fridgeAsk = await service.sendMessage(
        message: 'Tủ lạnh có sẵn trứng gà và cà chua, nấu gì nhanh?',
      );
      expect(fridgeAsk.message, contains('Tận dụng đồ có sẵn'));
      expect(fridgeAsk.suggestions!.nguyenLieu, isNotEmpty);
    });
  });

  group('BepAiScreen & AdminMainScreen Figma Widgets', () {
    setUp(() async {
      await clearDependencies();
      HomeStateService.reset();
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() async {
      HomeStateService.reset();
      await clearDependencies();
    });

    testWidgets(
        'BepAiScreen hiển thị gợi ý Figma, gửi câu hỏi và bấm Thêm tất cả vào giỏ',
        (tester) async {
      final mockAuth = _MockAuthService();
      final mockAiRepo = _MockAiChatRepository();
      final mockAddCart = _MockAddToCartUseCase();

      when(() => mockAuth.getUserData()).thenAnswer((_) async => null);
      when(() => mockAddCart(any())).thenAnswer((_) async {});
      when(() => mockAiRepo.sendMessage(
            message: any(named: 'message'),
            sessionId: any(named: 'sessionId'),
            history: any(named: 'history'),
          )).thenAnswer(
        (_) async => const AiReplyEntity(
          reply:
              '🍲 **Gợi ý Bếp AI DNGO: Canh chua cá lóc & Cá kho tộ**\n1. Sơ chế cá sạch.',
          sessionId: 'bep_1',
          responseType: 'suggestions',
          ingredients: [
            AiIngredientEntity(
              id: 'NL06',
              name: 'Cá lóc đồng tươi',
              unit: 'Con',
              stallId: 'GH03',
              stallName: 'Hải sản Cửa Đại',
              price: '82000',
              canAddToCart: true,
            ),
            AiIngredientEntity(
              id: 'NL07',
              name: 'Cà chua Đà Lạt sạch',
              unit: '500g',
              stallId: 'GH04',
              stallName: 'Vựa Rau Chú Bảy',
              price: '25000',
              canAddToCart: true,
            ),
          ],
        ),
      );

      getIt.registerSingleton<AuthService>(mockAuth);
      getIt.registerSingleton<SendAiMessageUseCase>(
        SendAiMessageUseCase(mockAiRepo),
      );
      getIt.registerSingleton<AddToCartUseCase>(mockAddCart);
      getIt.registerSingleton<LlmChatbotService>(
        LlmChatbotService(chatAiService: ChatAIService()),
      );

      await tester.pumpWidget(const MaterialApp(home: BepAiScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Hôm nay nấu gì?'), findsOneWidget);
      expect(find.text('Bữa tối 150.000đ'), findsOneWidget);

      await tester.tap(find.text('Bữa tối 150.000đ'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Canh chua cá lóc'), findsOneWidget);
      expect(find.textContaining('Thêm tất cả (2 món'), findsOneWidget);

      await tester.tap(find.textContaining('Thêm tất cả (2 món'));
      await tester.pumpAndSettle();

      verify(() => mockAddCart(any())).called(2);
    });

    testWidgets('AdminMainScreen hiển thị đủ 4 tab điều hướng Figma',
        (tester) async {
      final mockMarket = _MockMarketManagerService();
      when(() => mockMarket.getMarketInfo()).thenAnswer(
        (_) async => MarketInfoResponse(
          success: true,
          data: MarketInfoModel(
            maCho: 'DN01',
            tenCho: 'Chợ Hàn',
            maKhuVuc: 'DN',
            khuVuc: 'Hải Châu, Đà Nẵng',
            diaChi: '119 Trần Phú',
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
          sellers: const [],
          pagination:
              SellerPagination(page: 1, limit: 100, total: 0, totalPages: 1),
        ),
      );
      getIt.registerSingleton<MarketManagerService>(mockMarket);

      await tester.pumpWidget(const MaterialApp(home: AdminMainScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Tổng quan'), findsOneWidget);
      expect(find.text('Sơ đồ'), findsOneWidget);
      expect(find.text('Duyệt hồ sơ'), findsOneWidget);
      expect(find.text('Sổ chợ'), findsOneWidget);
    });
  });
}
