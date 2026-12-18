import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dngo/core/error/app_exception.dart';
import 'package:dngo/core/services/admin_ai_service.dart';
import 'package:dngo/core/services/ai_gateway_service.dart';
import 'package:dngo/core/services/dispute_service.dart';
import 'package:dngo/core/services/seller_ai_service.dart';
import 'package:dngo/feature/admin/dispute/presentation/screen/admin_dispute_screen.dart';
import 'package:dngo/feature/admin/home/presentation/cubit/admin_home_state.dart';
import 'package:dngo/feature/admin/home/presentation/widgets/admin_ai_executive_card.dart';
import 'package:dngo/feature/seller/home/presentation/cubit/home_state.dart';
import 'package:dngo/feature/seller/home/presentation/widgets/seller_ai_advisor_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ignore_for_file: subtype_of_sealed_class
class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockColRef extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _MockQuerySnap extends Mock
    implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnap extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class _MockDisputeService extends Mock implements DisputeService {}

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
  group('SellerAiService (4 tính năng AI cho Tiểu thương)', () {
    test('analyzeProductImage nhận diện ảnh bytes & khớp nhóm/đơn vị bán',
        () async {
      AiImageInput? capturedImage;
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
          capturedImage = image;
          return '```json\n{"suggested_name":"Cà chua Đà Lạt","suggested_group_name":"Rau cu qua","suggested_price_vnd":28000,"suggested_unit":"kg","suggested_stock":25,"freshness_quality_note":"Quả chín đỏ mọng, cuống tươi.","promo_tip":"Nhấn mạnh hàng hái sáng sớm tại vườn."}\n```';
        },
      );

      final service = SellerAiService(gateway: gateway);
      final result = await service.analyzeProductImage(
        imageBytes: Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'image/png',
        availableGroups: const ['Thịt tươi sống', 'Rau củ quả', 'Hải sản'],
        availableUnits: const ['kg', 'g', 'bó'],
      );

      expect(capturedImage, isNotNull);
      expect(capturedImage!.mimeType, 'image/png');
      expect(result.suggestedName, 'Cà chua Đà Lạt');
      expect(result.suggestedGroupName, 'Rau củ quả');
      expect(result.suggestedPriceVnd, 28000);
      expect(result.suggestedUnit, 'kg');
      expect(result.suggestedStock, 25);
      expect(result.freshnessQualityNote, contains('chín đỏ'));
      expect(result.sourceLabel, AiSourceChannel.firebaseAiLogic.displayLabel);
    });

    test(
        'suggestFlashSale chuẩn hóa mức giảm/giờ về tùy chọn hợp lệ và giới hạn theo tồn kho',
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
          return '{"discount_percent":28,"suggested_stock":12,"duration_hours":4,"reason":"Cuối giờ chiều nên giảm vừa để đẩy hết trong ngày.","promo_copy":"Xả nhanh Rau muống sạch -25% chỉ trong chiều nay!"}';
        },
      );

      final service = SellerAiService(gateway: gateway);
      final result = await service.suggestFlashSale(
        productName: 'Rau muống sạch',
        originalPrice: 20000,
        unit: 'Bó',
        currentStock: 8,
        stallName: 'Vựa Rau Chú Bảy',
        now: DateTime(2026, 12, 18, 16, 30),
      );

      expect(result.discountPercent, 25);
      expect(result.durationHours, 3);
      expect(result.suggestedStock, 8);
      expect(result.estimatedFlashPrice, 15000);
      expect(result.reason, contains('Chiều'.toLowerCase()));
      expect(result.promoCopy, isNotEmpty);
    });

    test('generateBusinessAdvice phân tích số liệu KPI thật của sạp',
        () async {
      String? capturedPrompt;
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
          capturedPrompt = prompt;
          return '{"headline":"Đơn tăng tốt nhưng cần xử lý 2 mặt hàng sắp hết","summary":"Doanh thu hôm nay đạt 1.250.000đ với 14 đơn hàng.","priority_alert":"3 đơn đang chờ xác nhận ngay.","action_items":["Xác nhận 3 đơn chờ","Nhập thêm Cà chua Đà Lạt","Chạy Flash Sale cuối ngày"]}';
        },
      );

      final service = SellerAiService(gateway: gateway);
      final advice = await service.generateBusinessAdvice(
        shopName: 'Sạp Rau Cô Tư',
        isStoreOpen: true,
        todayRevenue: 1250000,
        todayOrders: 14,
        pendingOrders: 3,
        weekRevenue: 8500000,
        weekOrders: 92,
        revenueChangePercent: 12.5,
        totalProducts: 18,
        lowStockCount: 2,
        lowStockNames: const ['Cà chua Đà Lạt', 'Hành lá'],
        holdingAmount: 450000,
        paidAmount: 8050000,
      );

      expect(capturedPrompt, contains('Sạp Rau Cô Tư'));
      expect(capturedPrompt, contains('Cà chua Đà Lạt'));
      expect(advice.headline, contains('cần xử lý'));
      expect(advice.priorityAlert, contains('3 đơn'));
      expect(advice.actionItems, hasLength(3));
    });

    test('suggestChatReplies trả về 3 câu gợi ý và ném lỗi minh bạch khi AI tắt',
        () async {
      final okGateway = AiGatewayService(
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
          return '{"replies":["Dạ rau vừa hái sáng nay rất tươi ạ!","Sạp sẽ nhặt sạch và chia túi riêng giúp bạn ngay.","Đơn đang đóng gói, khoảng 15 phút nữa giao ạ."]}';
        },
      );
      final okService = SellerAiService(gateway: okGateway);
      final res = await okService.suggestChatReplies(
        recentMessages: const [(isMe: false, text: 'Rau hôm nay tươi không sạp?')],
        peerName: 'Chị Lan',
        isSellerRole: true,
      );
      expect(res.replies, hasLength(3));

      final failGateway = AiGatewayService(
        enableFirebaseAiLogic: false,
        overrideProxyUrl: '',
        overrideApiKey: '',
      );
      final failService = SellerAiService(gateway: failGateway);
      await expectLater(
        () => failService.suggestChatReplies(
          recentMessages: const [],
          peerName: 'Chị Lan',
          isSellerRole: true,
        ),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });

  group('AdminAiService (3 tính năng AI cho Quản lý chợ)', () {
    test('generateExecutiveSummary hỗ trợ cả tóm tắt điều hành lẫn phân tích thuế',
        () async {
      String? capturedPrompt;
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
          capturedPrompt = prompt;
          return '{"headline":"Tỷ lệ thu thuế tháng 2026-12 đạt 75%","highlights":["Đã thu 15.000.000đ trên 20.000.000đ"],"risks":["Còn 2 sạp chưa hoàn thành nghĩa vụ thuế"],"recommended_actions":["Nhắc trực tiếp sạp GH02","Kiểm tra đối soát chuyển khoản"]}';
        },
      );

      final service = AdminAiService(gateway: gateway);
      final summary = await service.generateExecutiveSummary(
        marketName: 'Chợ Hàn',
        activeSellers: 24,
        lockedSellers: 1,
        ordersToday: 65,
        pendingApprovals: 2,
        openDisputes: 1,
        taxMonth: '2026-12',
        taxExpected: 20000000,
        taxCollected: 15000000,
        unpaidStallCount: 2,
        unpaidStallNames: const ['GH02 (Sạp Cá Biển)', 'GH08 (Sạp Gia Vị)'],
      );

      expect(capturedPrompt, contains('2026-12'));
      expect(capturedPrompt, contains('GH02 (Sạp Cá Biển)'));
      expect(summary.headline, contains('75%'));
      expect(summary.highlights, isNotEmpty);
      expect(summary.risks, isNotEmpty);
      expect(summary.recommendedActions, hasLength(2));
    });

    test('askMarketCopilot tổng hợp dữ liệu Firestore mock & trả lời có trích dẫn',
        () async {
      final db = _MockFirestore();
      final stallsCol = _MockColRef();
      final ordersCol = _MockColRef();
      final disputesCol = _MockColRef();
      final usersCol = _MockColRef();

      when(() => db.collection('stalls')).thenReturn(stallsCol);
      when(() => stallsCol.limit(25)).thenReturn(stallsCol);
      when(() => stallsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('GH01', {
              'ten_gian_hang': 'Sạp Cô Ba',
              'tinh_trang': 'dang_mo_cua',
            }),
            _docSnap('GH02', {
              'ten_gian_hang': 'Sạp Tạm Nghỉ',
              'tinh_trang': 'tam_nghi',
            }),
          ]));

      when(() => db.collection('orders')).thenReturn(ordersCol);
      when(() => ordersCol.limit(25)).thenReturn(ordersCol);
      when(() => ordersCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('ORD1', {'tong_tien': 185000, 'trang_thai': 'cho_xac_nhan'}),
          ]));

      when(() => db.collection('disputes')).thenReturn(disputesCol);
      when(() => disputesCol.limit(25)).thenReturn(disputesCol);
      when(() => disputesCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('DSP1', {'status': 'cho_xu_ly', 'reason': 'Cá không tươi'}),
          ]));

      when(() => db.collection('users')).thenReturn(usersCol);
      when(() => usersCol.limit(25)).thenReturn(usersCol);
      when(() => usersCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('U1', {'role': 'nguoi_ban', 'isApproved': false}),
          ]));

      String? capturedSystemPrompt;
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
          capturedSystemPrompt = systemPrompt;
          return '{"answer":"Hiện có 1 sạp hoạt động, 1 sạp tạm nghỉ, 1 khiếu nại chờ xử lý (Cá không tươi) và 1 đối tác chờ duyệt.","cited_metrics":["1 khiếu nại chờ xử lý","1 đối tác chờ duyệt"],"follow_up_questions":["Xem chi tiết đơn hàng ORD1?"]}';
        },
      );

      final service = AdminAiService(gateway: gateway, firestore: db);
      final reply = await service.askMarketCopilot(
        question: 'Hôm nay chợ có vấn đề gì cần xử lý gấp?',
        marketContextHint: 'Chợ Hàn • 18/12/2026',
      );

      expect(capturedSystemPrompt, contains('Sạp Tạm Nghỉ'));
      expect(capturedSystemPrompt, contains('Cá không tươi'));
      expect(capturedSystemPrompt, contains('185000đ'));
      expect(reply.answer, contains('khiếu nại'));
      expect(reply.citedMetrics, hasLength(2));
    });

    test('analyzeFreshFoodDispute phân tích tranh chấp tươi sống kèm ảnh đối chứng',
        () async {
      AiImageInput? capturedEvidence;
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
          capturedEvidence = image;
          return '{"severity":"cao","recommended_action":"approve_refund","recommended_refund_percent":100,"reasoning":"Ảnh cho thấy cá bị đục mắt và mềm thịt, đúng mô tả khách phản ánh.","evidence_assessment":"Ảnh chụp rõ sản phẩm và tem đơn hàng.","suggested_resolution_note":"BQL xác nhận thủy hải sản không đạt độ tươi, duyệt hoàn tiền 100% trong 2h.","buyer_message_draft":"DNGO xin lỗi và đã duyệt hoàn tiền đơn hàng cho bạn."}';
        },
      );

      final service = AdminAiService(gateway: gateway);
      final result = await service.analyzeFreshFoodDispute(
        dispute: const DisputeEntity(
          id: 'DSP_1',
          orderId: 'ORD_99',
          buyerId: 'B1',
          buyerName: 'Nguyễn Thị Hoa',
          reason: 'Thực phẩm không tươi',
          description: 'Cá giao bị mềm, có mùi',
          refundAmount: 120000,
        ),
        evidenceImageBytes: Uint8List.fromList([7, 8, 9, 10]),
      );

      expect(capturedEvidence, isNotNull);
      expect(result.severity, 'cao');
      expect(result.recommendedAction, 'approve_refund');
      expect(result.recommendedRefundPercent, 100);
      expect(result.suggestedResolutionNote, contains('100%'));
    });
  });

  group('Widget Tests Đợt 2 (Seller & Admin AI UI)', () {
    testWidgets('SellerAiAdvisorCard phân tích KPI và hiển thị khuyến nghị thật',
        (tester) async {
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
          return '{"headline":"Sạp hoạt động ổn định, cần chốt 2 đơn chờ","summary":"Doanh thu hôm nay đạt 950.000đ.","priority_alert":"Có 2 đơn hàng đang chờ xác nhận.","action_items":["Xác nhận ngay 2 đơn chờ","Bổ sung tồn kho Cà chua"]}';
        },
      );
      final sellerAi = SellerAiService(gateway: gateway);

      final sellerState = SellerHomeState.initial().copyWith(
        shopName: 'Sạp Rau Cô Tư',
        isLoading: false,
        isStoreOpen: true,
        dailyOverview: const DailyOverview(
          revenue: 950000,
          orderCount: 10,
          pendingOrderCount: 2,
        ),
        productInfo: const ProductInfo(
          totalProducts: 15,
          activeProducts: 14,
          lowStockCount: 1,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SellerAiAdvisorCard(
                state: sellerState,
                aiService: sellerAi,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Cố vấn Kinh doanh AI'), findsOneWidget);
      await tester.tap(find.text('Phân tích bằng AI'));
      await tester.pumpAndSettle();

      expect(find.text('Sạp hoạt động ổn định, cần chốt 2 đơn chờ'), findsOneWidget);
      expect(find.text('Có 2 đơn hàng đang chờ xác nhận.'), findsOneWidget);
      expect(find.text('Xác nhận ngay 2 đơn chờ'), findsOneWidget);
    });

    testWidgets('AdminAiExecutiveCard hiển thị 2 nút AI và trả báo cáo điều hành',
        (tester) async {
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
          return '{"headline":"Chợ Hàn vận hành ổn định với 38 tiểu thương","highlights":["Tỷ lệ ra đơn tăng đều trong sáng nay"],"risks":["1 khiếu nại tươi sống cần xử lý trong 2h"],"recommended_actions":["Kiểm tra ngay khiếu nại đang mở"]}';
        },
      );
      final adminAi = AdminAiService(gateway: gateway);

      const adminState = AdminHomeState(
        marketLocation: 'Chợ Hàn - Đà Nẵng',
        activeSellers: 38,
        ordersToday: 85,
        pendingApprovals: 1,
        openDisputes: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminAiExecutiveCard(
                state: adminState,
                aiService: adminAi,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Tóm tắt điều hành AI'), findsOneWidget);
      expect(find.text('Hỏi Trợ lý Chợ AI'), findsOneWidget);

      await tester.tap(find.text('Tóm tắt điều hành AI'));
      await tester.pumpAndSettle();

      expect(
        find.text('Chợ Hàn vận hành ổn định với 38 tiểu thương'),
        findsOneWidget,
      );
      expect(find.text('1. Kiểm tra ngay khiếu nại đang mở'), findsOneWidget);
    });

    testWidgets(
        'AdminDisputeScreen phân tích tranh chấp bằng AI và dùng mẫu kết luận khi duyệt hoàn tiền',
        (tester) async {
      final mockDispute = _MockDisputeService();
      when(() => mockDispute.getAllDisputes()).thenAnswer(
        (_) async => const [
          DisputeEntity(
            id: 'DSP_AI_1',
            orderId: 'ORD_77',
            buyerId: 'B1',
            buyerName: 'Lê Văn Minh',
            reason: 'Rau bị dập nát',
            description: 'Giao rau cải bị dập túi',
            refundAmount: 45000,
            status: 'cho_xu_ly',
          ),
        ],
      );
      when(() => mockDispute.resolveDispute(
            disputeId: any(named: 'disputeId'),
            approveRefund: any(named: 'approveRefund'),
            resolutionNote: any(named: 'resolutionNote'),
            compensationCode: any(named: 'compensationCode'),
          )).thenAnswer((_) async {});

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
          return '{"severity":"cao","recommended_action":"approve_refund","recommended_refund_percent":100,"reasoning":"Rau lá dễ hư hỏng khi vận chuyển, khách báo đúng hạn 2h.","evidence_assessment":"Mô tả phù hợp tình trạng hư hỏng tươi sống.","suggested_resolution_note":"BQL duyệt hoàn tiền 100% theo gợi ý thẩm định AI cho đơn #ORD_77.","buyer_message_draft":"DNGO đã hoàn tiền đơn hàng cho bạn."}';
        },
      );
      final adminAi = AdminAiService(gateway: gateway);

      await tester.pumpWidget(
        MaterialApp(
          home: AdminDisputeScreen(
            disputeService: mockDispute,
            adminAiService: adminAi,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('AI phân tích bằng chứng'));
      await tester.pumpAndSettle();

      expect(find.text('Nên duyệt hoàn tiền (100%)'), findsOneWidget);
      expect(
        find.textContaining('BQL duyệt hoàn tiền 100% theo gợi ý thẩm định AI'),
        findsOneWidget,
      );

      await tester.tap(find.text('Duyệt hoàn tiền'));
      await tester.pumpAndSettle();

      verify(() => mockDispute.resolveDispute(
            disputeId: 'DSP_AI_1',
            approveRefund: true,
            resolutionNote:
                'BQL duyệt hoàn tiền 100% theo gợi ý thẩm định AI cho đơn #ORD_77.',
            compensationCode: 'DNGO15K',
          )).called(1);
    });
  });
}
