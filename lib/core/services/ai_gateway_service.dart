import 'dart:async' hide TimeoutException;
import 'dart:async' as dart_async show TimeoutException;
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:firebase_ai/firebase_ai.dart' hide ServerException;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import '../error/app_exception.dart';
import '../utils/app_logger.dart';
import 'local_storage_service.dart';

/// Kênh xử lý AI đang được sử dụng.
enum AiSourceChannel {
  cloudflareProxy,
  firebaseAiLogic,
  geminiDirect,
  offlineLocal,
  mlKitOnDevice,
}

extension AiSourceChannelX on AiSourceChannel {
  String get displayLabel {
    switch (this) {
      case AiSourceChannel.cloudflareProxy:
        return 'Gemini AI • Proxy';
      case AiSourceChannel.firebaseAiLogic:
        return 'Gemini AI • Firebase';
      case AiSourceChannel.geminiDirect:
        return 'Gemini AI • Direct';
      case AiSourceChannel.offlineLocal:
        return 'Offline cục bộ';
      case AiSourceChannel.mlKitOnDevice:
        return 'Offline • ML Kit';
    }
  }

  bool get isCloudAi {
    switch (this) {
      case AiSourceChannel.cloudflareProxy:
      case AiSourceChannel.firebaseAiLogic:
      case AiSourceChannel.geminiDirect:
        return true;
      case AiSourceChannel.offlineLocal:
      case AiSourceChannel.mlKitOnDevice:
        return false;
    }
  }
}

/// Ảnh đầu vào cho AI Multimodal (tương thích cả Android, iOS và Web).
class AiImageInput {
  final Uint8List bytes;
  final String mimeType;
  final String? fileName;

  const AiImageInput({
    required this.bytes,
    this.mimeType = 'image/jpeg',
    this.fileName,
  });
}

/// Một lượt hội thoại truyền cho Gemini.
class AiChatTurn {
  final String role; // 'user' | 'assistant'
  final String content;

  const AiChatTurn({
    required this.role,
    required this.content,
  });
}

/// Kết quả non-streaming từ AiGatewayService.
class AiTextResult {
  final String text;
  final AiSourceChannel channel;
  final String model;
  final int latencyMs;

  const AiTextResult({
    required this.text,
    required this.channel,
    required this.model,
    required this.latencyMs,
  });
}

/// Sự kiện streaming từ AiGatewayService.
class AiStreamChunk {
  final String delta;
  final String accumulated;
  final bool isDone;
  final AiSourceChannel channel;
  final String model;

  const AiStreamChunk({
    required this.delta,
    required this.accumulated,
    required this.isDone,
    required this.channel,
    required this.model,
  });
}

/// Kết quả kiểm tra kết nối AI thực tế.
class AiConnectionTestResult {
  final bool ok;
  final AiSourceChannel? channel;
  final String model;
  final int latencyMs;
  final String message;

  const AiConnectionTestResult({
    required this.ok,
    this.channel,
    required this.model,
    required this.latencyMs,
    required this.message,
  });
}

typedef GatewayFirebaseTextRunner = Future<String> Function({
  required String model,
  required String systemPrompt,
  required List<AiChatTurn> history,
  required String prompt,
  AiImageInput? image,
  required bool jsonMode,
});

typedef GatewayFirebaseStreamRunner = Stream<String> Function({
  required String model,
  required String systemPrompt,
  required List<AiChatTurn> history,
  required String prompt,
  AiImageInput? image,
  required bool jsonMode,
});

