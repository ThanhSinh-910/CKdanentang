import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import '../../../../../core/config/firebase_bootstrap.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/models/chat_ai_model.dart';
import '../../../../../core/models/llm_chat_models.dart';
import '../../../../../core/services/ai_gateway_service.dart';
import '../../domain/entities/ai_chat_entity.dart';

typedef FirebaseAiRunner = Future<String> Function({
  required String systemPrompt,
  required List<AiChatHistoryEntity> history,
  required String message,
});

typedef FirebaseAiStreamRunner = Stream<String> Function({
  required String systemPrompt,
  required List<AiChatHistoryEntity> history,
  required String message,
});

/// Remote DataSource cho Trợ lý Bếp AI (100% Gemini AI thật qua `AiGatewayService`):
/// - Tầng 1: AI Proxy (Cloudflare Worker / Cloud Functions)
/// - Tầng 2: Firebase AI Logic (`firebase_ai`, gói Spark 0đ)
/// - Tầng 3: `GEMINI_API_KEY` dự phòng (SSE Streaming + Multimodal ảnh)
/// - Chỉ dùng Offline cục bộ khi người dùng chủ động chọn "Dùng tạm Offline" hoặc offline fallback được bật tường minh.
class AiRemoteDataSource {
  final AiGatewayService _gateway;
  final FirebaseFirestore? _injectedFirestore;

  AiRemoteDataSource({
    Dio? dio,
    FirebaseFirestore? firestore,
    AiGatewayService? aiGateway,
    FirebaseAiRunner? firebaseAiRunner,
    FirebaseAiStreamRunner? firebaseAiStreamRunner,
    bool enableFirebaseAiLogic = true,
    Duration fallbackChunkDelay = const Duration(milliseconds: 18),
  })  : _injectedFirestore = firestore,
        _gateway = aiGateway ??
            (firebaseAiRunner == null &&
                    firebaseAiStreamRunner == null &&
                    dio == null &&
                    enableFirebaseAiLogic &&
                    isDependencyRegistered<AiGatewayService>()
                ? getIt<AiGatewayService>()
                : AiGatewayService(
                    dio: dio,
                    enableFirebaseAiLogic: enableFirebaseAiLogic,
                    overrideProxyUrl: (firebaseAiRunner != null ||
                            firebaseAiStreamRunner != null ||
                            !enableFirebaseAiLogic ||
                            dio != null)
                        ? ''
                        : null,
                    firebaseTextRunner: firebaseAiRunner != null
                        ? ({
                            required model,
                            required systemPrompt,
                            required history,
                            required prompt,
                            image,
                            required jsonMode,
                          }) =>
                            firebaseAiRunner(
                              systemPrompt: systemPrompt,
                              history: history
                                  .map((h) => AiChatHistoryEntity(
                                        role: h.role,
                                        content: h.content,
                                      ))
                                  .toList(),
                              message: prompt,
                            )
                        : null,
                    firebaseStreamRunner: firebaseAiStreamRunner != null
                        ? ({
                            required model,
                            required systemPrompt,
                            required history,
                            required prompt,
                            image,
                            required jsonMode,
                          }) =>
                            firebaseAiStreamRunner(
                              systemPrompt: systemPrompt,
                              history: history
                                  .map((h) => AiChatHistoryEntity(
                                        role: h.role,
                                        content: h.content,
                                      ))
                                  .toList(),
                              message: prompt,
                            )
                        : null,
                  )) {
    // Tham số giữ lại để tương thích ngược các test cũ
    assert(fallbackChunkDelay >= Duration.zero);
  }

