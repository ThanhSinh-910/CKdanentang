import 'dart:convert';
import 'dart:typed_data';
import '../dependency/injection.dart';
import 'ai_gateway_service.dart';

/// Kết quả AI nhận diện ảnh sản phẩm để điền sẵn biểu mẫu cho Tiểu thương.
class SellerProductAutofillResult {
  final String suggestedName;
  final String suggestedGroupName;
  final int suggestedPriceVnd;
  final String suggestedUnit;
  final int suggestedStock;
  final String freshnessQualityNote;
  final String promoTip;
  final String sourceLabel;
  final String modelName;

  const SellerProductAutofillResult({
    required this.suggestedName,
    required this.suggestedGroupName,
    required this.suggestedPriceVnd,
    required this.suggestedUnit,
    required this.suggestedStock,
    required this.freshnessQualityNote,
    required this.promoTip,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Gợi ý Flash Sale giờ chót 1 chạm cho Tiểu thương.
class SellerFlashSaleSuggestion {
  final int discountPercent;
  final int suggestedStock;
  final int durationHours;
  final double estimatedFlashPrice;
  final String reason;
  final String promoCopy;
  final String sourceLabel;
  final String modelName;

  const SellerFlashSaleSuggestion({
    required this.discountPercent,
    required this.suggestedStock,
    required this.durationHours,
    required this.estimatedFlashPrice,
    required this.reason,
    required this.promoCopy,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Phân tích & cố vấn vận hành gian hàng cho Tiểu thương.
class SellerBusinessAdviceResult {
  final String headline;
  final String summary;
  final String priorityAlert;
  final List<String> actionItems;
  final String sourceLabel;
  final String modelName;

  const SellerBusinessAdviceResult({
    required this.headline,
    required this.summary,
    required this.priorityAlert,
    required this.actionItems,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Danh sách 3 câu trả lời nhanh gợi ý cho hội thoại chat.
class ChatQuickRepliesResult {
  final List<String> replies;
  final String sourceLabel;
  final String modelName;

  const ChatQuickRepliesResult({
    required this.replies,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Dịch vụ AI thực tế cho Tiểu thương (4 tính năng Đợt 2) dùng chung `AiGatewayService`.
class SellerAiService {
  static const List<int> allowedFlashSaleDiscounts = [15, 25, 35, 50];
  static const List<int> allowedFlashSaleHours = [1, 2, 3, 6];

  final AiGatewayService _gateway;

  SellerAiService({AiGatewayService? gateway})
      : _gateway = gateway ??
            (isDependencyRegistered<AiGatewayService>()
                ? getIt<AiGatewayService>()
                : AiGatewayService());

  /// 1. Nhận diện ảnh nguyên liệu để tự điền biểu mẫu Thêm Nguyên liệu.
  Future<SellerProductAutofillResult> analyzeProductImage({
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
    List<String> availableGroups = const [],
    List<String> availableUnits = const [
      'kg',
      'g',
      'con',
      'cái',
      'bó',
      'chục',
      'lít',
    ],
  }) async {
    final groupsText = availableGroups.isEmpty
        ? 'Rau củ quả, Thịt, Hải sản, Gia vị, Đồ khô, Trứng & Sữa'
        : availableGroups.join(', ');
    final unitsText =
        availableUnits.isEmpty ? 'kg, g, bó, cái' : availableUnits.join(', ');

    final systemPrompt = '''
Bạn là Trợ lý AI hỗ trợ Tiểu thương chợ truyền thống Việt Nam DNGO.
Nhiệm vụ: Quan sát ảnh nguyên liệu và trả về DUY NHẤT JSON chuẩn (không markdown):
{
  "suggested_name": "Tên nguyên liệu tiếng Việt ngắn gọn, rõ ràng",
  "suggested_group_name": "Tên nhóm phù hợp nhất trong danh sách nhóm được cung cấp",
  "suggested_price_vnd": 35000,
  "suggested_unit": "1 đơn vị hợp lệ trong danh sách đơn vị",
  "suggested_stock": 20,
  "freshness_quality_note": "Nhận xét độ tươi/chất lượng ảnh chụp (1 câu)",
  "promo_tip": "Mẹo mô tả hoặc định giá giúp bán nhanh (1 câu)"
}

Ràng buộc:
- `suggested_group_name` phải khớp hoặc gần nhất với một trong các nhóm: [$groupsText].
- `suggested_unit` phải chọn một giá trị trong: [$unitsText].
- `suggested_price_vnd` là giá bán lẻ hợp lý theo mặt bằng chợ Việt Nam (VNĐ, số nguyên dương).
- `suggested_stock` là số lượng gợi ý (> 0).
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: 'Hãy nhận diện thực phẩm trong ảnh để điền sẵn biểu mẫu bán hàng.',
      image: AiImageInput(bytes: imageBytes, mimeType: mimeType),
      jsonMode: true,
    );

    final jsonMap = _extractJsonMap(res.text);
    final rawName = (jsonMap['suggested_name'] ?? '').toString().trim();
    final rawGroup = (jsonMap['suggested_group_name'] ?? '').toString().trim();
    final rawUnit = (jsonMap['suggested_unit'] ?? '').toString().trim();
    final price = _parseInt(jsonMap['suggested_price_vnd'], fallback: 25000)
        .clamp(1000, 10000000);
    final stock =
        _parseInt(jsonMap['suggested_stock'], fallback: 10).clamp(1, 10000);
    final quality =
        (jsonMap['freshness_quality_note'] ?? '').toString().trim();
    final promo = (jsonMap['promo_tip'] ?? '').toString().trim();

    final resolvedUnit = _pickClosestOption(rawUnit, availableUnits) ??
        (availableUnits.isNotEmpty ? availableUnits.first : 'kg');
    final resolvedGroup = availableGroups.isNotEmpty
        ? (_pickClosestOption(rawGroup, availableGroups) ?? rawGroup)
        : rawGroup;

    return SellerProductAutofillResult(
      suggestedName: rawName.isNotEmpty ? rawName : 'Nguyên liệu tươi sạch',
      suggestedGroupName: resolvedGroup,
      suggestedPriceVnd: price,
      suggestedUnit: resolvedUnit,
      suggestedStock: stock,
      freshnessQualityNote: quality.isNotEmpty
          ? quality
          : 'Hình ảnh rõ nét, sẵn sàng hiển thị trên gian hàng.',
      promoTip: promo.isNotEmpty
          ? promo
          : 'Nhấn mạnh nguồn hàng mới về sáng nay để thu hút người mua.',
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// 2. Gợi ý Flash Sale 1 chạm theo nguyên liệu, tồn kho & khung giờ chợ.
  Future<SellerFlashSaleSuggestion> suggestFlashSale({
    required String productName,
    required double originalPrice,
    required String unit,
    int? currentStock,
    String? stallName,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final timeStr =
        '${currentTime.hour.toString().padLeft(2, '0')}:${currentTime.minute.toString().padLeft(2, '0')}';

    final systemPrompt = '''
Bạn là Cố vấn định giá & Flash Sale cho Tiểu thương chợ truyền thống DNGO.
Trả về DUY NHẤT JSON chuẩn:
{
  "discount_percent": 25,
  "suggested_stock": 5,
  "duration_hours": 3,
  "reason": "Giải thích ngắn 1-2 câu theo mặt hàng & khung giờ chợ",
  "promo_copy": "Câu rao bán ngắn hấp dẫn để tiểu thương đăng kèm"
}

Ràng buộc bắt buộc:
- `discount_percent` CHỈ chọn 1 trong 4 mức: 15, 25, 35, 50.
- `duration_hours` CHỈ chọn 1 trong 4 mức: 1, 2, 3, 6.
- `suggested_stock` là số nguyên >= 1${currentStock != null && currentStock > 0 ? ' và <= $currentStock' : ''}.
- Hàng tươi sống/rau lá về chiều nên ưu tiên giảm sâu hơn hoặc thời lượng ngắn (1-3 giờ) để đẩy hết trong ngày.
''';

    final prompt = '''
Gian hàng: ${stallName ?? 'Gian hàng DNGO'}
Khung giờ hiện tại: $timeStr
Nguyên liệu: $productName
Giá bán thường: ${originalPrice.round()}đ / $unit
${currentStock != null ? 'Tồn kho hiện có: $currentStock $unit' : 'Tồn kho: chưa rõ'}
Hãy đề xuất cấu hình Flash Sale tối ưu để đẩy hàng nhanh nhưng vẫn giữ biên lợi nhuận hợp lý.
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: prompt,
      jsonMode: true,
    );

    final jsonMap = _extractJsonMap(res.text);
    final rawDiscount =
        _parseInt(jsonMap['discount_percent'], fallback: 25);
    final normalizedDiscount =
        _nearestInt(rawDiscount, allowedFlashSaleDiscounts);

    final rawHours = _parseInt(jsonMap['duration_hours'], fallback: 3);
    final normalizedHours = _nearestInt(rawHours, allowedFlashSaleHours);

    var stock =
        _parseInt(jsonMap['suggested_stock'], fallback: 5).clamp(1, 500);
    if (currentStock != null && currentStock > 0 && stock > currentStock) {
      stock = currentStock;
    }

    final estimatedPrice =
        (originalPrice * (100 - normalizedDiscount) / 100.0).roundToDouble();
    final reason = (jsonMap['reason'] ?? '').toString().trim();
    final promoCopy = (jsonMap['promo_copy'] ?? '').toString().trim();

    return SellerFlashSaleSuggestion(
      discountPercent: normalizedDiscount,
      suggestedStock: stock,
      durationHours: normalizedHours,
      estimatedFlashPrice: estimatedPrice < 0 ? 0 : estimatedPrice,
      reason: reason.isNotEmpty
          ? reason
          : 'Mức giảm -$normalizedDiscount% trong $normalizedHours giờ giúp kích cầu nhanh vào khung giờ hiện tại.',
      promoCopy: promoCopy.isNotEmpty
          ? promoCopy
          : '$productName tươi ngon giảm sốc -$normalizedDiscount%, số lượng có hạn $stock $unit!',
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// 3. Cố vấn kinh doanh dựa trên KPI thực tế của gian hàng.
  Future<SellerBusinessAdviceResult> generateBusinessAdvice({
    required String shopName,
    required bool isStoreOpen,
    required double todayRevenue,
    required int todayOrders,
    required int pendingOrders,
    required double weekRevenue,
    required int weekOrders,
    required double revenueChangePercent,
    required int totalProducts,
    required int lowStockCount,
    required List<String> lowStockNames,
    required double holdingAmount,
    required double paidAmount,
  }) async {
    final systemPrompt = '''
Bạn là Cố vấn Kinh doanh AI cho Tiểu thương trên ứng dụng đi chợ DNGO.
Phân tích ĐÚNG các số liệu thực tế được cung cấp (tuyệt đối không bịa thêm số) và trả về JSON chuẩn:
{
  "headline": "Nhận định tổng quan 1 câu ngắn gọn",
  "summary": "Tóm tắt tình hình doanh thu, đơn hàng và tồn kho (2-3 câu)",
  "priority_alert": "Cảnh báo ưu tiên cần xử lý ngay (đơn chờ, sắp hết hàng hoặc sạp đang tạm nghỉ; để chuỗi rỗng nếu ổn)",
  "action_items": ["Hành động 1", "Hành động 2", "Hành động 3"]
}
''';

    final lowStockSummary = lowStockNames.isEmpty
        ? 'Không có danh sách cụ thể'
        : lowStockNames.take(8).join(', ');
    final prompt = '''
Gian hàng: $shopName (${isStoreOpen ? 'Đang mở bán' : 'Đang tạm ngưng'})
- Doanh thu hôm nay: ${todayRevenue.round()}đ ($todayOrders đơn, trong đó $pendingOrders đơn đang chờ xử lý)
- Doanh thu 7 ngày: ${weekRevenue.round()}đ ($weekOrders đơn, biến động ${revenueChangePercent.toStringAsFixed(1)}%)
- Kho sản phẩm: $totalProducts mặt hàng, $lowStockCount mặt hàng sắp hết ($lowStockSummary)
- Tài chính đối soát: Đang tạm giữ ${holdingAmount.round()}đ | Đã chi trả ${paidAmount.round()}đ
Hãy đưa ra phân tích và 3 việc nên làm ngay hôm nay cho tiểu thương.
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: prompt,
      jsonMode: true,
    );

    final jsonMap = _extractJsonMap(res.text);
    final headline = (jsonMap['headline'] ?? '').toString().trim();
    final summary = (jsonMap['summary'] ?? '').toString().trim();
    final alert = (jsonMap['priority_alert'] ?? '').toString().trim();
    final actions = _extractStringList(jsonMap['action_items'], maxItems: 4);

    return SellerBusinessAdviceResult(
      headline: headline.isNotEmpty
          ? headline
          : 'Tổng quan vận hành gian hàng $shopName',
      summary: summary.isNotEmpty
          ? summary
          : 'Hôm nay ghi nhận $todayOrders đơn với doanh thu ${todayRevenue.round()}đ.',
      priorityAlert: alert,
      actionItems: actions.isNotEmpty
          ? actions
          : const [
              'Kiểm tra và xác nhận sớm các đơn đang chờ để giữ tỷ lệ giao đúng giờ.',
              'Bổ sung tồn kho hoặc mở Flash Sale với nhóm hàng sắp hết.',
              'Cập nhật ảnh thật sáng hôm nay cho các mặt hàng bán chạy.',
            ],
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// 4. Gợi ý 3 câu trả lời nhanh đúng ngữ cảnh hội thoại Người mua ↔ Tiểu thương.
  Future<ChatQuickRepliesResult> suggestChatReplies({
    required List<({bool isMe, String text})> recentMessages,
    required String peerName,
    required bool isSellerRole,
  }) async {
    final roleLabel = isSellerRole ? 'Tiểu thương (chủ sạp)' : 'Người mua';
    final peerRoleLabel = isSellerRole ? 'Khách mua hàng' : 'Chủ sạp';

    final systemPrompt = '''
Bạn là trợ lý soạn tin nhắn nhanh trong chợ trực tuyến DNGO.
Bạn đang hỗ trợ cho: $roleLabel (đang nhắn tin với $peerRoleLabel tên "$peerName").
Dựa vào các tin nhắn gần nhất, hãy đề xuất đúng 3 câu trả lời ngắn gọn (mỗi câu <= 18 từ), lịch sự, thực tế đời thường tại chợ Việt.
Trả về JSON chuẩn:
{"replies": ["Câu 1", "Câu 2", "Câu 3"]}
''';

    final transcript = recentMessages.isEmpty
        ? '(Chưa có tin nhắn nào trong cuộc trò chuyện)'
        : recentMessages
            .reversed
            .take(8)
            .toList()
            .reversed
            .map((m) => '${m.isMe ? "Tôi" : peerName}: ${m.text.trim()}')
            .join('\n');

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: 'Hội thoại gần đây:\n$transcript\n\nHãy gợi ý 3 câu phản hồi phù hợp nhất cho tôi.',
      jsonMode: true,
    );

    final jsonMap = _extractJsonMap(res.text);
    final replies = _extractStringList(jsonMap['replies'], maxItems: 3);

    return ChatQuickRepliesResult(
      replies: replies.isNotEmpty
          ? replies
          : isSellerRole
              ? const [
                  'Dạ sạp mới nhập hàng tươi sáng nay ạ!',
                  'Dạ mình làm sạch, chia túi riêng giúp bạn ngay nhé.',
                  'Đơn của bạn đang được cân đóng gói để giao sớm ạ!',
                ]
              : const [
                  'Sạp chọn giúp mình phần tươi ngon nhé ạ!',
                  'Cho mình hỏi đơn hiện đã giao shipper chưa ạ?',
                  'Cảm ơn sạp nhiều nhé!',
                ],
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// Chuẩn hóa chuỗi tiếng Việt về chữ thường không dấu để đối chiếu nhóm/nguyên liệu.
  static String normalizeVietnamese(String input) {
    const withDia =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
    const noDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    final buf = StringBuffer();
    for (final rune in input.trim().runes) {
      final ch = String.fromCharCode(rune);
      final idx = withDia.indexOf(ch);
      buf.write(idx >= 0 ? noDia[idx] : ch.toLowerCase());
    }
    return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String? _pickClosestOption(String candidate, List<String> options) {
    if (candidate.trim().isEmpty || options.isEmpty) return null;
    final normTarget = normalizeVietnamese(candidate);
    for (final opt in options) {
      if (normalizeVietnamese(opt) == normTarget) return opt;
    }
    for (final opt in options) {
      final normOpt = normalizeVietnamese(opt);
      if (normOpt.contains(normTarget) || normTarget.contains(normOpt)) {
        return opt;
      }
    }
    final targetTokens =
        normTarget.split(' ').where((t) => t.length >= 2).toSet();
    String? best;
    var bestScore = 0;
    for (final opt in options) {
      final optTokens = normalizeVietnamese(opt)
          .split(' ')
          .where((t) => t.length >= 2)
          .toSet();
      final overlap = targetTokens.intersection(optTokens).length;
      if (overlap > bestScore) {
        bestScore = overlap;
        best = opt;
      }
    }
    return best;
  }

  static Map<String, dynamic> _extractJsonMap(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned.replaceFirst(RegExp(r'^```[a-zA-Z0-9_-]*\s*'), '');
      cleaned = cleaned.replaceFirst(RegExp(r'\s*```\s*$'), '').trim();
    }
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  static int _parseInt(dynamic raw, {required int fallback}) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) {
      final digits = raw.replaceAll(RegExp(r'[^0-9-]'), '');
      final parsed = int.tryParse(digits);
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  static int _nearestInt(int value, List<int> allowed) {
    if (allowed.isEmpty) return value;
    var best = allowed.first;
    var minDiff = (value - best).abs();
    for (final option in allowed.skip(1)) {
      final diff = (value - option).abs();
      if (diff < minDiff) {
        minDiff = diff;
        best = option;
      }
    }
    return best;
  }

  static List<String> _extractStringList(dynamic raw, {int maxItems = 4}) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .take(maxItems)
        .toList();
  }
}
