import 'package:dio/dio.dart';
import 'package:dngo/core/models/llm_chat_models.dart';
import 'package:dngo/core/services/accessibility_service.dart';
import 'package:dngo/core/services/address_book_service.dart';
import 'package:dngo/core/services/chat_ai_service.dart';
import 'package:dngo/core/services/geocoding_service.dart';
import 'package:dngo/core/services/llm_chatbot_service.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/core/services/location_service.dart';
import 'package:dngo/core/widgets/shimmer_skeleton.dart';
import 'package:dngo/feature/buyer/home/data/datasources/ai_remote_datasource.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockDio extends Mock implements Dio {}

class _MockLlmChatbotService extends Mock implements LlmChatbotService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocationService & GeocodingService Routing', () {
    test('findNearestMarket chọn đúng chợ gần nhất ở TP.HCM & Đà Nẵng', () {
      // Gần Chợ Bến Thành (C01)
      final hcm = LocationService.findNearestMarket(10.7750, 106.7000);
      expect(hcm.marketId, 'C01');
      expect(hcm.distanceKm, lessThan(2.0));

      // Gần Chợ Hàn (DN01)
      final choHan = LocationService.findNearestMarket(16.0700, 108.2230);
      expect(choHan.marketId, 'DN01');

      // Gần Chợ Bắc Mỹ An (DN02)
      final bacMyAn = LocationService.findNearestMarket(16.0460, 108.2430);
      expect(bacMyAn.marketId, 'DN02');
    });

    test('getCurrentPosition trả về lỗi rõ ràng khi GPS tắt hoặc bị từ chối', () async {
      final gpsOff = LocationService(
        isLocationServiceEnabled: () async => false,
      );
      final resOff = await gpsOff.getCurrentPosition();
      expect(resOff.isSuccess, isFalse);
      expect(resOff.errorMessage, contains('GPS'));

      final denied = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
      );
      final resDenied = await denied.getCurrentPosition();
      expect(resDenied.isSuccess, isFalse);
      expect(resDenied.errorMessage, contains('quyền'));

      final okService = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.whileInUse,
        getCurrentPoint: () async =>
            const LocationPoint(lat: 10.7769, lng: 106.7009, accuracy: 8.5),
      );
      final resOk = await okService.getCurrentPosition();
      expect(resOk.isSuccess, isTrue);
      expect(resOk.point!.lat, closeTo(10.7769, 0.0001));
    });

    test('fetchRoute giải mã đúng OSRM GeoJSON [lng, lat] -> LatLng(lat, lng)', () async {
      final mockDio = _MockDio();
      when(() => mockDio.get<dynamic>(
            any(),
            options: any(named: 'options'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ''),
          statusCode: 200,
          data: {
            'code': 'Ok',
            'routes': [
              {
                'distance': 3450.0,
                'duration': 540.0,
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [106.6980, 10.7725],
                    [106.7010, 10.7760],
                    [106.7050, 10.7805],
                  ],
                },
              }
            ],
          },
        ),
      );

      final geo = GeocodingService(dio: mockDio);
      final route = await geo.fetchRoute(
        startLat: 10.7725,
        startLng: 106.6980,
        endLat: 10.7805,
        endLng: 106.7050,
      );

      expect(route.isRealRoadRoute, isTrue);
      expect(route.points.length, 3);
      expect(route.points.first, const LatLng(10.7725, 106.6980));
      expect(route.points.last, const LatLng(10.7805, 106.7050));
      expect(route.distanceKm, 3.5);
      expect(route.durationMinutes, 9);
    });

    test('fetchRoute fallback sang Haversine khi OSRM lỗi mạng', () async {
      final mockDio = _MockDio();
      when(() => mockDio.get<dynamic>(
            any(),
            options: any(named: 'options'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ''),
          type: DioExceptionType.connectionTimeout,
        ),
      );

      final geo = GeocodingService(dio: mockDio);
      final route = await geo.fetchRoute(
        startLat: 10.7725,
        startLng: 106.6980,
        endLat: 10.7900,
        endLng: 106.7100,
      );

      expect(route.isRealRoadRoute, isFalse);
      expect(route.points.length, 2);
      expect(route.distanceKm, greaterThan(1.0));
      expect(route.durationMinutes, greaterThanOrEqualTo(5));
    });

    test('searchAddress gửi countrycodes=vn & accept-language=vi', () async {
      final mockDio = _MockDio();
      Map<String, dynamic>? capturedParams;
      when(() => mockDio.get<dynamic>(
            any(),
            queryParameters: any(named: 'queryParameters'),
            options: any(named: 'options'),
          )).thenAnswer((invocation) async {
        capturedParams =
            invocation.namedArguments[#queryParameters] as Map<String, dynamic>?;
        return Response(
          requestOptions: RequestOptions(path: ''),
          statusCode: 200,
          data: [
            {
              'display_name': '120 Lê Lợi, Bến Thành, Quận 1, TP.HCM',
              'lat': '10.7731',
              'lon': '106.6992',
            }
          ],
        );
      });

      final geo = GeocodingService(dio: mockDio);
      final results = await geo.searchAddress(
        '120 Lê Lợi',
        nearMarket: kMarketCoordinates['C01'],
      );

      expect(results.length, 1);
      expect(capturedParams?['countrycodes'], 'vn');
      expect(capturedParams?['accept-language'], 'vi');
      expect(capturedParams?['viewbox'], isNotNull);
    });

    test('buildGoogleMapsDirUrl ưu tiên lat,lng và fallback sang địa chỉ chữ', () {
      final gpsUrl = GeocodingService.buildGoogleMapsDirUrl(
        lat: 10.7731,
        lng: 106.6992,
        fallbackAddress: 'Quận 1, TP.HCM',
      );
      expect(gpsUrl, contains('destination=10.7731%2C106.6992'));
      expect(gpsUrl, contains('travelmode=driving'));

      final textUrl = GeocodingService.buildGoogleMapsDirUrl(
        fallbackAddress: '120 Lê Lợi, Quận 1',
      );
      expect(textUrl, contains('maps/dir'));
      expect(textUrl, contains('destination=120'));
    });
  });

  group('AddressBookService & AccessibilityService', () {
    late LocalStorageService storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.getInstance();
      await storage.clear();
    });

    test('AddressBookService lưu, tải lại, đổi active và xóa địa chỉ', () async {
      final book = AddressBookService(localStorage: storage);
      await book.saveAddress(
        const SavedAddress(
          id: 'home_1',
          label: 'Nhà riêng',
          address: '45 Nguyễn Huệ, Quận 1',
          lat: 10.774,
          lng: 106.703,
          marketId: 'C01',
        ),
      );
      await book.saveAddress(
        const SavedAddress(
          id: 'work_1',
          label: 'Công ty',
          address: '20 Bạch Đằng, Hải Châu',
          lat: 16.069,
          lng: 108.225,
          marketId: 'DN01',
        ),
      );

      expect(book.addressesNotifier.value.length, 2);
      expect(book.activeAddressNotifier.value?.id, 'work_1');

      // Reload sang instance mới để xác nhận persist thật
      final reloaded = AddressBookService(localStorage: storage);
      final list = await reloaded.loadAddresses();
      expect(list.length, 2);
      expect(reloaded.getActiveAddress()?.id, 'work_1');

      await reloaded.deleteAddress('work_1');
      expect(reloaded.addressesNotifier.value.length, 1);
      expect(reloaded.getActiveAddress()?.id, 'home_1');
    });

    test('AccessibilityService bật/tắt chế độ chữ to và lưu bền vững', () async {
      final acc = AccessibilityService(localStorage: storage);
      expect(acc.isLargeTextEnabled, isFalse);
      expect(acc.textScaleFactor, 1.0);

      await acc.setLargeTextEnabled(true);
      expect(acc.largeTextNotifier.value, isTrue);
      expect(acc.textScaleFactor, closeTo(1.18, 0.001));

      final accReloaded = AccessibilityService(localStorage: storage);
      expect(accReloaded.isLargeTextEnabled, isTrue);
    });
  });

  group('ChatAIService Smart Budget & Dietary Parsing', () {
    test('extractBudgetVnd nhận diện đúng k, nghìn, chấm ngàn, plain VND', () {
      expect(ChatAIService.extractBudgetVnd('Gợi ý thực đơn dưới 150k'), 150000);
      expect(ChatAIService.extractBudgetVnd('Mua đồ ăn 4 người khoảng 200 nghìn'), 200000);
      expect(ChatAIService.extractBudgetVnd('Mâm cơm 120.000đ'), 120000);
      expect(ChatAIService.extractBudgetVnd('Ngân sách 1 triệu đi tiệc'), 1000000);
      expect(ChatAIService.extractBudgetVnd('Nấu bữa tối 4 người'), isNull);
    });

    test('extractServings & detectDietaryGoal nhận diện đúng ngữ cảnh tiếng Việt', () {
      expect(ChatAIService.extractServings('Thực đơn giảm cân 4 người dưới 150k'), 4);
      expect(ChatAIService.extractServings('Bữa cơm gia đình cuối tuần'), 4);
      expect(
        ChatAIService.detectDietaryGoal('Thực đơn eat clean giảm cân cho 2 người'),
        'giam_can',
      );
      expect(ChatAIService.detectDietaryGoal('Hôm nay ăn chay thanh đạm'), 'an_chay');
      expect(ChatAIService.detectDietaryGoal('Nấu lẩu hải sản cuối tuần'), 'lau_tiec');
      expect(ChatAIService.detectDietaryGoal('Món xào nhanh 15 phút'), 'nhanh');
    });
  });

  group('ShimmerSkeleton Widgets', () {
    testWidgets('ShimmerListSkeleton và ShimmerGridSkeleton render mượt và dispose sạch',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ShimmerListSkeleton(itemCount: 2),
                  ShimmerGridSkeleton(itemCount: 2),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ShimmerBox), findsWidgets);
    });
  });

  group('AiRemoteDataSource Firebase AI Logic', () {
    test('sử dụng Firebase AI Logic khi bật và parse JSON gợi ý món + nguyên liệu',
        () async {
      final mockFallback = _MockLlmChatbotService();
      final ds = AiRemoteDataSource(
        fallbackService: mockFallback,
        firebaseAiRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async =>
            '{"response_type":"suggestions","message":"Gợi ý canh chua cá lóc 120k","suggestions":{"mon_an":[{"ma_mon_an":"MA01","ten_mon_an":"Canh chua cá lóc","hinh_anh":""}],"nguyen_lieu":[{"ma_nguyen_lieu":"NL01","ten_nguyen_lieu":"Cá lóc đồng","don_vi":"kg","dinh_luong":"1"}]}}',
      );

      final res = await ds.sendMessage(message: 'Nấu canh chua dưới 150k');

      expect(res.responseType, 'suggestions');
      expect(res.reply, contains('canh chua'));
      expect(res.dishes.single.title, 'Canh chua cá lóc');
      expect(res.ingredients.single.name, 'Cá lóc đồng');
      expect(res.sessionId, startsWith('firebase_ai_'));
      verifyNever(() => mockFallback.sendMessage(
            message: any(named: 'message'),
            sessionId: any(named: 'sessionId'),
            history: any(named: 'history'),
          ));
    });

    test('tự fallback sang Firestore Smart Engine khi Firebase AI Logic chưa bật hoặc lỗi',
        () async {
      final mockFallback = _MockLlmChatbotService();
      when(() => mockFallback.sendMessage(
            message: any(named: 'message'),
            sessionId: any(named: 'sessionId'),
            history: any(named: 'history'),
          )).thenAnswer(
        (_) async => const LlmChatResponse(
          reply: 'Gợi ý từ Firestore Smart Engine',
          sessionId: 'fallback_1',
          responseType: 'suggestions',
        ),
      );

      final ds = AiRemoteDataSource(
        fallbackService: mockFallback,
        firebaseAiRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async =>
            throw Exception('Firebase AI Logic API chưa kích hoạt'),
      );

      final res = await ds.sendMessage(message: 'Thực đơn giảm cân');

      expect(res.sessionId, 'fallback_1');
      expect(res.reply, contains('Firestore Smart Engine'));
    });
  });
}