  Future<AiReplyEntity> sendMessage({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    bool offlineOnly = false,
    Uint8List? imageBytes,
    String? imageMimeType,
    String? marketId,
    String? marketName,
    List<String> cartItems = const [],
    AiDietaryProfile? dietaryProfile,
    bool allowOfflineFallback = false,
  }) async {
    if (offlineOnly && !allowOfflineFallback) {
      throw NetworkException(
        message:
            'Bếp AI cần kết nối Internet để gọi Gemini AI thật. Vui lòng bật mạng rồi thử lại.',
      );
    }

    if (allowOfflineFallback) {
      return _buildExplicitOfflineReply(
        message: message,
        sessionId: sessionId,
        marketId: marketId,
        marketName: marketName,
      );
    }

    final catalog = await _loadFirestoreCatalogForRag(marketId: marketId);
    final systemPrompt = _buildSystemPrompt(
      catalog,
      marketName: marketName,
      cartItems: cartItems,
      dietaryProfile: dietaryProfile,
      hasImage: imageBytes != null && imageBytes.isNotEmpty,
    );

    final result = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: message,
      history: history
          .map((h) => AiChatTurn(role: h.role, content: h.content))
          .toList(),
      image: (imageBytes != null && imageBytes.isNotEmpty)
          ? AiImageInput(
              bytes: imageBytes,
              mimeType: imageMimeType ?? 'image/jpeg',
            )
          : null,
      jsonMode: true,
    );

