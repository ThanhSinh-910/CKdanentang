import 'dart:async' hide TimeoutException;
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:dngo/core/error/app_exception.dart';
import 'package:dngo/core/offline/connectivity_service.dart';
import 'package:dngo/core/offline/local_database_service.dart';
import 'package:dngo/core/services/ai_gateway_service.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/feature/buyer/ai_scanner/data/datasources/ingredient_semantic_matcher.dart';
import 'package:dngo/feature/buyer/ai_scanner/data/datasources/mlkit_vision_engine.dart';
import 'package:dngo/feature/buyer/ai_scanner/data/repositories/on_device_ai_repository_impl.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/entities/ai_scan_result_entity.dart';
import 'package:dngo/feature/buyer/cart/domain/entities/cart_entity.dart';
import 'package:dngo/feature/buyer/cart/domain/repositories/cart_repository.dart';
import 'package:dngo/feature/buyer/home/data/datasources/ai_remote_datasource.dart';
import 'package:dngo/feature/buyer/home/data/repositories/ai_chat_repository_impl.dart';
import 'package:dngo/feature/buyer/home/domain/entities/ai_chat_entity.dart';
import 'package:dngo/feature/buyer/home/domain/usecases/send_ai_message_usecase.dart';
import 'package:dngo/feature/buyer/home/presentation/cubit/home_cubit.dart';
import 'package:dngo/feature/buyer/ingredient/domain/entities/ingredient_entity.dart';
import 'package:dngo/feature/buyer/ingredient/domain/repositories/ingredient_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ignore_for_file: subtype_of_sealed_class
class _MockDio extends Mock implements Dio {}

class _MockMlKitVisionEngine extends Mock implements MlKitVisionEngine {}

class _MockIngredientRepository extends Mock implements IngredientRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockColRef extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _MockQuerySnap extends Mock
    implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnap extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class _OnlineConn implements ConnectivityService {
  final _ctrl = StreamController<bool>.broadcast();
  @override
  bool get currentOnline => true;
  @override
  Future<bool> get isOnline async => true;
  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;
  @override
  Future<void> dispose() => _ctrl.close();
}

class _OfflineConn implements ConnectivityService {
  final _ctrl = StreamController<bool>.broadcast();
  @override
  bool get currentOnline => false;
  @override
  Future<bool> get isOnline async => false;
  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;
  @override
  Future<void> dispose() => _ctrl.close();
}

QueryDocumentSnapshot<Map<String, dynamic>> _docSnap(
  String id,
  Map<String, dynamic> data,
) {
  final doc = _MockQueryDocSnap();
  when(() => doc.id).thenReturn(id);
  when(() => doc.exists).thenReturn(true);
  when(() => doc.data()).thenReturn(data);
  return doc;
}

