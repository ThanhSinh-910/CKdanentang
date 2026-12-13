import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/app_config.dart';
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import '../models/chat_ai_model.dart';
import '../utils/app_logger.dart';
import '../utils/price_formatter.dart';
import 'api_service.dart';

class ChatAIService {
  final ApiService? _apiService;
  final FirebaseFirestore? _injectedFirestore;

  ChatAIService({
    ApiService? apiService,
    FirebaseFirestore? firestore,
  })  : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null),
        _injectedFirestore = firestore;

  bool get _useFirestore =>
      _injectedFirestore != null || FirebaseBootstrap.isInitialized;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// Phân tích ngân sách (VNĐ) từ câu hỏi tiếng Việt (vd: "150k", "dưới 200 nghìn", "120.000đ").
  static int? extractBudgetVnd(String query) {
    final normalized = query.toLowerCase();

    final trMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:tr|triệu|trieu)\b',
    ).firstMatch(normalized);
    if (trMatch != null) {
      final val = double.tryParse(trMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000000).round();
    }

    final kMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:k|nghìn|nghin|ngàn|ngan)\b',
    ).firstMatch(normalized);
    if (kMatch != null) {
      final val = double.tryParse(kMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000).round();
    }

    final dotMatch = RegExp(r'(\d{1,3}(?:[.,]\d{3})+)').firstMatch(normalized);
    if (dotMatch != null) {
      final digits = dotMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '');
      final val = int.tryParse(digits);
      if (val != null && val >= 10000) return val;
    }

    final plainMatch = RegExp(r'\b(\d{5,7})\b').firstMatch(normalized);
    if (plainMatch != null) {
      return int.tryParse(plainMatch.group(1)!);
    }

    return null;
  }

  /// Phân tích số người ăn từ câu hỏi (vd: "4 người", "2 suất", "gia đình").
  static int? extractServings(String query) {
    final normalized = query.toLowerCase();
    final match = RegExp(
      r'(\d{1,2})\s*(?:người|nguoi|suất|suat|khẩu phần|khau phan|phần|phan)',
    ).firstMatch(normalized);
    if (match != null) {
      final count = int.tryParse(match.group(1)!);
      if (count != null && count >= 1 && count <= 20) return count;
    }
    if (normalized.contains('gia đình') || normalized.contains('gia dinh')) {
      return 4;
    }
    return null;
  }

  /// Nhận diện mục tiêu bữa ăn: 'giam_can', 'an_chay', 'lau_tiec', 'nhanh'.
  static String? detectDietaryGoal(String query) {
    final q = query.toLowerCase();
    if (_containsAny(q, const [
      'giảm cân',
      'giam can',
      'healthy',
      'eat clean',
      'ít dầu',
      'it dau',
      'salad',
      'ức gà',
      'uc ga',
      'calo',
    ])) {
      return 'giam_can';
    }
    if (_containsAny(q, const [
      'ăn chay',
      'an chay',
      'đồ chay',
      'do chay',
      'thuần chay',
      'thanh đạm',
    ])) {
      return 'an_chay';
    }
    if (_containsAny(q, const [
      'lẩu',
      'lau',
      'tiệc',
      'tiec',
      'cuối tuần',
      'cuoi tuan',
      'nướng',
      'nuong',
    ])) {
      return 'lau_tiec';
    }
    if (_containsAny(q, const [
      'nhanh',
      '15 phút',
      '15 phut',
      'bận rộn',
      'ban ron',
      'đơn giản',
      'don gian',
    ])) {
      return 'nhanh';
    }
    return null;
  }

  static bool _containsAny(String source, List<String> terms) =>
      terms.any(source.contains);

  /// Gửi tin nhắn chat đến AI (khi bật Firebase: gợi ý thông minh trực tiếp từ Cloud Firestore `dishes` + `ingredients`)
  Future<ChatAIResponse> sendMessage({
    required String message,
    String? conversationId,
    List<Map<String, dynamic>> history = const [],
  }) async {
    if (_useFirestore) {
      return _answerWithFirestore(
        message: message,
        conversationId:
            conversationId ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
      );
    }

    try {
      final body = {
        'message': message,
        if (conversationId != null) 'conversation_id': conversationId,
        if (history.isNotEmpty) 'history': history,
      };

      if (AppConfig.enableApiLogging) {
        AppLogger.info(
          '🔍 [ChatAIService] Sending message (conversationId: $conversationId)',
        );
      }

      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.post(
        '/chat/chat',
        data: body,
      );

      final result = ChatAIResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      if (AppConfig.enableApiLogging) {
        AppLogger.info(
          '✅ [ChatAIService] Chat response received: ${result.conversationId}',
        );
      }
      return result;
    } catch (e) {
      AppLogger.error('❌ [ChatAIService] Error', e);
      rethrow;
    }
  }

  Future<ChatAIResponse> _answerWithFirestore({
    required String message,
    required String conversationId,
  }) async {
    try {
      final query = message.trim().toLowerCase();
      final budgetVnd = extractBudgetVnd(query);
      final servings = extractServings(query);
      final goal = detectDietaryGoal(query);

      final tokens = query
          .split(RegExp(r'[\s,.;!?]+'))
          .where((t) => t.length >= 2)
          .toList();

      final dishSnap = await _firestore.collection('dishes').limit(40).get();
      final ingSnap =
          await _firestore.collection('ingredients').limit(65).get();
      final stallSnap = await _firestore.collection('stalls').limit(20).get();

      final stallsById = <String, Map<String, dynamic>>{
        for (final doc in stallSnap.docs) doc.id: doc.data(),
      };

      final allDishes = dishSnap.docs.map((d) {
        final raw = Map<String, dynamic>.from(d.data());
        raw['ma_mon_an'] = (raw['ma_mon_an'] ?? d.id).toString();
        return raw;
      }).toList();

      final allIngs = ingSnap.docs.map((d) {
        final raw = Map<String, dynamic>.from(d.data());
        raw['ma_nguyen_lieu'] = (raw['ma_nguyen_lieu'] ?? d.id).toString();
        return raw;
      }).toList();

      final scoredDishes = allDishes.map((d) {
        final text =
            '${d['ten_mon_an'] ?? ''} ${d['so_che'] ?? ''} ${d['cach_lam'] ?? ''}'
                .toLowerCase();
        var score = tokens.where(text.contains).length * 3;
        if (goal == 'giam_can' &&
            _containsAny(text, ['gà', 'cá', 'rau', 'canh', 'hấp', 'luộc', 'salad'])) {
          score += 4;
        } else if (goal == 'an_chay' &&
            _containsAny(text, ['rau', 'đậu', 'nấm', 'chay', 'củ', 'canh'])) {
          score += 4;
        } else if (goal == 'lau_tiec' &&
            _containsAny(text, ['lẩu', 'nướng', 'bò', 'tôm', 'hải sản', 'nấm'])) {
          score += 4;
        } else if (goal == 'nhanh' &&
            _containsAny(text, ['xào', 'trứng', 'canh', 'chiên', 'luộc'])) {
          score += 3;
        }
        return (item: d, score: score);
      }).toList()
        ..sort((a, b) => b.score.compareTo(a.score));

      final matchedDishes = (scoredDishes.any((e) => e.score > 0)
              ? scoredDishes.where((e) => e.score > 0)
              : scoredDishes)
          .take(3)
          .map((e) => e.item)
          .toList();

      final scoredIngs = allIngs.map((i) {
        final text =
            '${i['ten_nguyen_lieu'] ?? ''} ${i['ten_nhom_nguyen_lieu'] ?? ''}'
                .toLowerCase();
        var score = tokens.where(text.contains).length * 3;
        if (goal == 'giam_can') {
          if (_containsAny(text, ['ức gà', 'cá hồi', 'cá', 'rau', 'cải', 'cà chua', 'bông cải'])) {
            score += 4;
          }
          if (_containsAny(text, ['ba chỉ', 'mỡ', 'xúc xích'])) {
            score -= 2;
          }
        } else if (goal == 'an_chay') {
          if (_containsAny(text, ['thịt', 'bò', 'heo', 'gà', 'tôm', 'cá'])) {
            score -= 5;
          }
          if (_containsAny(text, ['rau', 'nấm', 'đậu', 'củ', 'cà'])) {
            score += 5;
          }
        } else if (goal == 'lau_tiec' &&
            _containsAny(text, ['bò', 'tôm', 'nấm', 'rau', 'mực', 'thịt'])) {
          score += 4;
        }
        final price = _parseNum(i['gia_cuoi'] ?? i['gia_goc']);
        return (item: i, score: score, price: price);
      }).toList()
        ..sort((a, b) {
          final cmp = b.score.compareTo(a.score);
          if (cmp != 0) return cmp;
          return a.price.compareTo(b.price);
        });

      List<Map<String, dynamic>> matchedIngs = [];
      double estimatedTotal = 0;

      if (budgetVnd != null && scoredIngs.isNotEmpty) {
        final targetCount = (servings != null && servings >= 4) ? 5 : 4;
        for (final candidate in scoredIngs) {
          if (matchedIngs.length >= targetCount) break;
          if (candidate.price <= 0) continue;
          if (estimatedTotal + candidate.price <= budgetVnd) {
            matchedIngs.add(candidate.item);
            estimatedTotal += candidate.price;
          }
        }
        if (matchedIngs.isEmpty) {
          final cheapest = List.of(scoredIngs)
            ..sort((a, b) => a.price.compareTo(b.price));
          for (final candidate in cheapest.take(3)) {
            matchedIngs.add(candidate.item);
            estimatedTotal += candidate.price;
          }
        }
      } else {
        final chosen = (scoredIngs.any((e) => e.score > 0)
                ? scoredIngs.where((e) => e.score > 0)
                : scoredIngs)
            .take(4)
            .toList();
        matchedIngs = chosen.map((e) => e.item).toList();
        for (final c in chosen) {
          estimatedTotal += c.price;
        }
      }

      final monAnSuggestions = matchedDishes
          .map((d) => MonAnSuggestion(
                maMonAn: (d['ma_mon_an'] ?? '').toString(),
                tenMonAn: (d['ten_mon_an'] ?? 'Món ngon DNGO').toString(),
                hinhAnh: (d['hinh_anh'] ?? '').toString(),
              ))
          .toList();

      final nguyenLieuSuggestions = matchedIngs.map((i) {
        final maNl = (i['ma_nguyen_lieu'] ?? '').toString();
        final stallId =
            (i['ma_gian_hang'] ?? i['stall_id'] ?? 'GH01').toString();
        final stall = stallsById[stallId];
        final price = (i['gia_cuoi'] ?? i['gia_goc'] ?? 0).toString();
        final donVi = (i['don_vi'] ?? 'Phần').toString();

        return NguyenLieuSuggestion(
          maNguyenLieu: maNl,
          tenNguyenLieu: (i['ten_nguyen_lieu'] ?? '').toString(),
          donVi: donVi,
          dinhLuong: '1',
          hinhAnh: i['hinh_anh']?.toString(),
          gianHangSuggest: GianHangSuggest(
            maGianHang: stallId,
            tenGianHang:
                (stall?['ten_gian_hang'] ?? 'Gian hàng DNGO').toString(),
            viTri: (stall?['vi_tri'] ?? 'Chợ Bến Thành').toString(),
            gia: price,
            donViBan: donVi,
            soLuong: 1,
          ),
          actions: NguyenLieuActions(
            canViewDetail: true,
            canAddToCart: true,
            detailEndpoint: '/api/buyer/nguyen-lieu/$maNl',
            addToCartEndpoint: '/api/buyer/cart/items',
          ),
        );
      }).toList();

      final goalLabel = switch (goal) {
        'giam_can' => 'Eat Clean / Giảm cân',
        'an_chay' => 'Thanh đạm / Ăn chay',
        'lau_tiec' => 'Lẩu & Tụ họp cuối tuần',
        'nhanh' => 'Nấu nhanh 15 phút',
        _ => null,
      };

      final dishNames =
          monAnSuggestions.map((d) => '• ${d.tenMonAn}').join('\n');
      final ingNames = nguyenLieuSuggestions
          .map((n) =>
              '• ${n.tenNguyenLieu} (${PriceFormatter.formatPrice(double.tryParse(n.gianHangSuggest?.gia ?? '0') ?? 0)}/${n.donVi ?? 'Phần'})')
          .join('\n');

      final replyText = StringBuffer()
        ..writeln('Chào bạn! Mình đã lọc trực tiếp nguyên liệu tươi tại chợ DNGO:');

      if (servings != null || budgetVnd != null || goalLabel != null) {
        final specs = <String>[
          if (goalLabel != null) 'Chế độ: $goalLabel',
          if (servings != null) 'Khẩu phần: $servings người',
          if (budgetVnd != null)
            'Ngân sách tối đa: ${PriceFormatter.formatPrice(budgetVnd.toDouble())}',
        ];
        replyText.writeln('🎯 ${specs.join(' • ')}');
      }

      if (monAnSuggestions.isNotEmpty) {
        replyText
          ..writeln()
          ..writeln('🍲 **Gợi ý món ngon phù hợp:**')
          ..writeln(dishNames);
      }

      if (nguyenLieuSuggestions.isNotEmpty) {
        replyText
          ..writeln()
          ..writeln('🥬 **Giỏ nguyên liệu đề xuất (bấm + để thêm vào giỏ):**')
          ..writeln(ingNames)
          ..writeln(
            '💰 Tổng dự kiến: **${PriceFormatter.formatPrice(estimatedTotal)}**${budgetVnd != null ? ' (vừa ngân sách)' : ''}',
          );
      }

      return ChatAIResponse(
        success: true,
        responseType: 'suggestions',
        message: replyText.toString().trim(),
        suggestions: ChatSuggestions(
          monAn: monAnSuggestions,
          nguyenLieu: nguyenLieuSuggestions,
        ),
        conversationId: conversationId,
      );
    } catch (e) {
      AppLogger.warning('⚠️ [ChatAIService] Firestore AI fallback: $e');
      return ChatAIResponse(
        success: true,
        responseType: 'text',
        message:
            'Chào bạn! Hôm nay chợ đang có nhiều nguyên liệu tươi như thịt ba chỉ bò Úc, tôm sú sống, cá hồi và rau củ sạch. Bạn có thể hỏi "Thực đơn giảm cân 150k cho 2 người" để mình tính giỏ nguyên liệu ngay nhé!',
        conversationId: conversationId,
      );
    }
  }

  static double _parseNum(dynamic raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}