/// Lõi điều phối Gemini AI đa tầng 0đ dùng chung cho Người mua, Tiểu thương & Admin:
/// 1. Cloudflare Worker / Backend AI Proxy (`AI_PROXY_URL`).
/// 2. Firebase AI Logic SDK (`FirebaseAI.googleAI()`, gói Spark 0đ).
/// 3. Gemini API Key dự phòng (`GEMINI_API_KEY` từ `--dart-define` hoặc Cài đặt AI).
class AiGatewayService {
  static const String defaultModel = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'gemini-3.8-flash',
  );
  static const String fallbackModel = 'gemini-3.5-flash-lite';
  static const List<String> supportedModels = [
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
  ];

  static const String envAiProxyUrl = String.fromEnvironment(
    'AI_PROXY_URL',
    defaultValue: 'https://dngo-ai-proxy.dngo-market-2026.workers.dev',
  );
  static const String envGeminiApiKey =
      String.fromEnvironment('GEMINI_API_KEY');

  final Dio _dio;
  final LocalStorageService? _localStorage;
  final Future<String?> Function()? _idTokenProvider;
  final bool _enableFirebaseAiLogic;
  final String? _overrideProxyUrl;
  final String? _overrideApiKey;
  final String? _overrideModel;
  final GatewayFirebaseTextRunner? _firebaseTextRunner;
  final GatewayFirebaseStreamRunner? _firebaseStreamRunner;

  AiGatewayService({
    Dio? dio,
    LocalStorageService? localStorage,
    Future<String?> Function()? idTokenProvider,
    bool enableFirebaseAiLogic = true,
    String? overrideProxyUrl,
    String? overrideApiKey,
    String? overrideModel,
    GatewayFirebaseTextRunner? firebaseTextRunner,
    GatewayFirebaseStreamRunner? firebaseStreamRunner,
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 45),
            )),
        _localStorage = localStorage,
        _idTokenProvider = idTokenProvider,
        _enableFirebaseAiLogic = enableFirebaseAiLogic,
        _overrideProxyUrl = overrideProxyUrl,
        _overrideApiKey = overrideApiKey,
        _overrideModel = overrideModel,
        _firebaseTextRunner = firebaseTextRunner,
        _firebaseStreamRunner = firebaseStreamRunner;

  LocalStorageService? get _storage {
    if (_localStorage != null) return _localStorage;
    if (isDependencyRegistered<LocalStorageService>()) {
      return getIt<LocalStorageService>();
    }
    return null;
  }

  /// Đọc URL Proxy ưu tiên: override -> cài đặt lưu trong máy -> `--dart-define`.
  Future<String> resolveProxyUrl() async {
    if (_overrideProxyUrl != null) return _overrideProxyUrl.trim();
    final saved = _storage?.getAiProxyUrl();
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    return envAiProxyUrl.trim();
  }

  static String _sanitizeApiKey(String raw) {
    var clean = raw.trim();
    if (clean.length >= 2 &&
        ((clean.startsWith('"') && clean.endsWith('"')) ||
            (clean.startsWith("'") && clean.endsWith("'")))) {
      clean = clean.substring(1, clean.length - 1).trim();
    }
    return clean;
  }

  /// Đọc Gemini API Key dự phòng: override -> cài đặt lưu trong máy -> `--dart-define`.
  Future<String> resolveApiKey() async {
    if (_overrideApiKey != null) return _sanitizeApiKey(_overrideApiKey);
    try {
      final saved = await _storage?.getGeminiApiKey();
      if (saved != null && saved.trim().isNotEmpty) {
        return _sanitizeApiKey(saved);
      }
    } catch (_) {}
    return _sanitizeApiKey(envGeminiApiKey);
  }

  /// Đọc model đang chọn: override -> cài đặt lưu trong máy -> defaultModel.
  Future<String> resolveModel() async {
    if (_overrideModel != null && _overrideModel.trim().isNotEmpty) {
      return _overrideModel.trim();
    }
    final saved = _storage?.getAiModel();
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    return defaultModel;
  }

  bool get _canRefreshFirebaseToken =>
      _idTokenProvider == null &&
      FirebaseBootstrap.isInitialized &&
      FirebaseAuth.instance.currentUser != null;

  Future<String?> _getIdToken({bool forceRefresh = false}) async {
    if (_idTokenProvider != null) {
      return _idTokenProvider();
    }
    if (!FirebaseBootstrap.isInitialized) return null;
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh);
    } catch (_) {
      return null;
    }
  }

  /// Gọi AI non-streaming (hỗ trợ cả text và Multimodal ảnh).
  Future<AiTextResult> generateContent({
    required String systemPrompt,
    required String prompt,
    List<AiChatTurn> history = const [],
    AiImageInput? image,
    bool jsonMode = true,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final sw = Stopwatch()..start();
    final activeModel = await resolveModel();
    final proxyUrl = await resolveProxyUrl();
    final apiKey = await resolveApiKey();
    Object? proxyError;
    Object? lastError;

    // 1. Cloudflare Worker / Backend AI Proxy
    if (proxyUrl.isNotEmpty) {
      try {
        final result = await _generateViaProxyWithFallback(
          proxyUrl: proxyUrl,
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout);
        sw.stop();
        return AiTextResult(
          text: result.text,
          channel: AiSourceChannel.cloudflareProxy,
          model: result.model,
          latencyMs: sw.elapsedMilliseconds,
        );
      } catch (e) {
        proxyError = e;
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Proxy lỗi: $e');
      }
    }

    // 2. Firebase AI Logic SDK (Spark 0đ)
    if (_enableFirebaseAiLogic &&
        (_firebaseTextRunner != null || FirebaseBootstrap.isInitialized)) {
      try {
        final result = await _generateViaFirebaseWithFallback(
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout);
        sw.stop();
        return AiTextResult(
          text: result.text,
          channel: AiSourceChannel.firebaseAiLogic,
          model: result.model,
          latencyMs: sw.elapsedMilliseconds,
        );
      } catch (e) {
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Firebase AI Logic lỗi: $e');
      }
    }

    // 3. Gemini REST API Key dự phòng
    if (apiKey.isNotEmpty) {
      try {
        final result = await _generateViaDirectWithFallback(
          apiKey: apiKey,
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout);
        sw.stop();
        return AiTextResult(
          text: result.text,
          channel: AiSourceChannel.geminiDirect,
          model: result.model,
          latencyMs: sw.elapsedMilliseconds,
        );
      } catch (e) {
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Gemini Direct lỗi: $e');
      }
    }

    throw buildUnavailableException(proxyError ?? lastError);
  }

  /// Gọi AI dạng SSE Streaming thật trên tất cả 3 tầng.
  Stream<AiStreamChunk> generateContentStream({
    required String systemPrompt,
    required String prompt,
    List<AiChatTurn> history = const [],
    AiImageInput? image,
    bool jsonMode = true,
    Duration timeout = const Duration(seconds: 30),
  }) async* {
    final activeModel = await resolveModel();
    final proxyUrl = await resolveProxyUrl();
    final apiKey = await resolveApiKey();
    Object? proxyError;
    Object? lastError;

    // 1. Cloudflare Worker / Backend AI Proxy Stream
    if (proxyUrl.isNotEmpty) {
      try {
        var completed = false;
        await for (final chunk in _streamViaProxyWithFallback(
          proxyUrl: proxyUrl,
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout)) {
          if (chunk.isDone) completed = true;
          yield chunk;
        }
        if (completed) return;
        proxyError = Exception('AI Proxy stream kết thúc không đầy đủ');
        lastError = proxyError;
      } catch (e) {
        proxyError = e;
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Proxy stream lỗi: $e');
      }
    }

    // 2. Firebase AI Logic Stream
    if (_enableFirebaseAiLogic &&
        (_firebaseStreamRunner != null ||
            _firebaseTextRunner != null ||
            FirebaseBootstrap.isInitialized)) {
      try {
        var completed = false;
        await for (final chunk in _streamViaFirebaseWithFallback(
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout)) {
          if (chunk.isDone) completed = true;
          yield chunk;
        }
        if (completed) return;
        lastError = Exception('Firebase AI Logic stream kết thúc không đầy đủ');
      } catch (e) {
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Firebase AI Stream lỗi: $e');
      }
    }

    // 3. Gemini Direct SSE Stream
    if (apiKey.isNotEmpty) {
      try {
        var completed = false;
        await for (final chunk in _streamViaDirectWithFallback(
          apiKey: apiKey,
          model: activeModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ).timeout(timeout)) {
          if (chunk.isDone) completed = true;
          yield chunk;
        }
        if (completed) return;
        lastError = Exception('Gemini Direct stream kết thúc không đầy đủ');
      } catch (e) {
        lastError = e;
        AppLogger.warning('⚠️ [AiGateway] Gemini Direct stream lỗi: $e');
      }
    }

    throw buildUnavailableException(proxyError ?? lastError);
  }

  /// Kiểm tra kết nối thực tế tới Gemini AI và đo độ trễ.
  Future<AiConnectionTestResult> testConnection() async {
    final sw = Stopwatch()..start();
    final configuredModel = await resolveModel();
    try {
      final res = await generateContent(
        systemPrompt: 'Bạn là kiểm tra kết nối hệ thống.',
        prompt: 'Chỉ trả lời đúng 1 từ: OK',
        jsonMode: false,
        timeout: const Duration(seconds: 15),
      );
      sw.stop();
      return AiConnectionTestResult(
        ok: true,
        channel: res.channel,
        model: res.model,
        latencyMs: sw.elapsedMilliseconds,
        message:
            'Kết nối thành công qua ${res.channel.displayLabel} (${res.model} • ${sw.elapsedMilliseconds} ms).',
      );
    } catch (e) {
      sw.stop();
      return AiConnectionTestResult(
        ok: false,
        model: configuredModel,
        latencyMs: sw.elapsedMilliseconds,
        message: e.toString(),
      );
    }
  }

  // ==================== Tầng 1: Proxy ====================

  static ({String generateUrl, String streamUrl}) resolveProxyEndpoints(
    String rawProxyUrl,
  ) {
    var trimmed = rawProxyUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty &&
        !trimmed.toLowerCase().startsWith('http://') &&
        !trimmed.toLowerCase().startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    if (trimmed.endsWith('/v1/generate')) {
      final base = trimmed.substring(0, trimmed.length - '/v1/generate'.length);
      return (generateUrl: trimmed, streamUrl: '$base/v1/stream');
    }
    if (trimmed.endsWith('/v1/stream')) {
      final base = trimmed.substring(0, trimmed.length - '/v1/stream'.length);
      return (generateUrl: '$base/v1/generate', streamUrl: trimmed);
    }
    if (trimmed.endsWith('/aiChat') || trimmed.endsWith('/aiGenerate')) {
      return (generateUrl: trimmed, streamUrl: trimmed);
    }
    return (
      generateUrl: '$trimmed/v1/generate',
      streamUrl: '$trimmed/v1/stream',
    );
  }

  Map<String, dynamic> _buildProxyBody({
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) {
    return {
      'model': model,
      'systemPrompt': systemPrompt,
      'prompt': prompt,
      'message': prompt,
      'jsonMode': jsonMode,
      'history': history
          .map((h) => {'role': h.role, 'content': h.content})
          .toList(),
      if (image != null && image.bytes.isNotEmpty)
        'image': {
          'mimeType': image.mimeType,
          'base64': base64Encode(image.bytes),
        },
    };
  }

  Future<({String text, String model})> _generateViaProxyWithFallback({
    required String proxyUrl,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    try {
      return await _callProxyGenerate(
        proxyUrl: proxyUrl,
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        return await _callProxyGenerate(
          proxyUrl: proxyUrl,
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
      }
      rethrow;
    }
  }

  Future<({String text, String model})> _callProxyGenerate({
    required String proxyUrl,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    final endpoints = resolveProxyEndpoints(proxyUrl);
    final body = _buildProxyBody(
      model: model,
      systemPrompt: systemPrompt,
      history: history,
      prompt: prompt,
      image: image,
      jsonMode: jsonMode,
    );

    Future<Response<dynamic>> sendPost(String? idToken) {
      return _dio.post<dynamic>(
        endpoints.generateUrl,
        data: body,
        options: Options(
          headers: {
            if (idToken != null && idToken.isNotEmpty)
              'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
        ),
      );
    }

    ({String text, String model}) parseResult(dynamic data) {
      final text = _extractTextFromProxyResponse(data);
      final usedModel = _extractModelFromProxyResponse(data) ?? model;
      return (text: text, model: usedModel);
    }

    final idToken = await _getIdToken();
    try {
      final response = await sendPost(idToken);
      return parseResult(response.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && _canRefreshFirebaseToken) {
        final refreshed = await _getIdToken(forceRefresh: true);
        if (refreshed != null && refreshed.isNotEmpty) {
          final retryResponse = await sendPost(refreshed);
          return parseResult(retryResponse.data);
        }
      }
      rethrow;
    }
  }

  Stream<AiStreamChunk> _streamViaProxyWithFallback({
    required String proxyUrl,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    try {
      yield* _callProxyStream(
        proxyUrl: proxyUrl,
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        yield* _callProxyStream(
          proxyUrl: proxyUrl,
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        return;
      }
      rethrow;
    }
  }

  Stream<AiStreamChunk> _callProxyStream({
    required String proxyUrl,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    if (kIsWeb) {
      // Trên Flutter Web, dio_web_adapter dùng XHR arraybuffer đợi xong toàn bộ
      // mới nhả dữ liệu và dễ treo trên SSE /v1/stream -> gọi thẳng /v1/generate.
      final res = await _callProxyGenerate(
        proxyUrl: proxyUrl,
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
      yield AiStreamChunk(
        delta: res.text,
        accumulated: res.text,
        isDone: true,
        channel: AiSourceChannel.cloudflareProxy,
        model: res.model,
      );
      return;
    }

    final endpoints = resolveProxyEndpoints(proxyUrl);
    final body = _buildProxyBody(
      model: model,
      systemPrompt: systemPrompt,
      history: history,
      prompt: prompt,
      image: image,
      jsonMode: jsonMode,
    );

    Future<Response<dynamic>> sendStreamPost(String? idToken) {
      return _dio.post<dynamic>(
        endpoints.streamUrl,
        data: body,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            if (idToken != null && idToken.isNotEmpty)
              'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
            'Accept': 'text/event-stream',
          },
        ),
      );
    }

    try {
      final idToken = await _getIdToken();
      Response<dynamic> response;
      try {
        response = await sendStreamPost(idToken);
      } on DioException catch (e) {
        if (e.response?.statusCode == 401 && _canRefreshFirebaseToken) {
          final refreshed = await _getIdToken(forceRefresh: true);
          if (refreshed != null && refreshed.isNotEmpty) {
            response = await sendStreamPost(refreshed);
          } else {
            rethrow;
          }
        } else {
          rethrow;
        }
      }

      final headerModel = response.headers.value('x-ai-model')?.trim();
      final effectiveModel =
          (headerModel != null && headerModel.isNotEmpty) ? headerModel : model;

      final data = response.data;
      if (data is ResponseBody) {
        var accumulated = '';
        await for (final eventText in _parseSseLines(data.stream)) {
          accumulated += eventText;
          yield AiStreamChunk(
            delta: eventText,
            accumulated: accumulated,
            isDone: false,
            channel: AiSourceChannel.cloudflareProxy,
            model: effectiveModel,
          );
        }
        if (accumulated.trim().isEmpty) {
          throw Exception('AI Proxy stream không trả về nội dung');
        }
        yield AiStreamChunk(
          delta: '',
          accumulated: accumulated,
          isDone: true,
          channel: AiSourceChannel.cloudflareProxy,
          model: effectiveModel,
        );
        return;
      }

      final text = _extractTextFromProxyResponse(data);
      final bodyModel = _extractModelFromProxyResponse(data) ?? effectiveModel;
      yield AiStreamChunk(
        delta: text,
        accumulated: text,
        isDone: true,
        channel: AiSourceChannel.cloudflareProxy,
        model: bodyModel,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 ||
          endpoints.streamUrl == endpoints.generateUrl) {
        final res = await _callProxyGenerate(
          proxyUrl: proxyUrl,
          model: model,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        yield AiStreamChunk(
          delta: res.text,
          accumulated: res.text,
          isDone: true,
          channel: AiSourceChannel.cloudflareProxy,
          model: res.model,
        );
        return;
      }
      rethrow;
    }
  }

  static String? _extractModelFromProxyResponse(dynamic data) {
    dynamic decoded = data;
    if (decoded is String) {
      final trimmed = decoded.trim();
      if (trimmed.startsWith('{')) {
        try {
          decoded = jsonDecode(trimmed);
        } catch (_) {
          return null;
        }
      }
    }
    if (decoded is Map && decoded['model'] is String) {
      final m = (decoded['model'] as String).trim();
      if (m.isNotEmpty) return m;
    }
    return null;
  }

  static String _extractTextFromProxyResponse(dynamic data) {
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{')) {
        try {
          return _extractTextFromProxyResponse(jsonDecode(trimmed));
        } catch (_) {}
      }
      return data;
    }
    if (data is Map) {
      if (data['text'] is String && (data['text'] as String).isNotEmpty) {
        return data['text'] as String;
      }
      if (data['rawText'] is String && (data['rawText'] as String).isNotEmpty) {
        return data['rawText'] as String;
      }
      if (data['message'] is String && data['success'] == true) {
        return jsonEncode(data);
      }
      final candidates = data['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        return _extractCandidateText(candidates.first);
      }
    }
    throw Exception('Phản hồi từ AI Proxy không đúng định dạng');
  }

  // ==================== Tầng 2: Firebase AI Logic ====================

  Future<({String text, String model})> _generateViaFirebaseWithFallback({
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    try {
      final text = await _invokeFirebaseText(
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
      return (text: text, model: model);
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        final text = await _invokeFirebaseText(
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        return (text: text, model: fallbackModel);
      }
      rethrow;
    }
  }

  Future<String> _invokeFirebaseText({
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    if (_firebaseTextRunner != null) {
      final text = await _firebaseTextRunner(
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
      if (text.trim().isEmpty) {
        throw Exception('Firebase AI Logic trả về nội dung rỗng');
      }
      return text;
    }

    final generativeModel = FirebaseAI.googleAI().generativeModel(
      model: model,
      systemInstruction: Content.system(systemPrompt),
      generationConfig: jsonMode
          ? GenerationConfig(responseMimeType: 'application/json')
          : null,
    );
    final contents = _buildFirebaseContents(
      history: history,
      prompt: prompt,
      image: image,
    );
    final response = await generativeModel.generateContent(contents);
    final text = response.text ?? '';
    if (text.trim().isEmpty) {
      throw Exception('Firebase AI Logic trả về nội dung rỗng');
    }
    return text;
  }

  Stream<AiStreamChunk> _streamViaFirebaseWithFallback({
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    try {
      yield* _invokeFirebaseStream(
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        yield* _invokeFirebaseStream(
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        return;
      }
      rethrow;
    }
  }

  Stream<AiStreamChunk> _invokeFirebaseStream({
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    final Stream<String> rawStream;
    if (_firebaseStreamRunner != null) {
      rawStream = _firebaseStreamRunner(
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
    } else if (_firebaseTextRunner != null) {
      rawStream = Stream.fromFuture(
        _firebaseTextRunner(
          model: model,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        ),
      );
    } else {
      final generativeModel = FirebaseAI.googleAI().generativeModel(
        model: model,
        systemInstruction: Content.system(systemPrompt),
        generationConfig: jsonMode
            ? GenerationConfig(responseMimeType: 'application/json')
            : null,
      );
      final contents = _buildFirebaseContents(
        history: history,
        prompt: prompt,
        image: image,
      );
      rawStream = generativeModel
          .generateContentStream(contents)
          .map((chunk) => chunk.text ?? '');
    }

    var accumulated = '';
    await for (final delta in rawStream) {
      if (delta.isEmpty) continue;
      accumulated += delta;
      yield AiStreamChunk(
        delta: delta,
        accumulated: accumulated,
        isDone: false,
        channel: AiSourceChannel.firebaseAiLogic,
        model: model,
      );
    }
    if (accumulated.trim().isEmpty) {
      throw Exception('Firebase AI Logic stream trả về nội dung rỗng');
    }
    yield AiStreamChunk(
      delta: '',
      accumulated: accumulated,
      isDone: true,
      channel: AiSourceChannel.firebaseAiLogic,
      model: model,
    );
  }

  List<Content> _buildFirebaseContents({
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
  }) {
    final contents = <Content>[
      for (final h in history)
        h.role == 'assistant' || h.role == 'model'
            ? Content.model([TextPart(h.content)])
            : Content.text(h.content),
    ];
    if (image != null && image.bytes.isNotEmpty) {
      contents.add(
        Content.multi([
          TextPart(prompt),
          InlineDataPart(image.mimeType, image.bytes),
        ]),
      );
    } else {
      contents.add(Content.text(prompt));
    }
    return contents;
  }

  // ==================== Tầng 3: Gemini Direct REST ====================

  Map<String, dynamic> _buildGeminiRestPayload({
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) {
    final userParts = <Map<String, dynamic>>[
      {'text': prompt},
      if (image != null && image.bytes.isNotEmpty)
        {
          'inlineData': {
            'mimeType': image.mimeType,
            'data': base64Encode(image.bytes),
          },
        },
    ];

    return {
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt}
        ],
      },
      'contents': [
        ...history.map((h) => {
              'role': h.role == 'assistant' || h.role == 'model'
                  ? 'model'
                  : 'user',
              'parts': [
                {'text': h.content}
              ],
            }),
        {
          'role': 'user',
          'parts': userParts,
        },
      ],
      if (jsonMode)
        'generationConfig': {'responseMimeType': 'application/json'},
    };
  }

  Future<({String text, String model})> _generateViaDirectWithFallback({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    try {
      final text = await _callGeminiDirectGenerate(
        apiKey: apiKey,
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
      return (text: text, model: model);
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        final text = await _callGeminiDirectGenerate(
          apiKey: apiKey,
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        return (text: text, model: fallbackModel);
      }
      rethrow;
    }
  }

  Future<String> _callGeminiDirectGenerate({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async {
    final url =
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';
    final response = await _dio.post<Map<String, dynamic>>(
      url,
      data: _buildGeminiRestPayload(
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      ),
      options: Options(
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
      ),
    );

    final data = response.data ?? const <String, dynamic>{};
    final candidates = data['candidates'] as List<dynamic>? ?? const [];
    final text = candidates.isNotEmpty
        ? _extractCandidateText(candidates.first)
        : '';
    if (text.trim().isEmpty) {
      throw Exception('Gemini API trả về nội dung rỗng');
    }
    return text;
  }

  Stream<AiStreamChunk> _streamViaDirectWithFallback({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    try {
      yield* _callGeminiDirectStream(
        apiKey: apiKey,
        model: model,
        systemPrompt: systemPrompt,
        history: history,
        prompt: prompt,
        image: image,
        jsonMode: jsonMode,
      );
    } catch (e) {
      if (model != fallbackModel && _shouldFallbackModel(e)) {
        yield* _callGeminiDirectStream(
          apiKey: apiKey,
          model: fallbackModel,
          systemPrompt: systemPrompt,
          history: history,
          prompt: prompt,
          image: image,
          jsonMode: jsonMode,
        );
        return;
      }
      rethrow;
    }
  }

  Stream<AiStreamChunk> _callGeminiDirectStream({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String prompt,
    AiImageInput? image,
    required bool jsonMode,
  }) async* {
    final streamUrl =
        'https://generativelanguage.googleapis.com/v1beta/models/$model:streamGenerateContent?alt=sse';
    final payload = _buildGeminiRestPayload(
      systemPrompt: systemPrompt,
      history: history,
      prompt: prompt,
      image: image,
      jsonMode: jsonMode,
    );

    try {
      final response = await _dio.post<dynamic>(
        streamUrl,
        data: payload,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'text/event-stream',
            'x-goog-api-key': apiKey,
          },
        ),
      );

      final data = response.data;
      if (data is ResponseBody) {
        var accumulated = '';
        await for (final delta in _parseSseLines(data.stream)) {
          accumulated += delta;
          yield AiStreamChunk(
            delta: delta,
            accumulated: accumulated,
            isDone: false,
            channel: AiSourceChannel.geminiDirect,
            model: model,
          );
        }
        if (accumulated.trim().isEmpty) {
          throw Exception('Gemini SSE stream trả về nội dung rỗng');
        }
        yield AiStreamChunk(
          delta: '',
          accumulated: accumulated,
          isDone: true,
          channel: AiSourceChannel.geminiDirect,
          model: model,
        );
        return;
      }
    } catch (e) {
      if (_shouldFallbackModel(e)) rethrow;
      // Nếu Web/adapter không hỗ trợ ResponseType.stream, fallback sang :generateContent thường
      final status = e is DioException ? e.response?.statusCode : null;
      if (status == 401 || status == 403 || status == 429) rethrow;
    }

    final text = await _callGeminiDirectGenerate(
      apiKey: apiKey,
      model: model,
      systemPrompt: systemPrompt,
      history: history,
      prompt: prompt,
      image: image,
      jsonMode: jsonMode,
    );
    yield AiStreamChunk(
      delta: text,
      accumulated: text,
      isDone: true,
      channel: AiSourceChannel.geminiDirect,
      model: model,
    );
  }

  // ==================== Helpers ====================

  static Stream<String> _parseSseLines(Stream<Uint8List> byteStream) async* {
    final lines = byteStream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final rawLine in lines) {
      final line = rawLine.trim();
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;

      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          if (decoded['delta'] is String &&
              (decoded['delta'] as String).isNotEmpty) {
            yield decoded['delta'] as String;
            continue;
          }
          if (decoded['text'] is String &&
              (decoded['text'] as String).isNotEmpty) {
            yield decoded['text'] as String;
            continue;
          }
          final candidates = decoded['candidates'];
          if (candidates is List && candidates.isNotEmpty) {
            final text = _extractCandidateText(candidates.first);
            if (text.isNotEmpty) {
              yield text;
            }
          }
        }
      } catch (_) {
        // Bỏ qua chunk SSE không hoàn chỉnh
      }
    }
  }

  static String _extractCandidateText(dynamic candidate) {
    if (candidate is! Map) return '';
    final content = candidate['content'];
    if (content is! Map) return '';
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return '';
    final buf = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        buf.write(part['text']);
      }
    }
    return buf.toString();
  }

  static bool _shouldFallbackModel(Object error) {
    if (error is DioException) {
      final code = error.response?.statusCode;
      if (code == 404 || code == 502 || code == 503 || code == 504) {
        return true;
      }
    }
    final lower = error.toString().toLowerCase();
    return lower.contains('404') ||
        lower.contains('503') ||
        lower.contains('not found') ||
        lower.contains('unsupported model') ||
        lower.contains('model is not supported') ||
        lower.contains('not_found') ||
        lower.contains('unavailable') ||
        lower.contains('high demand') ||
        lower.contains('overloaded');
  }

  AppException buildUnavailableException(Object? lastError) {
    if (lastError == null) {
      return ServerException(
        statusCode: 503,
        message:
            'Chưa cấu hình kênh AI thật. Vui lòng nhập AI Proxy URL, bật Firebase AI Logic hoặc nhập GEMINI_API_KEY trong mục Cài đặt Gemini AI.',
      );
    }
    if (lastError is AppException) {
      return lastError;
    }
    if (lastError is TimeoutException ||
        lastError is dart_async.TimeoutException) {
      return TimeoutException(message: 'Yêu cầu Gemini AI quá thời gian chờ.');
    }
    if (lastError is DioException) {
      return mapDioError(lastError);
    }
    final lower = lastError.toString().toLowerCase();
    if (lower.contains('429') ||
        lower.contains('quota') ||
        lower.contains('resource_exhausted')) {
      return ServerException(
        statusCode: 429,
        message:
            'Hệ thống Gemini AI đang quá tải hoặc hết hạn mức (429). Vui lòng thử lại sau giây lát.',
      );
    }
    if (lower.contains('401') ||
        lower.contains('403') ||
        lower.contains('api key') ||
        lower.contains('api_key') ||
        lower.contains('permission_denied') ||
        lower.contains('unauthenticated') ||
        lower.contains('chưa kích hoạt') ||
        lower.contains('not enabled')) {
      return ServerException(
        statusCode: 403,
        message:
            'Không thể xác thực Gemini AI (Firebase AI Logic chưa bật hoặc GEMINI_API_KEY/Proxy chưa hợp lệ). Vui lòng kiểm tra trong mục Cài đặt Gemini AI.',
      );
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return TimeoutException(message: 'Yêu cầu Gemini AI quá thời gian chờ.');
    }
    return ServerException(
      message:
          'Không thể kết nối Gemini AI thật. Vui lòng kiểm tra kết nối mạng hoặc Cài đặt Gemini AI.',
      error: lastError,
    );
  }

  static String? _extractServerErrorMessage(dynamic rawData) {
    dynamic decoded = rawData;
    if (decoded is String) {
      final trimmed = decoded.trim();
      if (trimmed.isEmpty) return null;
      if (trimmed.startsWith('{')) {
        try {
          decoded = jsonDecode(trimmed);
        } catch (_) {
          return _truncateErrorMessage(trimmed);
        }
      } else {
        return _truncateErrorMessage(trimmed);
      }
    }
    if (decoded is Map) {
      final errorObj = decoded['error'];
      final nestedMsg =
          errorObj is Map ? errorObj['message']?.toString().trim() : null;
      final msg = decoded['message']?.toString().trim();
      final details = decoded['details']?.toString().trim();
      final parts = <String>[
        if (msg != null && msg.isNotEmpty) msg,
        if (nestedMsg != null &&
            nestedMsg.isNotEmpty &&
            (msg == null || !msg.contains(nestedMsg)))
          nestedMsg,
        if (details != null &&
            details.isNotEmpty &&
            (msg == null || !msg.contains(details)) &&
            (nestedMsg == null || !nestedMsg.contains(details)))
          details,
      ];
      if (parts.isEmpty) return null;
      return _truncateErrorMessage(parts.join(' • '));
    }
    return null;
  }

  static String _truncateErrorMessage(String raw) {
    final redacted = raw
        .replaceAll(
          RegExp(r'(AQ\.[A-Za-z0-9._-]{8,}|AIza[A-Za-z0-9_-]{8,})'),
          '[REDACTED_KEY]',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (redacted.length <= 180) return redacted;
    return '${redacted.substring(0, 177)}...';
  }

  AppException mapDioError(DioException e) {
    final status = e.response?.statusCode;
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return TimeoutException(message: 'Yêu cầu AI quá thời gian chờ.');
    }
    if (e.type == DioExceptionType.connectionError) {
      return NetworkException(message: 'Không có kết nối mạng.');
    }
    final detail = _extractServerErrorMessage(e.response?.data);
    if (status == 429) {
      return ServerException(
        message: detail != null
            ? 'Hệ thống AI đang quá tải (429): $detail'
            : 'Hệ thống AI đang quá tải (429). Vui lòng thử lại sau.',
        statusCode: 429,
      );
    }
    if (status == 401 || status == 403) {
      return ServerException(
        message: detail != null
            ? 'Không thể xác thực kênh AI ($status): $detail'
            : 'Không thể xác thực kênh AI ($status). Vui lòng kiểm tra đăng nhập hoặc Cài đặt AI.',
        statusCode: status,
      );
    }
    return ServerException(
      message: detail != null
          ? 'Lỗi máy chủ AI (${status ?? 'unknown'}): $detail'
          : 'Lỗi máy chủ AI (${status ?? 'unknown'}).',
      statusCode: status,
      error: e,
    );
  }
}
