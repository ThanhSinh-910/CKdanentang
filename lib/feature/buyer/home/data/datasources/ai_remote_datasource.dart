import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_ai/firebase_ai.dart' hide ServerException;
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../../core/config/firebase_bootstrap.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/models/chat_ai_model.dart';
import '../../../../../core/models/llm_chat_models.dart';
import '../../../../../core/services/llm_chatbot_service.dart';
import '../../../../../core/services/local_storage_service.dart';
import '../../../../../core/utils/app_logger.dart';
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

/// Remote DataSource cho Trợ lý AI:
/// 1. `AI_PROXY_URL` qua `--dart-define` (nếu có).
/// 2. **Firebase AI Logic SDK** (`FirebaseAI.googleAI()`) - hỗ trợ `generateContentStream` & `generateContent`
///    mà KHÔNG cần dán API Key thủ công, kèm RAG danh mục thật từ Firestore.
/// 3. Khóa `GEMINI_API_KEY` tùy chọn (`--dart-define` hoặc cài đặt cá nhân).
/// 4. Tự động fallback sang `LlmChatbotService` (Smart Firestore Engine 0đ) khi ngoại tuyến / chưa bật Firebase AI Logic.
class AiRemoteDataSource {
  static const String _aiProxyUrl = String.fromEnvironment('AI_PROXY_URL');
  static const String _geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

  final Dio _dio;
  final LlmChatbotService _fallbackService;
  final FirebaseAiRunner? _firebaseAiRunner;
  final FirebaseAiStreamRunner? _firebaseAiStreamRunner;
  final bool _enableFirebaseAiLogic;
  final Duration _fallbackChunkDelay;