    return _parseAndHydrateGeminiResponse(
      rawText: result.text,
      catalog: catalog,
      sessionId: sessionId,
      idPrefix: _idPrefixForChannel(result.channel),
      sourceLabel: result.channel.displayLabel,
      modelName: result.model,
      marketName: marketName,
    );
  }

  /// Gửi tin nhắn dạng Streaming LLM API thật trên mọi kênh.
  Stream<AiStreamEventEntity> sendMessageStream({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    bool offlineOnly = false,
    Uint8List? imageBytes,
    String? imageMimeType,
    String? marketId,
    String? marketName,
    List<String> cartItems = const [],
    AiDietaryProfile? dietaryProfile,
    bool allowOfflineFallback = false,
  }) async* {
    if (offlineOnly && !allowOfflineFallback) {
      throw NetworkException(
        message:
            'Bếp AI cần kết nối Internet để gọi Gemini AI thật. Vui lòng bật mạng rồi thử lại.',
      );
    }

    if (allowOfflineFallback) {
      final reply = await _buildExplicitOfflineReply(
        message: message,
        sessionId: sessionId,
        marketId: marketId,
        marketName: marketName,
      );
      yield AiStreamEventEntity(
        accumulatedText: reply.reply,
        isDone: true,
        finalReply: reply,
        sourceLabel: reply.sourceLabel,
      );
      return;
    }

    final catalog = await _loadFirestoreCatalogForRag(marketId: marketId);
    final systemPrompt = _buildSystemPrompt(
      catalog,
      marketName: marketName,
      cartItems: cartItems,
      dietaryProfile: dietaryProfile,
      hasImage: imageBytes != null && imageBytes.isNotEmpty,
    );

    var lastPreview = '';
    AiStreamChunk? lastChunk;

    await for (final chunk in _gateway.generateContentStream(
      systemPrompt: systemPrompt,
      prompt: message,
      history: history
          .map((h) => AiChatTurn(role: h.role, content: h.content))
          .toList(),
      image: (imageBytes != null && imageBytes.isNotEmpty)
          ? AiImageInput(
              bytes: imageBytes,
              mimeType: imageMimeType ?? 'image/jpeg',
            )
          : null,
      jsonMode: true,
    )) {
      lastChunk = chunk;
      if (!chunk.isDone) {
        final preview = extractStreamingReplyPreview(chunk.accumulated);
        if (preview.isNotEmpty && preview != lastPreview) {
          lastPreview = preview;
          yield AiStreamEventEntity(
            accumulatedText: preview,
            sourceLabel: chunk.channel.displayLabel,
          );
        }
      } else {
        final finalReply = _parseAndHydrateGeminiResponse(
          rawText: chunk.accumulated,
          catalog: catalog,
          sessionId: sessionId,
          idPrefix: _idPrefixForChannel(chunk.channel),
          sourceLabel: chunk.channel.displayLabel,
          modelName: chunk.model,
          marketName: marketName,
        );
        yield AiStreamEventEntity(
          accumulatedText: finalReply.reply,
          isDone: true,
          finalReply: finalReply,
          sourceLabel: chunk.channel.displayLabel,
        );
      }
    }

    if (lastChunk == null || !lastChunk.isDone) {
      throw ServerException(
        message: 'Luồng phản hồi Gemini AI bị ngắt giữa chừng.',
      );
    }
  }

  /// Trích xuất phần text đang gõ trong trường `"message"` / `"reply"` từ JSON stream chưa hoàn chỉnh.
  static String extractStreamingReplyPreview(String rawBuffer) {
    final trimmed = rawBuffer.trimLeft();
    if (trimmed.isEmpty) return '';
    if (!trimmed.startsWith('{') && !trimmed.startsWith('```')) {
      return trimmed;
    }

    final match = RegExp(r'"(?:message|reply)"\s*:\s*"').firstMatch(trimmed);
    if (match == null) return '';

    final out = StringBuffer();
    var i = match.end;
    while (i < trimmed.length) {
      final ch = trimmed[i];
      if (ch == '\\') {
        if (i + 1 >= trimmed.length) break;
        final next = trimmed[i + 1];
        switch (next) {
          case 'n':
            out.write('\n');
            i += 2;
            break;
          case 'r':
            out.write('\r');
            i += 2;
            break;
          case 't':
            out.write('\t');
            i += 2;
            break;
          case '"':
            out.write('"');
            i += 2;
            break;
          case '\\':
            out.write('\\');
            i += 2;
            break;
          case '/':
            out.write('/');
            i += 2;
            break;
          case 'u':
            if (i + 5 < trimmed.length) {
              final hex = trimmed.substring(i + 2, i + 6);
              final code = int.tryParse(hex, radix: 16);
              if (code != null) {
                out.writeCharCode(code);
                i += 6;
                break;
              }
            }
            i = trimmed.length;
            break;
          default:
            out.write(next);
            i += 2;
            break;
        }
        continue;
      }
      if (ch == '"') {
        break;
      }
      out.write(ch);
      i++;
    }
    return out.toString();
  }

  /// Chuẩn hóa định lượng AI gợi ý sang số lượng đơn vị bán thực tế của sạp (vd: 500g trên gói 500g -> 1.0).
  static double parseSuggestedCartQuantity(
    String? rawQuantity,
    String? sellUnit,
  ) {
    final qtyStr = (rawQuantity ?? '').trim().toLowerCase();
    if (qtyStr.isEmpty) return 1.0;

    final numMatch = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(qtyStr);
    if (numMatch == null) return 1.0;
    final rawNum =
        double.tryParse(numMatch.group(1)!.replaceAll(',', '.')) ?? 1.0;
    if (rawNum <= 0) return 1.0;

    final rawGrams = _toGramsIfMass(qtyStr, rawNum);
    final unitStr = (sellUnit ?? '').trim().toLowerCase();
    final unitGrams = _parseSellUnitGrams(unitStr);

    if (rawGrams != null && unitGrams != null && unitGrams > 0) {
      final ratio = rawGrams / unitGrams;
      if (ratio <= 1.0) return 1.0;
      return ratio.ceilToDouble().clamp(1.0, 20.0);
    }

    // Tránh lỗi AI ghi "300" (gram) khi đơn vị bán là "Kg" hoặc "Vỉ 500g"
    if (rawNum >= 50 && !qtyStr.contains('quả') && !qtyStr.contains('trứng')) {
      return 1.0;
    }

    if (rawNum < 1.0) return 1.0;
    return rawNum.roundToDouble().clamp(1.0, 20.0);
  }

  static double? _toGramsIfMass(String text, double value) {
    if (RegExp(r'\b\d+(?:[.,]\d+)?\s*(?:kg|kí|ký)\b').hasMatch(text) ||
        text.endsWith('kg')) {
      return value * 1000.0;
    }
    if (RegExp(r'\b\d+(?:[.,]\d+)?\s*(?:g|gr|gam|gram)\b').hasMatch(text) ||
        text.endsWith('g')) {
      return value;
    }
    return null;
  }

  static double? _parseSellUnitGrams(String unitStr) {
    if (unitStr.isEmpty) return null;
    final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*(kg|g|gr|gam|gram)\b')
        .firstMatch(unitStr);
    if (m != null) {
      final val = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? 1.0;
      final u = m.group(2)!;
      return u == 'kg' ? val * 1000.0 : val;
    }
    if (unitStr == 'kg' || unitStr.contains('1kg') || unitStr.contains('1 kg')) {
      return 1000.0;
    }
    return null;
  }

  static String _idPrefixForChannel(AiSourceChannel channel) {
    switch (channel) {
      case AiSourceChannel.cloudflareProxy:
        return 'proxy';
      case AiSourceChannel.firebaseAiLogic:
        return 'firebase_ai';
      case AiSourceChannel.geminiDirect:
        return 'gemini';
      case AiSourceChannel.offlineLocal:
      case AiSourceChannel.mlKitOnDevice:
        return 'offline';
    }
  }

  Future<AiReplyEntity> _buildExplicitOfflineReply({
    required String message,
    String? sessionId,
    String? marketId,
    String? marketName,
  }) async {
    final catalog = await _loadFirestoreCatalogForRag(marketId: marketId);
    final tokens = message
        .toLowerCase()
        .split(RegExp(r'[\s,.;!?]+'))
        .where((t) => t.length >= 2)
        .toList();

    final scored = catalog.ingredientsById.entries.map((entry) {
      final name = (entry.value['ten_nguyen_lieu'] ?? '').toString().toLowerCase();
      final score = tokens.where(name.contains).length;
      return (entry: entry, score: score);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final picked = scored.take(4).map((e) => e.entry).toList();
    final ingredients = picked.map((entry) {
      final id = entry.key;
      final d = entry.value;
      final seller = _firstOpenSellerMap(d, catalog.stallsById) ?? _firstSellerMap(d);
      final stallId = (d['ma_gian_hang'] ??
              d['stall_id'] ??
              seller?['ma_gian_hang'] ??
              seller?['stall_id'] ??
              'GH01')
          .toString();
      final stall = catalog.stallsById[stallId];
      final price =
          (d['gia_cuoi'] ?? d['gia_goc'] ?? seller?['gia_cuoi'] ?? 0).toString();
      final unit = (d['don_vi'] ?? seller?['don_vi_ban'] ?? 'Phần').toString();

      return AiIngredientEntity(
        id: id,
        name: (d['ten_nguyen_lieu'] ?? id).toString(),
        unit: unit,
        quantity: '1',
        imageUrl: d['hinh_anh']?.toString(),
        stallId: stallId,
        stallName:
            (stall?['ten_gian_hang'] ?? seller?['ten_gian_hang'] ?? 'Gian hàng DNGO')
                .toString(),
        stallPosition:
            (stall?['vi_tri'] ?? seller?['vi_tri'] ?? marketName ?? 'Chợ DNGO')
                .toString(),
        price: price,
        sellUnit: unit,
        canAddToCart: true,
      );
    }).toList();

    final reply = ingredients.isNotEmpty
        ? '⚠️ **Chế độ Offline cục bộ** (chưa kết nối Gemini AI).\nMình tìm thấy ${ingredients.length} nguyên liệu đang lưu trong máy phù hợp để bạn thêm nhanh vào giỏ hàng. Khi có mạng hoặc cấu hình xong AI, hãy bấm **Thử lại** để nhận công thức chi tiết từ Gemini.'
        : '⚠️ **Chế độ Offline cục bộ**: Hiện chưa có kết nối Gemini AI và chưa có dữ liệu danh mục phù hợp được lưu sẵn trong máy.';

    return AiReplyEntity(
      reply: reply,
      sessionId: sessionId ?? 'offline_${DateTime.now().millisecondsSinceEpoch}',
      responseType: ingredients.isNotEmpty ? 'suggestions' : 'text',
      ingredients: ingredients,
      sourceLabel: AiSourceChannel.offlineLocal.displayLabel,
    );
  }

  String _buildSystemPrompt(
    _RagCatalog catalog, {
    String? marketName,
    List<String> cartItems = const [],
    AiDietaryProfile? dietaryProfile,
    bool hasImage = false,
  }) {
    final contextLines = <String>[
      if (marketName != null && marketName.trim().isNotEmpty)
        'Chợ đang phục vụ: ${marketName.trim()}',
      if (dietaryProfile != null) '- ${dietaryProfile.toPromptSummary()}',
      if (cartItems.isNotEmpty)
        'Sản phẩm ĐÃ CÓ trong giỏ hàng hiện tại của khách (không gợi ý mua trùng trừ khi thiếu thêm): ${cartItems.join(', ')}',
      if (hasImage)
        'Người dùng có đính kèm ẢNH (tủ lạnh / thực phẩm / món ăn). Hãy quan sát kỹ ảnh trước để liệt kê những gì họ đã có và chỉ gợi ý nguyên liệu còn thiếu để mua tại chợ.',
    ];

    return '''
Bạn là Trợ lý Bếp AI & Đi chợ thông minh DNGO (Chợ truyền thống Việt Nam).
Luôn trả lời bằng tiếng Việt tự nhiên, thực tế, ghi nhớ ngữ cảnh hội thoại trước đó và LUÔN trả về JSON chuẩn:
{"response_type":"suggestions"|"text","message":"...","suggestions":{"mon_an":[{"ma_mon_an":"","ten_mon_an":"","hinh_anh":""}],"nguyen_lieu":[{"ma_nguyen_lieu":"","ten_nguyen_lieu":"","don_vi":"","dinh_luong":""}]}}

${contextLines.isNotEmpty ? 'NGỮ CẢNH NGƯỜI DÙNG:\n${contextLines.join('\n')}\n' : ''}
Quy tắc bắt buộc:
1. Chỉ chọn mã `ma_mon_an` và `ma_nguyen_lieu` có trong DANH MỤC CHỢ DNGO bên dưới (đã lọc sạp mở cửa & còn hàng). Khớp đúng món, ngân sách VNĐ, số người ăn và chế độ ăn/dị ứng.
2. Trong trường "message", trình bày rõ: Thời gian nấu, khẩu phần, ước lượng kcal/suất, chi phí dự kiến, các bước chế biến đánh số (1., 2., 3...) và 1 mẹo chọn nguyên liệu tươi.
3. Trong trường `dinh_luong` của từng nguyên liệu, ghi rõ số lượng phù hợp đơn vị bán (vd: "1", "2" hoặc "500g").
4. Nếu người dùng hỏi nối tiếp ("cách nấu chi tiết", "đổi món", "rẻ hơn", "tính calo", "tủ lạnh có..."), hãy dựa vào lịch sử hội thoại để phản hồi đúng ý và chỉ đề xuất nguyên liệu cần mua thêm.

${catalog.promptSummary}
''';
  }

  static String _stripCodeFencesAndExtractJson(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```[a-zA-Z0-9_-]*\s*'), '');
      text = text.replaceFirst(RegExp(r'\s*```\s*$'), '').trim();
    }
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return text.substring(start, end + 1);
    }
    return text;
  }

  static Map<String, dynamic>? _firstSellerMap(Map<String, dynamic> data) {
    final sellers = data['sellers'];
    if (sellers is List && sellers.isNotEmpty && sellers.first is Map) {
      return Map<String, dynamic>.from(sellers.first as Map);
    }
    return null;
  }

  static bool _isStallOpen(Map<String, dynamic>? stallData) {
    if (stallData == null) return true;
    final status = (stallData['tinh_trang'] ?? stallData['status'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return status != 'tam_nghi' &&
        status != 'dong_cua' &&
        status != 'tam_ngung';
  }

  static Map<String, dynamic>? _firstOpenSellerMap(
    Map<String, dynamic> data,
    Map<String, Map<String, dynamic>> stallsById,
  ) {
    final sellers = data['sellers'];
    if (sellers is! List || sellers.isEmpty) return null;
    for (final s in sellers) {
      if (s is! Map) continue;
      final seller = Map<String, dynamic>.from(s);
      final sid = (seller['ma_gian_hang'] ?? seller['stall_id'] ?? '').toString();
      final stall = stallsById[sid];
      final stock = (seller['so_luong_ban'] as num?)?.toDouble();
      if (_isStallOpen(stall) && (stock == null || stock > 0)) {
        return seller;
      }
    }
    return sellers.first is Map
        ? Map<String, dynamic>.from(sellers.first as Map)
        : null;
  }

  MapEntry<String, Map<String, dynamic>>? _findCatalogEntry(
    Map<String, Map<String, dynamic>> byId, {
    required String id,
    required String name,
    required String nameField,
  }) {
    if (id.isNotEmpty && byId.containsKey(id)) {
      return MapEntry(id, byId[id]!);
    }
    final normalizedQuery = name.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return null;

    MapEntry<String, Map<String, dynamic>>? partialMatch;
    for (final entry in byId.entries) {
      final candidate =
          (entry.value[nameField] ?? '').toString().trim().toLowerCase();
      if (candidate.isEmpty) continue;
      if (candidate == normalizedQuery) {
        return entry;
      }
      if (partialMatch == null &&
          (candidate.contains(normalizedQuery) ||
              normalizedQuery.contains(candidate))) {
        partialMatch = entry;
      }
    }
    return partialMatch;
  }

  AiReplyEntity _parseAndHydrateGeminiResponse({
    required String rawText,
    required _RagCatalog catalog,
    String? sessionId,
    required String idPrefix,
    String? sourceLabel,
    String? modelName,
    String? marketName,
  }) {
    final cleanedJson = _stripCodeFencesAndExtractJson(rawText);
    Map<String, dynamic> parsed;
    try {
      parsed = Map<String, dynamic>.from(jsonDecode(cleanedJson) as Map);
    } catch (_) {
      parsed = {'response_type': 'text', 'message': rawText.trim()};
    }

    if ((parsed['message'] ?? '').toString().trim().isEmpty &&
        parsed['reply'] != null) {
      parsed['message'] = parsed['reply'];
    }

    final rawSugg = parsed['suggestions'];
    if (rawSugg is Map) {
      final rawIngs = rawSugg['nguyen_lieu'];
      if (rawIngs is List) {
        final hydrated = <Map<String, dynamic>>[];
        for (final item in rawIngs) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final match = _findCatalogEntry(
            catalog.ingredientsById,
            id: (map['ma_nguyen_lieu'] ?? '').toString().trim(),
            name: (map['ten_nguyen_lieu'] ?? '').toString().trim(),
            nameField: 'ten_nguyen_lieu',
          );
          if (match != null) {
            final resolvedId = match.key;
            final realIng = match.value;
            final firstSeller =
                _firstOpenSellerMap(realIng, catalog.stallsById) ??
                    _firstSellerMap(realIng);
            final stallId = (realIng['ma_gian_hang'] ??
                    realIng['stall_id'] ??
                    firstSeller?['ma_gian_hang'] ??
                    firstSeller?['stall_id'] ??
                    'GH01')
                .toString();
            final stall = catalog.stallsById[stallId];
            final price = (realIng['gia_cuoi'] ??
                    realIng['gia_goc'] ??
                    firstSeller?['gia_cuoi'] ??
                    firstSeller?['gia_goc'] ??
                    0)
                .toString();
            final donVi = (realIng['don_vi'] ??
                    firstSeller?['don_vi_ban'] ??
                    map['don_vi'] ??
                    'Phần')
                .toString();
            final suggestedQty = parseSuggestedCartQuantity(
              map['dinh_luong']?.toString(),
              donVi,
            );
            map['ma_nguyen_lieu'] = resolvedId;
            if ((map['ten_nguyen_lieu'] ?? '').toString().trim().isEmpty &&
                realIng['ten_nguyen_lieu'] != null) {
              map['ten_nguyen_lieu'] = realIng['ten_nguyen_lieu'].toString();
            }
            if ((map['hinh_anh'] ?? '').toString().isEmpty &&
                realIng['hinh_anh'] != null) {
              map['hinh_anh'] = realIng['hinh_anh'].toString();
            }
            map['don_vi'] = donVi;
            map['gian_hang_suggest'] = {
              'ma_gian_hang': stallId,
              'ten_gian_hang': (stall?['ten_gian_hang'] ??
                      firstSeller?['ten_gian_hang'] ??
                      'Gian hàng DNGO')
                  .toString(),
              'vi_tri': (stall?['vi_tri'] ??
                      firstSeller?['vi_tri'] ??
                      marketName ??
                      'Chợ DNGO')
                  .toString(),
              'gia': price,
              'don_vi_ban': donVi,
              'so_luong': suggestedQty,
            };
            map['actions'] = {
              'can_view_detail': true,
              'can_add_to_cart': true,
              'detail_endpoint': '/api/buyer/nguyen-lieu/$resolvedId',
              'add_to_cart_endpoint': '/api/buyer/cart/items',
            };
          }
          hydrated.add(map);
        }
        rawSugg['nguyen_lieu'] = hydrated;
      }

      final rawDishes = rawSugg['mon_an'];
      if (rawDishes is List) {
        for (final item in rawDishes) {
          if (item is! Map) continue;
          final match = _findCatalogEntry(
            catalog.dishesById,
            id: (item['ma_mon_an'] ?? '').toString().trim(),
            name: (item['ten_mon_an'] ?? '').toString().trim(),
            nameField: 'ten_mon_an',
          );
          if (match != null) {
            item['ma_mon_an'] = match.key;
            final realDish = match.value;
            if ((item['ten_mon_an'] ?? '').toString().trim().isEmpty &&
                realDish['ten_mon_an'] != null) {
              item['ten_mon_an'] = realDish['ten_mon_an'].toString();
            }
            if (item['hinh_anh'] == null ||
                item['hinh_anh'].toString().isEmpty) {
              item['hinh_anh'] = realDish['hinh_anh']?.toString() ?? '';
            }
          }
        }
      }
    }

    final chatRes = ChatAIResponse.fromJson({
      'success': true,
      'conversation_id':
          sessionId ?? '${idPrefix}_${DateTime.now().millisecondsSinceEpoch}',
      ...parsed,
    });
    final hasAnySuggestions = chatRes.suggestions != null &&
        (chatRes.suggestions!.monAn.isNotEmpty ||
            chatRes.suggestions!.nguyenLieu.isNotEmpty);
    if (chatRes.message.trim().isEmpty && !hasAnySuggestions) {
      throw Exception('Gemini trả về phản hồi rỗng');
    }

    return _fromLlmResponse(
      LlmChatResponse.fromChatAIResponse(chatRes),
      sourceLabel: sourceLabel,
      modelName: modelName,
    );
  }

  Future<_RagCatalog> _loadFirestoreCatalogForRag({String? marketId}) async {
    final db = _injectedFirestore ??
        (FirebaseBootstrap.isInitialized ? FirebaseFirestore.instance : null);
    if (db == null) {
      return const _RagCatalog.empty();
    }
    try {
      // Giữ nguyên .limit(25), .limit(40), .limit(20) tương thích toàn bộ test tích hợp
      final results = await Future.wait([
        db.collection('dishes').limit(25).get(),
        db.collection('ingredients').limit(40).get(),
        db.collection('stalls').limit(20).get(),
      ]).timeout(const Duration(seconds: 4));
      final dishSnap = results[0];
      final ingSnap = results[1];
      final stallSnap = results[2];

      final stallsById = <String, Map<String, dynamic>>{};
      for (final s in stallSnap.docs) {
        final stallData = Map<String, dynamic>.from(s.data());
        stallsById[s.id] = stallData;
        final maGh = (stallData['ma_gian_hang'] ?? '').toString().trim();
        if (maGh.isNotEmpty) {
          stallsById.putIfAbsent(maGh, () => stallData);
        }
      }

      final dishesById = <String, Map<String, dynamic>>{};
      final buf = StringBuffer('DANH MỤC CHỢ DNGO HIỆN CÓ:\nMón ăn:\n');
      for (final d in dishSnap.docs) {
        final data = Map<String, dynamic>.from(d.data());
        final id = (data['ma_mon_an'] ?? d.id).toString();
        dishesById[id] = data;
        buf.writeln('- [$id] ${data['ten_mon_an'] ?? ''}');
      }

      final rawIngs = <MapEntry<String, Map<String, dynamic>>>[];
      for (final i in ingSnap.docs) {
        final data = Map<String, dynamic>.from(i.data());
        final id = (data['ma_nguyen_lieu'] ?? i.id).toString();
        rawIngs.add(MapEntry(id, data));
      }

      // Lọc sạp mở cửa, còn tồn kho & ưu tiên theo chợ đang chọn
      final activeIngs = rawIngs.where((entry) {
        final d = entry.value;
        final stock = (d['so_luong_ban'] as num?)?.toDouble();
        if (stock != null && stock <= 0) return false;
        final firstSeller = _firstSellerMap(d);
        final sid = (d['ma_gian_hang'] ??
                d['stall_id'] ??
                firstSeller?['ma_gian_hang'] ??
                '')
            .toString();
        final stall = stallsById[sid];
        if (!_isStallOpen(stall)) return false;
        return true;
      }).toList();

      final candidates = activeIngs.isNotEmpty ? activeIngs : rawIngs;
      final marketScoped = (marketId != null && marketId.trim().isNotEmpty)
          ? candidates.where((entry) {
              final d = entry.value;
              final ingMarket =
                  (d['ma_cho'] ?? d['marketId'] ?? '').toString().trim();
              if (ingMarket == marketId) return true;
              final sid = (d['ma_gian_hang'] ??
                      d['stall_id'] ??
                      _firstSellerMap(d)?['ma_gian_hang'] ??
                      '')
                  .toString();
              final stallMarket =
                  (stallsById[sid]?['ma_cho'] ?? stallsById[sid]?['marketId'] ?? '')
                      .toString()
                      .trim();
              return stallMarket == marketId;
            }).toList()
          : const <MapEntry<String, Map<String, dynamic>>>[];

      final finalIngs = marketScoped.isNotEmpty ? marketScoped : candidates;

      final ingredientsById = <String, Map<String, dynamic>>{};
      buf.writeln('Nguyên liệu:');
      for (final entry in finalIngs) {
        final id = entry.key;
        final data = entry.value;
        ingredientsById[id] = data;
        final firstSeller =
            _firstOpenSellerMap(data, stallsById) ?? _firstSellerMap(data);
        final price = data['gia_cuoi'] ??
            data['gia_goc'] ??
            firstSeller?['gia_cuoi'] ??
            firstSeller?['gia_goc'] ??
            0;
        final unit =
            data['don_vi'] ?? firstSeller?['don_vi_ban'] ?? 'Phần';
        buf.writeln('- [$id] ${data['ten_nguyen_lieu'] ?? ''} ($price đ/$unit)');
      }

      return _RagCatalog(
        dishesById: dishesById,
        ingredientsById: ingredientsById,
        stallsById: stallsById,
        promptSummary: buf.toString(),
      );
    } catch (_) {
      return const _RagCatalog.empty();
    }
  }

  AiReplyEntity _fromLlmResponse(
    LlmChatResponse res, {
    String? sourceLabel,
    String? modelName,
  }) {
    return AiReplyEntity(
      reply: res.reply,
      sessionId: res.sessionId,
      responseType: res.responseType,
      sourceLabel: sourceLabel,
      modelName: modelName,
      dishes: res.dishes
          .map((d) => AiDishEntity(
                id: d.id,
                title: d.title,
                image: d.image,
                raw: d.raw,
              ))
          .toList(),
      shops: res.shops
          .map((s) => AiShopEntity(id: s.id, name: s.name, raw: s.raw))
          .toList(),
      ingredients: res.ingredients
          .map((ing) => AiIngredientEntity(
                id: ing.id,
                name: ing.name,
                unit: ing.unit,
                quantity: ing.quantity,
                imageUrl: ing.imageUrl,
                stallId: ing.shop?.id,
                stallName: ing.shop?.name,
                stallPosition: ing.shop?.raw['vi_tri']?.toString(),
                price: ing.shop?.raw['gia']?.toString(),
                sellUnit: ing.shop?.raw['don_vi_ban']?.toString(),
                stockQuantity: (ing.shop?.raw['so_luong'] as num?)?.toDouble(),
                canAddToCart: ing.canAddToCart,
              ))
          .toList(),
    );
  }
}

class _RagCatalog {
  final Map<String, Map<String, dynamic>> dishesById;
  final Map<String, Map<String, dynamic>> ingredientsById;
  final Map<String, Map<String, dynamic>> stallsById;
  final String promptSummary;

  const _RagCatalog({
    required this.dishesById,
    required this.ingredientsById,
    required this.stallsById,
    required this.promptSummary,
  });

  const _RagCatalog.empty()
      : dishesById = const {},
        ingredientsById = const {},
        stallsById = const {},
        promptSummary = '';
}
