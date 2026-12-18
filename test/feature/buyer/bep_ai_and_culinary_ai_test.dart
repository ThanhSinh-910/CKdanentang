import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/error/app_exception.dart';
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
import 'package:dngo/feature/buyer/home/data/datasources/ai_remote_datasource.dart';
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

  group('Real AI Pipeline (No Hardcoded Recipes)', () {
    setUp(() async {
      await clearDependencies();
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() async {
      await clearDependencies();
    });

    test(
        'ChatAIService không trả công thức cứng mà báo ServerException khi thiếu backend REST',
        () async {
      final service = ChatAIService();

      await expectLater(
        () => service.sendMessage(
          message: 'Bữa tối 150k cho 4 người nấu Bún bò Huế',
        ),
        throwsA(isA<ServerException>()),
      );
    });

    test(
        'AiRemoteDataSource truyền đầy đủ lịch sử hội thoại đa lượt sang Gemini stream runner',
        () async {
      List<AiChatHistoryEntity>? capturedHistory;
      String? capturedMessage;

      final ds = AiRemoteDataSource(
        fallbackChunkDelay: Duration.zero,
        firebaseAiStreamRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async* {
          capturedHistory = history;
          capturedMessage = message;
          yield '{"response_type":"suggestions","message":"Bước 1: Ninh xương bò 30 phút.","suggestions":{"mon_an":[{"ma_mon_an":"MA_PHO","ten_mon_an":"Phở bò tái chín","hinh_anh":""}],"nguyen_lieu":[{"ma_nguyen_lieu":"NL04","ten_nguyen_lieu":"Bắp bò Úc","don_vi":"Kg","dinh_luong":"0.5"}]}}';
        },
      );

      final history = const [
        AiChatHistoryEntity(role: 'user', content: 'Hôm nay ăn gì với thịt bò?'),
        AiChatHistoryEntity(
          role: 'assistant',
          content: 'Bạn có thể nấu Phở bò tái chín hoặc Bò kho.',
        ),
      ];

      final events = await ds
          .sendMessageStream(
            message: 'Cho mình cách nấu chi tiết Phở bò',
            history: history,
          )
          .toList();

      expect(capturedMessage, 'Cho mình cách nấu chi tiết Phở bò');
      expect(capturedHistory, hasLength(2));
      expect(capturedHistory!.first.content, contains('thịt bò'));
      expect(events.last.isDone, isTrue);
      expect(events.last.finalReply?.dishes.single.title, 'Phở bò tái chín');
      expect(events.last.finalReply?.ingredients.single.name, 'Bắp bò Úc');
    });

    test(
        'AiRemoteDataSource ném NetworkException khi offline và ServerException khi chưa cấu hình AI thật',
        () async {
      final ds = AiRemoteDataSource(enableFirebaseAiLogic: false);

      await expectLater(
        () => ds.sendMessage(
          message: 'Gợi ý món ngon',
          offlineOnly: true,
        ),
        throwsA(isA<NetworkException>()),
      );

      await expectLater(
        () => ds.sendMessage(message: 'Gợi ý món ngon'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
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