QuerySnapshot<Map<String, dynamic>> _querySnap(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  final snap = _MockQuerySnap();
  when(() => snap.docs).thenReturn(docs);
  return snap;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    registerFallbackValue(RequestOptions(path: ''));
    registerFallbackValue(Options());
  });

  group('AiGatewayService (3-tier routing, fallback & SSE streaming)', () {
    test('ưu tiên AI Proxy trước Firebase AI Logic và Gemini Direct', () async {
      final mockDio = _MockDio();
      when(() => mockDio.post<dynamic>(
            'https://proxy.example.workers.dev/v1/generate',
            data: any(named: 'data'),
            options: any(named: 'options'),
          )).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/v1/generate'),
          statusCode: 200,
          data: {'ok': true, 'text': 'Trả lời từ Worker Proxy'},
        ),
      );

      var firebaseCalled = false;
      final gateway = AiGatewayService(
        dio: mockDio,
        overrideProxyUrl: 'https://proxy.example.workers.dev',
        overrideApiKey: 'AIzaTestKey',
        idTokenProvider: () async => 'fb_token_123',
        firebaseTextRunner: ({
          required model,
          required systemPrompt,
          required history,
          required prompt,
          image,
          required jsonMode,
        }) async {
          firebaseCalled = true;
          return 'Firebase reply';
        },
      );

      final result = await gateway.generateContent(
        systemPrompt: 'sys',
        prompt: 'Gợi ý món',
        jsonMode: false,
      );

      expect(result.channel, AiSourceChannel.cloudflareProxy);
      expect(result.text, 'Trả lời từ Worker Proxy');
      expect(firebaseCalled, isFalse);
    });

    test('tự fallback model gemini-3.8-flash sang gemini-3.5-flash-lite khi 404',
        () async {
      final requestedModels = <String>[];
      final gateway = AiGatewayService(
        overrideProxyUrl: '',
        overrideApiKey: '',
        firebaseTextRunner: ({
          required model,
          required systemPrompt,
          required history,
          required prompt,
          image,
          required jsonMode,
        }) async {
          requestedModels.add(model);
          if (model == 'gemini-3.8-flash') {
            throw Exception('404 model not found');
          }
          return 'OK';
        },
      );

      final testResult = await gateway.testConnection();
      expect(testResult.ok, isTrue);
      expect(testResult.channel, AiSourceChannel.firebaseAiLogic);
      expect(testResult.model, AiGatewayService.fallbackModel);
      expect(
        requestedModels,
        ['gemini-3.8-flash', 'gemini-3.5-flash-lite'],
      );
    });

    test('parse SSE stream thật từ Gemini Direct (:streamGenerateContent?alt=sse)',
        () async {
      final mockDio = _MockDio();
      const ssePayload =
          'data: {"candidates":[{"content":{"parts":[{"text":"Xin "}]}}]}\n\n'
          'data: {"candidates":[{"content":{"parts":[{"text":"chào!"}]}}]}\n\n'
          'data: [DONE]\n\n';

      when(() => mockDio.post<dynamic>(
            any(that: contains(':streamGenerateContent?alt=sse')),
            data: any(named: 'data'),
            options: any(named: 'options'),
          )).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: ':streamGenerateContent'),
          statusCode: 200,
          data: ResponseBody.fromString(ssePayload, 200),
        ),
      );

      final gateway = AiGatewayService(
        dio: mockDio,
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
        overrideApiKey: 'AQ.Ab8RNTestDirectKey',
      );

      final chunks = await gateway
          .generateContentStream(
            systemPrompt: 'sys',
            prompt: 'Chào',
            jsonMode: false,
          )
          .toList();

      expect(chunks.length, 3);
      expect(chunks[0].accumulated, 'Xin ');
      expect(chunks[1].accumulated, 'Xin chào!');
      expect(chunks.last.isDone, isTrue);
      expect(chunks.last.channel, AiSourceChannel.geminiDirect);

      final captured = verify(() => mockDio.post<dynamic>(
            captureAny(),
            data: any(named: 'data'),
            options: captureAny(named: 'options'),
          )).captured;
      final capturedUrl = captured[0] as String;
      final capturedOptions = captured[1] as Options;
      expect(capturedUrl, isNot(contains('key=')));
      expect(
        capturedOptions.headers?['x-goog-api-key'],
        'AQ.Ab8RNTestDirectKey',
      );
    });

    test('gửi Gemini Direct non-stream với key AQ... qua header x-goog-api-key',
        () async {
      final mockDio = _MockDio();
      when(() => mockDio.post<Map<String, dynamic>>(
            any(that: contains(':generateContent')),
            data: any(named: 'data'),
            options: any(named: 'options'),
          )).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ':generateContent'),
          statusCode: 200,
          data: {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'OK'}
                  ],
                },
              },
            ],
          },
        ),
      );

      final gateway = AiGatewayService(
        dio: mockDio,
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
        overrideApiKey: 'AQ.Ab8RNTestDirectKey',
      );

      final result = await gateway.generateContent(
        systemPrompt: 'sys',
        prompt: 'Chỉ trả lời OK',
        jsonMode: false,
      );

      expect(result.channel, AiSourceChannel.geminiDirect);
      expect(result.text, 'OK');

      final captured = verify(() => mockDio.post<Map<String, dynamic>>(
            captureAny(),
            data: any(named: 'data'),
            options: captureAny(named: 'options'),
          )).captured;
      final capturedUrl = captured[0] as String;
      final capturedOptions = captured[1] as Options;
      expect(capturedUrl, isNot(contains('key=')));
      expect(
        capturedOptions.headers?['x-goog-api-key'],
        'AQ.Ab8RNTestDirectKey',
      );
    });

    test('phân loại lỗi minh bạch 429, 403 và 503', () {
      final gateway = AiGatewayService(
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
      );

      expect(
        gateway.buildUnavailableException(Exception('RESOURCE_EXHAUSTED 429')),
        isA<ServerException>().having((e) => e.statusCode, 'statusCode', 429),
      );
      expect(
        gateway.buildUnavailableException(Exception('API_KEY invalid 403')),
        isA<ServerException>().having((e) => e.statusCode, 'statusCode', 403),
      );
      expect(
        gateway.buildUnavailableException(null),
        isA<ServerException>().having((e) => e.statusCode, 'statusCode', 503),
      );
    });

    test('resolveProxyEndpoints tự thêm https:// khi thiếu scheme', () {
      final endpoints = AiGatewayService.resolveProxyEndpoints(
        'dngo-ai-proxy.example.workers.dev/',
      );
      expect(
        endpoints.generateUrl,
        'https://dngo-ai-proxy.example.workers.dev/v1/generate',
      );
      expect(
        endpoints.streamUrl,
        'https://dngo-ai-proxy.example.workers.dev/v1/stream',
      );
    });

    test(
        'mapDioError giữ lại thông điệp lỗi chi tiết từ body JSON của Worker/Gemini',
        () {
      final gateway = AiGatewayService(
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
      );
      final dioErr = DioException(
        requestOptions: RequestOptions(path: '/v1/generate'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/v1/generate'),
          statusCode: 403,
          data: {
            'ok': false,
            'message': 'Gemini API (403): API key not valid',
          },
        ),
      );

      final mapped = gateway.mapDioError(dioErr);
      expect(mapped, isA<ServerException>());
      expect((mapped as ServerException).statusCode, 403);
      expect(mapped.message, contains('API key not valid'));
    });

    test(
        'tự fallback model khi Proxy trả 503 UNAVAILABLE và đọc tên model thực tế từ JSON',
        () async {
      final mockDio = _MockDio();
      when(() => mockDio.post<dynamic>(
            'https://proxy.example.workers.dev/v1/generate',
            data: any(named: 'data'),
            options: any(named: 'options'),
          )).thenAnswer((invocation) async {
        final body = invocation.namedArguments[#data] as Map<String, dynamic>;
        final model = body['model'] as String?;
        if (model == 'gemini-3.8-flash') {
          throw DioException(
            requestOptions: RequestOptions(path: '/v1/generate'),
            type: DioExceptionType.badResponse,
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/v1/generate'),
              statusCode: 503,
              data: {
                'ok': false,
                'message':
                    'Gemini API (503): This model is currently experiencing high demand.',
              },
            ),
          );
        }
        return Response<dynamic>(
          requestOptions: RequestOptions(path: '/v1/generate'),
          statusCode: 200,
          data: {
            'ok': true,
            'text': 'OK từ model dự phòng',
            'model': 'gemini-3.6-flash',
          },
        );
      });

      final gateway = AiGatewayService(
        dio: mockDio,
        enableFirebaseAiLogic: false,
        overrideProxyUrl: 'https://proxy.example.workers.dev',
        idTokenProvider: () async => 'fb_token_123',
      );

      final result = await gateway.generateContent(
        systemPrompt: 'sys',
        prompt: 'Chào',
        jsonMode: false,
      );

      expect(result.channel, AiSourceChannel.cloudflareProxy);
      expect(result.text, 'OK từ model dự phòng');
      expect(result.model, 'gemini-3.6-flash');
    });
  });

  group('Hybrid AiScanner (Gemini Vision Online + ML Kit Offline)', () {
    late _MockMlKitVisionEngine mockVision;
    late _MockIngredientRepository mockIngRepo;
    late LocalDatabaseService localDb;

    final catalog = const [
      IngredientEntity(
        id: 'NL_HEO',
        name: 'Thịt ba chỉ heo sạch',
        categoryId: 'DM01',
        categoryName: 'Thịt tươi',
        finalPrice: 145000,
        sellers: [
          StallSellerEntity(
            stallId: 'GH02',
            stallName: 'Sạp Thịt Chú Tư',
            position: 'B04',
            originalPrice: 145000,
            finalPrice: 145000,
            stockQuantity: 10,
          ),
        ],
      ),
      IngredientEntity(
        id: 'NL_RAU',
        name: 'Rau muống sạch',
        categoryId: 'DM02',
        categoryName: 'Rau củ',
        finalPrice: 15000,
      ),
    ];

    setUp(() async {
      mockVision = _MockMlKitVisionEngine();
      mockIngRepo = _MockIngredientRepository();
      localDb = LocalDatabaseService(
        databaseFactory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      await localDb.database;

      when(() => mockIngRepo.getIngredients(
            page: any(named: 'page'),
            limit: any(named: 'limit'),
            categoryId: any(named: 'categoryId'),
            marketId: any(named: 'marketId'),
          )).thenAnswer((_) async => catalog);
    });

    tearDown(() async {
      await localDb.close();
    });

    test('online với imageBytes gọi Gemini Vision nhận diện thực phẩm Việt & freshnessNote',
        () async {
      final gateway = AiGatewayService(
        overrideProxyUrl: '',
        overrideApiKey: '',
        firebaseTextRunner: ({
          required model,
          required systemPrompt,
          required history,
          required prompt,
          image,
          required jsonMode,
        }) async {
          expect(image, isNotNull);
          return '{"items":[{"english_label":"Pork belly","vietnamese_name":"thịt ba chỉ heo","confidence":0.95}],"freshness_tip":"Thịt màu hồng tươi, thớ săn chắc."}';
        },
      );

      final repo = OnDeviceAiRepositoryImpl(
        visionEngine: mockVision,
        ingredientRepository: mockIngRepo,
        localDb: localDb,
        aiGateway: gateway,
        connectivityService: _OnlineConn(),
      );

      final result = await repo.analyzeIngredientImage(
        imagePath: 'photo.jpg',
        imageBytes: Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'image/jpeg',
        marketId: 'DN01',
      );

      expect(result.isCloudAi, isTrue);
      expect(result.freshnessNote, contains('hồng tươi'));
      expect(result.matchedIngredients.first.ingredient.id, 'NL_HEO');
      verifyNever(() => mockVision.detectImageLabels(
            imagePath: any(named: 'imagePath'),
            hintName: any(named: 'hintName'),
          ));
    });

    test('online scanShoppingListImage đọc giấy đi chợ viết tay qua Gemini Vision OCR',
        () async {
      final gateway = AiGatewayService(
        overrideProxyUrl: '',
        overrideApiKey: '',
        firebaseTextRunner: ({
          required model,
          required systemPrompt,
          required history,
          required prompt,
          image,
          required jsonMode,
        }) async {
          return '{"raw_text":"2 bó rau muống\\n1kg thịt ba chỉ heo","items":[{"raw_line":"2 bó rau muống","name":"rau muống","quantity":2,"unit":"bó"},{"raw_line":"1kg thịt ba chỉ heo","name":"thịt ba chỉ heo","quantity":1,"unit":"kg"}]}';
        },
      );

      final repo = OnDeviceAiRepositoryImpl(
        visionEngine: mockVision,
        ingredientRepository: mockIngRepo,
        localDb: localDb,
        aiGateway: gateway,
        connectivityService: _OnlineConn(),
      );

      final result = await repo.scanShoppingListImage(
        imagePath: 'note.jpg',
        imageBytes: Uint8List.fromList([5, 6, 7]),
      );

      expect(result.isCloudAi, isTrue);
      expect(result.extractedItems, hasLength(2));
      expect(
        result.matchedIngredients.map((m) => m.ingredient.id),
        containsAll(['NL_RAU', 'NL_HEO']),
      );
    });

    test('offline hoặc forceOffline tự chuyển sang ML Kit On-Device', () async {
      when(() => mockVision.detectImageLabels(
            imagePath: 'photo.jpg',
            hintName: any(named: 'hintName'),
          )).thenAnswer(
        (_) async => const [RawMlLabel(label: 'Pork', confidence: 0.9)],
      );

      final gateway = AiGatewayService(
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
      );
      final repo = OnDeviceAiRepositoryImpl(
        visionEngine: mockVision,
        ingredientRepository: mockIngRepo,
        localDb: localDb,
        aiGateway: gateway,
        connectivityService: _OfflineConn(),
      );

      final result = await repo.analyzeIngredientImage(
        imagePath: 'photo.jpg',
        imageBytes: Uint8List.fromList([1, 2, 3]),
      );

      expect(result.isCloudAi, isFalse);
      expect(result.engineName, contains('ML Kit'));
      expect(result.matchedIngredients.first.ingredient.id, 'NL_HEO');
    });

    test('IngredientSemanticMatcher khớp trực tiếp tên tiếng Việt không dấu', () {
      const matcher = IngredientSemanticMatcher();
      final matched = matcher.matchByDetectedLabels(
        const [
          DetectedLabelEntity(
            label: 'Unknown',
            vietnameseName: 'Thịt ba chỉ heo',
            confidence: 0.95,
          ),
        ],
        catalog,
      );
      expect(matched.first.ingredient.id, 'NL_HEO');
    });
  });

  group('Bếp AI (RAG lọc chợ/sạp mở, chuẩn hóa số lượng, lịch sử & khẩu vị)', () {
    test('parseSuggestedCartQuantity chuẩn hóa định lượng theo đơn vị bán', () {
      expect(
        AiRemoteDataSource.parseSuggestedCartQuantity('500g', 'Vỉ 500g'),
        1.0,
      );
      expect(
        AiRemoteDataSource.parseSuggestedCartQuantity('1kg', '500g'),
        2.0,
      );
      expect(
        AiRemoteDataSource.parseSuggestedCartQuantity('300', 'Kg'),
        1.0,
      );
      expect(
        AiRemoteDataSource.parseSuggestedCartQuantity('2', 'Bó'),
        2.0,
      );
    });

    test('RAG lọc sạp tạm nghỉ, hết hàng và bơm khẩu vị dị ứng + giỏ hàng vào prompt',
        () async {
      final db = _MockFirestore();
      final dishesCol = _MockColRef();
      final ingsCol = _MockColRef();
      final stallsCol = _MockColRef();

      when(() => db.collection('dishes')).thenReturn(dishesCol);
      when(() => dishesCol.limit(25)).thenReturn(dishesCol);
      when(() => dishesCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('MA01', {'ma_mon_an': 'MA01', 'ten_mon_an': 'Gà kho sả'}),
          ]));

      when(() => db.collection('stalls')).thenReturn(stallsCol);
      when(() => stallsCol.limit(20)).thenReturn(stallsCol);
      when(() => stallsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('GH_OPEN', {
              'ten_gian_hang': 'Sạp Mở Cửa',
              'tinh_trang': 'dang_mo_cua',
              'ma_cho': 'DN01',
              'vi_tri': 'Chợ Hàn • A1',
            }),
            _docSnap('GH_CLOSED', {
              'ten_gian_hang': 'Sạp Tạm Nghỉ',
              'tinh_trang': 'tam_nghi',
              'ma_cho': 'DN01',
            }),
          ]));

      when(() => db.collection('ingredients')).thenReturn(ingsCol);
      when(() => ingsCol.limit(40)).thenReturn(ingsCol);
      when(() => ingsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('NL_OPEN', {
              'ten_nguyen_lieu': 'Đùi gà tươi',
              'ma_gian_hang': 'GH_OPEN',
              'ma_cho': 'DN01',
              'so_luong_ban': 8,
              'gia_cuoi': 48000,
              'don_vi': 'Vỉ 500g',
            }),
            _docSnap('NL_ZERO', {
              'ten_nguyen_lieu': 'Cá hết hàng',
              'ma_gian_hang': 'GH_OPEN',
              'ma_cho': 'DN01',
              'so_luong_ban': 0,
              'gia_cuoi': 50000,
            }),
            _docSnap('NL_CLOSED', {
              'ten_nguyen_lieu': 'Thịt sạp đóng cửa',
              'ma_gian_hang': 'GH_CLOSED',
              'ma_cho': 'DN01',
              'so_luong_ban': 5,
              'gia_cuoi': 70000,
            }),
          ]));

      String? capturedPrompt;
      final ds = AiRemoteDataSource(
        firestore: db,
        firebaseAiRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async {
          capturedPrompt = systemPrompt;
          return '{"response_type":"suggestions","message":"Gợi ý Đùi gà kho sả","suggestions":{"mon_an":[{"ma_mon_an":"MA01","ten_mon_an":"Gà kho sả"}],"nguyen_lieu":[{"ma_nguyen_lieu":"NL_OPEN","ten_nguyen_lieu":"Đùi gà tươi","dinh_luong":"500g"}]}}';
        },
      );

      final reply = await ds.sendMessage(
        message: 'Gợi ý món tối',
        marketId: 'DN01',
        marketName: 'Chợ Hàn',
        cartItems: const ['Trứng gà ta'],
        dietaryProfile: const AiDietaryProfile(
          servings: 3,
          dietMode: 'eat_clean',
          allergies: ['Tôm cua'],
        ),
      );

      expect(capturedPrompt, contains('Đùi gà tươi'));
      expect(capturedPrompt, isNot(contains('Cá hết hàng')));
      expect(capturedPrompt, isNot(contains('Thịt sạp đóng cửa')));
      expect(capturedPrompt, contains('Tôm cua'));
      expect(capturedPrompt, contains('Trứng gà ta'));
      expect(reply.sourceLabel, AiSourceChannel.firebaseAiLogic.displayLabel);
      expect(reply.ingredients.single.stallPosition, 'Chợ Hàn • A1');
    });

    test('AiChatRepositoryImpl & HomeCubit lưu/khôi phục phiên chat và tạo chat mới',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.getInstance();
      final localDb = LocalDatabaseService(
        databaseFactory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      await localDb.database;

      final mockCart = _MockCartRepository();
      when(() => mockCart.getCart()).thenAnswer(
        (_) async => const CartSnapshotEntity(
          cartId: 'c1',
          items: [
            CartItemEntity(
              id: 'i1',
              ingredientId: 'NL02',
              stallId: 'GH01',
              stallName: 'Sạp A',
              ingredientName: 'Trứng gà ta',
              price: 32000,
              quantity: 1,
            ),
          ],
        ),
      );

      final ds = AiRemoteDataSource(
        firebaseAiRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async {
          return '{"response_type":"text","message":"Đã gợi ý món ngon với hành lá!"}';
        },
      );

      final repo = AiChatRepositoryImpl(
        remoteDataSource: ds,
        localDb: localDb,
        connectivityService: _OnlineConn(),
      );

      final cubit = HomeCubit(
        sendAiMessageUseCase: SendAiMessageUseCase(repo),
        aiChatRepository: repo,
        cartRepository: mockCart,
        localStorageService: storage,
      );

      await cubit.updateDietaryProfile(
        const AiDietaryProfile(servings: 5, allergies: ['Đậu phộng']),
      );
      await cubit.sendMessage(
        'Tủ lạnh có trứng, nấu gì?',
        imageBytes: Uint8List.fromList([9, 8, 7]),
        imageMimeType: 'image/png',
      );

      expect(cubit.state.chatMessages.any((m) => m.attachedImageBytes != null), isTrue);
      expect(cubit.state.chatSessions, isNotEmpty);

      final savedSessionId = cubit.state.conversationId!;
      await cubit.startNewConversation();
      expect(cubit.state.conversationId, isNull);
      expect(cubit.state.history, isEmpty);

      await cubit.loadConversation(savedSessionId);
      expect(cubit.state.conversationId, savedSessionId);
      expect(cubit.state.history, hasLength(2));

      await cubit.close();
      await localDb.close();
    });
  });
}