  AiRemoteDataSource({
    Dio? dio,
    required LlmChatbotService fallbackService,
    FirebaseAiRunner? firebaseAiRunner,
    FirebaseAiStreamRunner? firebaseAiStreamRunner,
    bool enableFirebaseAiLogic = true,
    Duration fallbackChunkDelay = const Duration(milliseconds: 18),
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 30),
            )),
        _fallbackService = fallbackService,
        _firebaseAiRunner = firebaseAiRunner,
        _firebaseAiStreamRunner = firebaseAiStreamRunner,
        _enableFirebaseAiLogic = enableFirebaseAiLogic,
        _fallbackChunkDelay = fallbackChunkDelay;

  Future<String> _resolveGeminiKey() async {
    if (_geminiApiKey.isNotEmpty) return _geminiApiKey;
    if (isDependencyRegistered<LocalStorageService>()) {
      final saved = await getIt<LocalStorageService>().getGeminiApiKey();
      if (saved != null && saved.trim().isNotEmpty) {
        return saved.trim();
      }
    }
    return '';
  }

  Future<AiReplyEntity> sendMessage({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    bool offlineOnly = false,
  }) async {
    try {
      if (offlineOnly) {
        return await _sendViaBackendFallback(
          message: message,
          sessionId: sessionId,
          history: history,
        );
      }

      if (_aiProxyUrl.isNotEmpty) {
        try {
          return await _sendViaFirebaseProxy(
            message: message,
            sessionId: sessionId,
            history: history,
          );
        } catch (e) {
          AppLogger.warning('⚠️ [AI] Proxy fallback: $e');
        }
      }

      if (_enableFirebaseAiLogic &&
          (_firebaseAiRunner != null || FirebaseBootstrap.isInitialized)) {
        try {
          return await _sendViaFirebaseAiLogic(
            message: message,
            sessionId: sessionId,
            history: history,
          ).timeout(const Duration(seconds: 15));
        } catch (e) {
          AppLogger.warning(
            '⚠️ [AI] Firebase AI Logic fallback (có thể chưa bật Gemini API trong Console): $e',
          );
        }
      }

      final activeGeminiKey = await _resolveGeminiKey();
      if (activeGeminiKey.isNotEmpty) {
        try {
          return await _sendViaGeminiDirect(
            apiKey: activeGeminiKey,
            message: message,
            sessionId: sessionId,
            history: history,
          ).timeout(const Duration(seconds: 15));
        } catch (e) {
          AppLogger.warning('⚠️ [AI] Gemini direct fallback: $e');
        }
      }

      return await _sendViaBackendFallback(
        message: message,
        sessionId: sessionId,
        history: history,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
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

  /// Gửi tin nhắn dạng Streaming LLM API: phát từng chunk text ngay khi AI đang sinh câu trả lời.
  Stream<AiStreamEventEntity> sendMessageStream({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    bool offlineOnly = false,
  }) async* {
    try {
      if (offlineOnly) {
        final offlineReply = await _sendViaBackendFallback(
          message: message,
          sessionId: sessionId,
          history: history,
        );
        yield* _emitProgressiveReply(offlineReply);
        return;
      }

      if (_aiProxyUrl.isNotEmpty) {
        try {
          final reply = await _sendViaFirebaseProxy(
            message: message,
            sessionId: sessionId,
            history: history,
          );
          yield* _emitProgressiveReply(reply);
          return;
        } catch (e) {
          AppLogger.warning('⚠️ [AI] Proxy stream fallback: $e');
        }
      }

      if (_enableFirebaseAiLogic &&
          (_firebaseAiStreamRunner != null ||
              _firebaseAiRunner != null ||
              FirebaseBootstrap.isInitialized)) {
        try {
          var completed = false;
          await for (final event in _streamViaFirebaseAiLogic(
            message: message,
            sessionId: sessionId,
            history: history,
          ).timeout(const Duration(seconds: 15))) {
            if (event.isDone) completed = true;
            yield event;
          }
          if (completed) return;
        } catch (e) {
          AppLogger.warning(
            '⚠️ [AI] Firebase AI Stream fallback: $e',
          );
        }
      }

      final activeGeminiKey = await _resolveGeminiKey();
      if (activeGeminiKey.isNotEmpty) {
        try {
          final reply = await _sendViaGeminiDirect(
            apiKey: activeGeminiKey,
            message: message,
            sessionId: sessionId,
            history: history,
          ).timeout(const Duration(seconds: 15));
          yield* _emitProgressiveReply(reply);
          return;
        } catch (e) {
          AppLogger.warning('⚠️ [AI] Gemini direct stream fallback: $e');
        }
      }

      final fallbackReply = await _sendViaBackendFallback(
        message: message,
        sessionId: sessionId,
        history: history,
      );
      yield* _emitProgressiveReply(fallbackReply);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Stream<AiStreamEventEntity> _streamViaFirebaseAiLogic({
    required String message,
    String? sessionId,
    required List<AiChatHistoryEntity> history,
  }) async* {
    final catalog = await _loadFirestoreCatalogForRag();
    final systemPrompt = _buildSystemPrompt(catalog);
    final rawBuffer = StringBuffer();
    var lastPreview = '';

    final Stream<String> rawStream;
    if (_firebaseAiStreamRunner != null) {
      rawStream = _firebaseAiStreamRunner(
        systemPrompt: systemPrompt,
        history: history,
        message: message,
      );
    } else if (_firebaseAiRunner != null) {
      rawStream = Stream.fromFuture(
        _firebaseAiRunner(
          systemPrompt: systemPrompt,
          history: history,
          message: message,
        ),
      );
    } else {
      rawStream = _invokeFirebaseAiStreamSdk(
        systemPrompt: systemPrompt,
        history: history,
        message: message,
      );
    }

    await for (final chunk in rawStream) {
      if (chunk.isEmpty) continue;
      rawBuffer.write(chunk);
      final preview = extractStreamingReplyPreview(rawBuffer.toString());
      if (preview.isNotEmpty && preview != lastPreview) {
        lastPreview = preview;
        yield AiStreamEventEntity(accumulatedText: preview);
      }
    }

    final rawText = rawBuffer.toString();
    if (rawText.trim().isEmpty) {
      throw Exception('Firebase AI Logic stream trả về nội dung rỗng');
    }

    final finalReply = _parseAndHydrateGeminiResponse(
      rawText: rawText,
      catalog: catalog,
      sessionId: sessionId,
      idPrefix: 'firebase_ai',
    );
    yield AiStreamEventEntity(
      accumulatedText: finalReply.reply,
      isDone: true,
      finalReply: finalReply,
    );
  }

  Stream<String> _invokeFirebaseAiStreamSdk({
    required String systemPrompt,
    required List<AiChatHistoryEntity> history,
    required String message,
  }) async* {
    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
      systemInstruction: Content.system(systemPrompt),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );

    final contents = <Content>[
      for (final h in history)
        h.role == 'assistant'
            ? Content.model([TextPart(h.content)])
            : Content.text(h.content),
      Content.text(message),
    ];

    await for (final chunk in model.generateContentStream(contents)) {
      final text = chunk.text;
      if (text != null && text.isNotEmpty) {
        yield text;
      }
    }
  }

  Stream<AiStreamEventEntity> _emitProgressiveReply(AiReplyEntity reply) async* {
    final text = reply.reply;
    if (text.isEmpty) {
      yield AiStreamEventEntity(
        accumulatedText: text,
        isDone: true,
        finalReply: reply,
      );
      return;
    }

    final words = text.split(RegExp(r'(\s+)'));
    if (words.length <= 4) {
      yield AiStreamEventEntity(
        accumulatedText: text,
        isDone: true,
        finalReply: reply,
      );
      return;
    }

    final step = (words.length / 6).ceil().clamp(2, 12);
    for (var i = step; i < text.split(' ').length; i += step) {
      final partialWords = text.split(' ').take(i).join(' ');
      if (partialWords.isNotEmpty && partialWords.length < text.length) {
        yield AiStreamEventEntity(accumulatedText: partialWords);
        if (_fallbackChunkDelay > Duration.zero) {
          await Future<void>.delayed(_fallbackChunkDelay);
        }
      }
    }

    yield AiStreamEventEntity(
      accumulatedText: text,
      isDone: true,
      finalReply: reply,
    );
  }

  Future<AiReplyEntity> _sendViaFirebaseAiLogic({
    required String message,
    String? sessionId,
    required List<AiChatHistoryEntity> history,
  }) async {
    final catalog = await _loadFirestoreCatalogForRag();
    final systemPrompt = _buildSystemPrompt(catalog);

    final rawText = _firebaseAiRunner != null
        ? await _firebaseAiRunner(
            systemPrompt: systemPrompt,
            history: history,
            message: message,
          )
        : await _invokeFirebaseAiSdk(
            systemPrompt: systemPrompt,
            history: history,
            message: message,
          );

    if (rawText.trim().isEmpty) {
      throw Exception('Firebase AI Logic trả về nội dung rỗng');
    }

    return _parseAndHydrateGeminiResponse(
      rawText: rawText,
      catalog: catalog,
      sessionId: sessionId,
      idPrefix: 'firebase_ai',
    );
  }

  Future<String> _invokeFirebaseAiSdk({
    required String systemPrompt,
    required List<AiChatHistoryEntity> history,
    required String message,
  }) async {
    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
      systemInstruction: Content.system(systemPrompt),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );

    final contents = <Content>[
      for (final h in history)
        h.role == 'assistant'
            ? Content.model([TextPart(h.content)])
            : Content.text(h.content),
      Content.text(message),
    ];

    final response = await model.generateContent(contents);
    return response.text ?? '';
  }

  Future<AiReplyEntity> _sendViaFirebaseProxy({
    required String message,
    String? sessionId,
    required List<AiChatHistoryEntity> history,
  }) async {
    String? idToken;
    if (FirebaseBootstrap.isInitialized) {
      idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    }

    final response = await _dio.post(
      _aiProxyUrl,
      data: {
        'message': message,
        if (sessionId != null && sessionId.isNotEmpty)
          'conversation_id': sessionId,
        'history': history
            .map((h) => {'role': h.role, 'content': h.content})
            .toList(),
      },
      options: Options(
        headers: {
          if (idToken != null && idToken.isNotEmpty)
            'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
      ),
    );

    final chatResponse = ChatAIResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
    final mapped = LlmChatResponse.fromChatAIResponse(chatResponse);
    return _fromLlmResponse(mapped);
  }

  Future<AiReplyEntity> _sendViaGeminiDirect({
    required String apiKey,
    required String message,
    String? sessionId,
    required List<AiChatHistoryEntity> history,
  }) async {
    final url =
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey';

    final catalog = await _loadFirestoreCatalogForRag();
    final systemPrompt = _buildSystemPrompt(catalog);

    final contents = [
      ...history.map((h) => {
            'role': h.role == 'assistant' ? 'model' : 'user',
            'parts': [
              {'text': h.content}
            ],
          }),
      {
        'role': 'user',
        'parts': [
          {'text': message}
        ],
      },
    ];

    final response = await _dio.post(
      url,
      data: {
        'systemInstruction': {
          'parts': [
            {'text': systemPrompt}
          ]
        },
        'contents': contents,
        'generationConfig': {'responseMimeType': 'application/json'},
      },
    );

    final data = response.data as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? const [];
    final firstText = candidates.isNotEmpty
        ? (candidates.first['content']?['parts']?[0]?['text'] ?? '').toString()
        : '';

    return _parseAndHydrateGeminiResponse(
      rawText: firstText,
      catalog: catalog,
      sessionId: sessionId,
      idPrefix: 'gemini',
    );
  }

  String _buildSystemPrompt(_RagCatalog catalog) {
    return '''
Bạn là Trợ lý Bếp AI & Đi chợ thông minh DNGO (Chợ truyền thống Việt Nam).
Luôn trả lời bằng tiếng Việt tự nhiên, thực tế, ghi nhớ ngữ cảnh hội thoại trước đó và LUÔN trả về JSON chuẩn:
{"response_type":"suggestions"|"text","message":"...","suggestions":{"mon_an":[{"ma_mon_an":"","ten_mon_an":"","hinh_anh":""}],"nguyen_lieu":[{"ma_nguyen_lieu":"","ten_nguyen_lieu":"","don_vi":"","dinh_luong":""}]}}

Quy tắc bắt buộc:
1. Ưu tiên chọn mã `ma_mon_an` và `ma_nguyen_lieu` có trong DANH MỤC CHỢ DNGO bên dưới (khớp đúng món, ngân sách VNĐ, số người ăn và chế độ ăn).
2. Trong trường "message", trình bày rõ: Thời gian nấu, khẩu phần, ước lượng kcal/suất, chi phí dự kiến, các bước chế biến đánh số (1., 2., 3...) và 1 mẹo chọn nguyên liệu tươi.
3. Nếu người dùng hỏi nối tiếp ("cách nấu chi tiết", "đổi món", "rẻ hơn", "tính calo", "tủ lạnh có..."), hãy dựa vào lịch sử hội thoại để phản hồi đúng ý và chỉ đề xuất nguyên liệu cần mua thêm.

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

  AiReplyEntity _parseAndHydrateGeminiResponse({
    required String rawText,
    required _RagCatalog catalog,
    String? sessionId,
    required String idPrefix,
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
          final id = (map['ma_nguyen_lieu'] ?? '').toString();
          final realIng = catalog.ingredientsById[id];
          if (realIng != null) {
            final stallId =
                (realIng['ma_gian_hang'] ?? realIng['stall_id'] ?? 'GH01')
                    .toString();
            final stall = catalog.stallsById[stallId];
            final price =
                (realIng['gia_cuoi'] ?? realIng['gia_goc'] ?? 0).toString();
            final donVi =
                (realIng['don_vi'] ?? map['don_vi'] ?? 'Phần').toString();
            map['hinh_anh'] ??= realIng['hinh_anh']?.toString();
            map['don_vi'] = donVi;
            map['gian_hang_suggest'] = {
              'ma_gian_hang': stallId,
              'ten_gian_hang':
                  (stall?['ten_gian_hang'] ?? 'Gian hàng DNGO').toString(),
              'vi_tri': (stall?['vi_tri'] ?? 'Chợ Bến Thành').toString(),
              'gia': price,
              'don_vi_ban': donVi,
              'so_luong': 1,
            };
            map['actions'] = {
              'can_view_detail': true,
              'can_add_to_cart': true,
              'detail_endpoint': '/api/buyer/nguyen-lieu/$id',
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
          final id = (item['ma_mon_an'] ?? '').toString();
          final realDish = catalog.dishesById[id];
          if (realDish != null &&
              (item['hinh_anh'] == null ||
                  item['hinh_anh'].toString().isEmpty)) {
            item['hinh_anh'] = realDish['hinh_anh']?.toString() ?? '';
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
    return _fromLlmResponse(LlmChatResponse.fromChatAIResponse(chatRes));
  }

  Future<_RagCatalog> _loadFirestoreCatalogForRag() async {
    if (!FirebaseBootstrap.isInitialized) {
      return const _RagCatalog.empty();
    }
    try {
      final db = FirebaseFirestore.instance;
      final results = await Future.wait([
        db.collection('dishes').limit(25).get(),
        db.collection('ingredients').limit(40).get(),
        db.collection('stalls').limit(20).get(),
      ]).timeout(const Duration(seconds: 4));
      final dishSnap = results[0];
      final ingSnap = results[1];
      final stallSnap = results[2];

      final dishesById = <String, Map<String, dynamic>>{};
      final buf = StringBuffer('DANH MỤC CHỢ DNGO HIỆN CÓ:\nMón ăn:\n');
      for (final d in dishSnap.docs) {
        final data = Map<String, dynamic>.from(d.data());
        final id = (data['ma_mon_an'] ?? d.id).toString();
        dishesById[id] = data;
        buf.writeln('- [$id] ${data['ten_mon_an'] ?? ''}');
      }

      final ingredientsById = <String, Map<String, dynamic>>{};
      buf.writeln('Nguyên liệu:');
      for (final i in ingSnap.docs) {
        final data = Map<String, dynamic>.from(i.data());
        final id = (data['ma_nguyen_lieu'] ?? i.id).toString();
        ingredientsById[id] = data;
        final price = data['gia_cuoi'] ?? data['gia_goc'] ?? 0;
        final unit = data['don_vi'] ?? 'Phần';
        buf.writeln('- [$id] ${data['ten_nguyen_lieu'] ?? ''} ($price đ/$unit)');
      }

      final stallsById = <String, Map<String, dynamic>>{
        for (final s in stallSnap.docs) s.id: Map<String, dynamic>.from(s.data()),
      };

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

  Future<AiReplyEntity> _sendViaBackendFallback({
    required String message,
    String? sessionId,
    required List<AiChatHistoryEntity> history,
  }) async {
    final res = await _fallbackService.sendMessage(
      message: message,
      sessionId: sessionId,
      history: history
          .map((h) => LlmChatHistoryItem(role: h.role, content: h.content))
          .toList(),
    );
    return _fromLlmResponse(res);
  }

  AiReplyEntity _fromLlmResponse(LlmChatResponse res) {
    return AiReplyEntity(
      reply: res.reply,
      sessionId: res.sessionId,
      responseType: res.responseType,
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

  AppException _mapDioError(DioException e) {
    final status = e.response?.statusCode;
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return TimeoutException(message: 'Yêu cầu AI quá thời gian chờ.');
    }
    if (e.type == DioExceptionType.connectionError) {
      return NetworkException(message: 'Không có kết nối mạng.');
    }
    if (status == 429) {
      return ServerException(
        message: 'Hệ thống AI đang quá tải (429). Vui lòng thử lại sau.',
        statusCode: 429,
      );
    }
    return ServerException(
      message: 'Lỗi máy chủ AI (${status ?? 'unknown'}).',
      statusCode: status,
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
