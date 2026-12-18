import 'dart:convert';
import 'dart:typed_data';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/offline/connectivity_service.dart';
import '../../../../../core/offline/local_database_service.dart';
import '../../../../../core/services/ai_gateway_service.dart';
import '../../../ingredient/domain/entities/ingredient_entity.dart';
import '../../../ingredient/domain/repositories/ingredient_repository.dart';
import '../../domain/entities/ai_scan_result_entity.dart';
import '../../domain/repositories/on_device_ai_repository.dart';
import '../datasources/ingredient_semantic_matcher.dart';
import '../datasources/mlkit_vision_engine.dart';

class OnDeviceAiRepositoryImpl implements OnDeviceAiRepository {
  static const String _historyCollection = 'ai_scan_history';

  final MlKitVisionEngine _visionEngine;
  final IngredientSemanticMatcher _matcher;
  final IngredientRepository _ingredientRepository;
  final LocalDatabaseService _localDb;
  final AiGatewayService? _aiGateway;
  final ConnectivityService? _connectivityService;

  OnDeviceAiRepositoryImpl({
    required MlKitVisionEngine visionEngine,
    IngredientSemanticMatcher matcher = const IngredientSemanticMatcher(),
    required IngredientRepository ingredientRepository,
    required LocalDatabaseService localDb,
    AiGatewayService? aiGateway,
    ConnectivityService? connectivityService,
  })  : _visionEngine = visionEngine,
        _matcher = matcher,
        _ingredientRepository = ingredientRepository,
        _localDb = localDb,
        _aiGateway = aiGateway,
        _connectivityService = connectivityService;

  Future<bool> _canUseCloudAi({
    required Uint8List? imageBytes,
    required bool forceOffline,
  }) async {
    if (forceOffline ||
        imageBytes == null ||
        imageBytes.isEmpty ||
        _aiGateway == null) {
      return false;
    }
    if (_connectivityService == null) return true;
    try {
      return await _connectivityService.isOnline;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<AiScanResultEntity> analyzeIngredientImage({
    required String imagePath,
    String? hintName,
    Uint8List? imageBytes,
    String? mimeType,
    String? marketId,
    bool forceOffline = false,
  }) async {
    final sw = Stopwatch()..start();

    if (await _canUseCloudAi(
      imageBytes: imageBytes,
      forceOffline: forceOffline,
    )) {
      final res = await _analyzeImageWithGeminiVision(
        imagePath: imagePath,
        hintName: hintName,
        imageBytes: imageBytes!,
        mimeType: mimeType ?? 'image/jpeg',
        marketId: marketId,
        stopwatch: sw,
      );
      return res;
    }

    final rawLabels = await _visionEngine.detectImageLabels(
      imagePath: imagePath,
      hintName: hintName,
    );
    final detectedLabels = _matcher.mapRawLabels(rawLabels);
    final catalog = await _loadCatalogSafe(marketId: marketId);
    final matched = _matcher.matchByDetectedLabels(detectedLabels, catalog);
    sw.stop();

    final now = DateTime.now();
    final result = AiScanResultEntity(
      id: 'scan_img_${now.millisecondsSinceEpoch}',
      mode: AiScanMode.imageLabeling,
      sourceLabel: hintName ?? imagePath.split(RegExp(r'[/\\]')).last,
      detectedLabels: detectedLabels,
      matchedIngredients: matched,
      createdAt: now,
      engineName: 'Google ML Kit On-Device (Offline)',
      inferenceLatencyMs: sw.elapsedMilliseconds,
      isCloudAi: false,
    );

    await _saveHistoryEntry(
      AiScanHistoryEntryEntity(
        id: result.id,
        mode: result.mode,
        summary: detectedLabels.isNotEmpty
            ? detectedLabels
                .take(3)
                .map((e) => '${e.vietnameseName} (${(e.confidence * 100).round()}%)')
                .join(', ')
            : result.sourceLabel,
        matchedCount: matched.length,
        createdAt: now,
      ),
    );

    return result;
  }

  Future<AiScanResultEntity> _analyzeImageWithGeminiVision({
    required String imagePath,
    String? hintName,
    required Uint8List imageBytes,
    required String mimeType,
    String? marketId,
    required Stopwatch stopwatch,
  }) async {
    const systemPrompt = '''
Bạn là chuyên gia nhận diện thực phẩm & nguyên liệu chợ truyền thống Việt Nam.
Hãy quan sát ảnh và LUÔN trả về JSON hợp lệ theo đúng cấu trúc:
{
  "items": [
    {
      "english_label": "Pork belly",
      "vietnamese_name": "thịt ba chỉ heo",
      "confidence": 0.96
    }
  ],
  "freshness_tip": "Nhận xét ngắn gọn độ tươi hoặc mẹo chọn/bảo quản (1 câu tiếng Việt)"
}
Quy tắc:
- Nhận diện chính xác từng loại nguyên liệu Việt Nam (phân biệt rõ thịt heo, thịt bò, thịt gà, cá lóc, tôm sú, rau muống, cải ngọt...).
- Tối đa 5 mục quan trọng nhất, sắp xếp theo confidence giảm dần từ 0.0 đến 1.0.
''';

    final aiResult = await _aiGateway!.generateContent(
      systemPrompt: systemPrompt,
      prompt: 'Hãy nhận diện các thực phẩm/nguyên liệu tươi có trong ảnh này.',
      image: AiImageInput(
        bytes: imageBytes,
        mimeType: mimeType,
        fileName: hintName,
      ),
      jsonMode: true,
    );

    final parsed = _decodeJsonMap(aiResult.text);
    final rawItems = parsed['items'];
    final detectedLabels = <DetectedLabelEntity>[];

    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final en = (raw['english_label'] ?? raw['label'] ?? '').toString().trim();
        final vi = (raw['vietnamese_name'] ?? raw['name'] ?? en).toString().trim();
        final confRaw = raw['confidence'];
        final conf = confRaw is num
            ? confRaw.toDouble().clamp(0.1, 1.0)
            : (double.tryParse(confRaw?.toString() ?? '') ?? 0.9).clamp(0.1, 1.0);
        if (vi.isNotEmpty || en.isNotEmpty) {
          detectedLabels.add(
            DetectedLabelEntity(
              label: en.isNotEmpty ? en : vi,
              vietnameseName: vi.isNotEmpty ? vi : en,
              confidence: conf,
            ),
          );
        }
      }
    }

    if (detectedLabels.isEmpty) {
      throw ServerException(
        message:
            'Gemini Vision không nhận diện được thực phẩm rõ ràng trong ảnh này. Hãy thử chụp gần và đủ sáng hơn.',
      );
    }

    final freshnessTip = (parsed['freshness_tip'] ?? '').toString().trim();
    final catalog = await _loadCatalogSafe(marketId: marketId);
    final matched = _matcher.matchByDetectedLabels(detectedLabels, catalog);
    if (stopwatch.isRunning) stopwatch.stop();

    final now = DateTime.now();
    final result = AiScanResultEntity(
      id: 'scan_vision_${now.millisecondsSinceEpoch}',
      mode: AiScanMode.imageLabeling,
      sourceLabel: hintName ?? imagePath.split(RegExp(r'[/\\]')).last,
      detectedLabels: detectedLabels,
      matchedIngredients: matched,
      createdAt: now,
      engineName: 'Gemini Vision (${aiResult.channel.displayLabel})',
      inferenceLatencyMs: stopwatch.elapsedMilliseconds,
      isCloudAi: true,
      freshnessNote: freshnessTip.isNotEmpty ? freshnessTip : null,
    );

    await _saveHistoryEntry(
      AiScanHistoryEntryEntity(
        id: result.id,
        mode: result.mode,
        summary: detectedLabels
            .take(3)
            .map((e) => '${e.vietnameseName} (${(e.confidence * 100).round()}%)')
            .join(', '),
        matchedCount: matched.length,
        createdAt: now,
      ),
    );

    return result;
  }

  @override
  Future<AiScanResultEntity> scanShoppingListImage({
    required String imagePath,
    Uint8List? imageBytes,
    String? mimeType,
    String? marketId,
    bool forceOffline = false,
  }) async {
    final sw = Stopwatch()..start();

    if (await _canUseCloudAi(
      imageBytes: imageBytes,
      forceOffline: forceOffline,
    )) {
      return _scanListWithGeminiVision(
        imagePath: imagePath,
        imageBytes: imageBytes!,
        mimeType: mimeType ?? 'image/jpeg',
        marketId: marketId,
        stopwatch: sw,
      );
    }

    final ocr = await _visionEngine.recognizeTextFromImage(imagePath: imagePath);
    return _buildOcrResult(
      rawText: ocr.fullText,
      sourceLabel: imagePath.split(RegExp(r'[/\\]')).last,
      engineName: ocr.engineName,
      marketId: marketId,
      isCloudAi: false,
      stopwatch: sw,
    );
  }

  Future<AiScanResultEntity> _scanListWithGeminiVision({
    required String imagePath,
    required Uint8List imageBytes,
    required String mimeType,
    String? marketId,
    required Stopwatch stopwatch,
  }) async {
    const systemPrompt = '''
Bạn là AI đọc hóa đơn đi chợ & giấy ghi chú viết tay tiếng Việt có dấu.
Hãy đọc toàn bộ danh sách thực phẩm/nguyên liệu trong ảnh và LUÔN trả về JSON hợp lệ:
{
  "raw_text": "toàn bộ văn bản đọc được theo từng dòng",
  "items": [
    {
      "raw_line": "500g thịt ba chỉ bò",
      "name": "thịt ba chỉ bò",
      "quantity": 500,
      "unit": "g"
    }
  ]
}
''';

    final aiResult = await _aiGateway!.generateContent(
      systemPrompt: systemPrompt,
      prompt:
          'Hãy đọc kỹ danh sách nguyên liệu trong ảnh hóa đơn/ghi chú này (kể cả chữ viết tay tiếng Việt).',
      image: AiImageInput(bytes: imageBytes, mimeType: mimeType),
      jsonMode: true,
    );

    final parsed = _decodeJsonMap(aiResult.text);
    final rawText = (parsed['raw_text'] ?? '').toString().trim();
    final rawItems = parsed['items'];
    final extracted = <ExtractedShoppingItemEntity>[];

    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final name = (raw['name'] ?? raw['raw_line'] ?? '').toString().trim();
        final rawLine = (raw['raw_line'] ?? name).toString().trim();
        if (name.isEmpty && rawLine.isEmpty) continue;
        final qRaw = raw['quantity'];
        final qty = qRaw is num
            ? qRaw.toDouble()
            : (double.tryParse(qRaw?.toString() ?? '') ?? 1.0);
        final unit = raw['unit']?.toString().trim();
        extracted.add(
          ExtractedShoppingItemEntity(
            rawLine: rawLine.isNotEmpty ? rawLine : name,
            normalizedKeyword: _matcher.normalizeVietnamese(
              name.isNotEmpty ? name : rawLine,
            ),
            quantity: qty > 0 ? qty : 1,
            unit: (unit != null && unit.isNotEmpty) ? unit : null,
          ),
        );
      }
    }

    if (extracted.isEmpty && rawText.isNotEmpty) {
      extracted.addAll(_matcher.parseShoppingListLines(rawText));
    }

    if (extracted.isEmpty) {
      throw ServerException(
        message:
            'Không tìm thấy dòng nguyên liệu nào rõ ràng trong ảnh hóa đơn/ghi chú.',
      );
    }

    final catalog = await _loadCatalogSafe(marketId: marketId);
    final matched = _matcher.matchByShoppingItems(extracted, catalog);
    if (stopwatch.isRunning) stopwatch.stop();

    final now = DateTime.now();
    final result = AiScanResultEntity(
      id: 'scan_ocr_vision_${now.millisecondsSinceEpoch}',
      mode: AiScanMode.receiptOcr,
      sourceLabel: imagePath.split(RegExp(r'[/\\]')).last,
      recognizedText: rawText.isNotEmpty
          ? rawText
          : extracted.map((e) => e.rawLine).join('\n'),
      extractedItems: extracted,
      matchedIngredients: matched,
      createdAt: now,
      engineName: 'Gemini Vision OCR (${aiResult.channel.displayLabel})',
      inferenceLatencyMs: stopwatch.elapsedMilliseconds,
      isCloudAi: true,
    );

    await _saveHistoryEntry(
      AiScanHistoryEntryEntity(
        id: result.id,
        mode: result.mode,
        summary: extracted.take(3).map((e) => e.rawLine).join(' • '),
        matchedCount: matched.length,
        createdAt: now,
      ),
    );

    return result;
  }

  @override
  Future<AiScanResultEntity> parseShoppingListText({
    required String rawText,
    String? marketId,
  }) async {
    final sw = Stopwatch()..start();
    return _buildOcrResult(
      rawText: rawText,
      sourceLabel: 'Ghi chú đi chợ',
      engineName: 'On-Device Shopping List Parser',
      marketId: marketId,
      isCloudAi: false,
      stopwatch: sw,
    );
  }

  Future<AiScanResultEntity> _buildOcrResult({
    required String rawText,
    required String sourceLabel,
    required String engineName,
    String? marketId,
    required bool isCloudAi,
    Stopwatch? stopwatch,
  }) async {
    final sw = stopwatch ?? (Stopwatch()..start());
    final extracted = _matcher.parseShoppingListLines(rawText);
    final catalog = await _loadCatalogSafe(marketId: marketId);
    final matched = _matcher.matchByShoppingItems(extracted, catalog);
    if (sw.isRunning) sw.stop();

    final now = DateTime.now();
    final result = AiScanResultEntity(
      id: 'scan_ocr_${now.millisecondsSinceEpoch}',
      mode: AiScanMode.receiptOcr,
      sourceLabel: sourceLabel,
      recognizedText: rawText,
      extractedItems: extracted,
      matchedIngredients: matched,
      createdAt: now,
      engineName: engineName,
      inferenceLatencyMs: sw.elapsedMilliseconds,
      isCloudAi: isCloudAi,
    );

    await _saveHistoryEntry(
      AiScanHistoryEntryEntity(
        id: result.id,
        mode: result.mode,
        summary: extracted.isNotEmpty
            ? extracted.take(3).map((e) => e.rawLine).join(' • ')
            : 'Danh sách trống',
        matchedCount: matched.length,
        createdAt: now,
      ),
    );

    return result;
  }

  static Map<String, dynamic> _decodeJsonMap(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```[a-zA-Z0-9_-]*\s*'), '');
      text = text.replaceFirst(RegExp(r'\s*```\s*$'), '').trim();
    }
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      text = text.substring(start, end + 1);
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  Future<List<IngredientEntity>> _loadCatalogSafe({String? marketId}) async {
    try {
      if (marketId != null && marketId.trim().isNotEmpty) {
        final scoped = await _ingredientRepository.getIngredients(
          page: 1,
          limit: 100,
          marketId: marketId,
        );
        if (scoped.isNotEmpty) return scoped;
      }
      return await _ingredientRepository.getIngredients(page: 1, limit: 100);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveHistoryEntry(AiScanHistoryEntryEntity entry) async {
    await _localDb.putCache(
      key: entry.id,
      collection: _historyCollection,
      payload: {
        'id': entry.id,
        'mode': entry.mode.name,
        'summary': entry.summary,
        'matchedCount': entry.matchedCount,
        'createdAt': entry.createdAt.toIso8601String(),
      },
      updatedAt: entry.createdAt,
    );
  }

  @override
  Future<List<AiScanHistoryEntryEntity>> getScanHistory() async {
    final rows = await _localDb.getCacheByCollection(_historyCollection);
    return rows.map((row) {
      final modeName = (row['mode'] ?? '').toString();
      return AiScanHistoryEntryEntity(
        id: (row['id'] ?? '').toString(),
        mode: modeName == AiScanMode.receiptOcr.name
            ? AiScanMode.receiptOcr
            : AiScanMode.imageLabeling,
        summary: (row['summary'] ?? '').toString(),
        matchedCount: (row['matchedCount'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(row['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<void> clearScanHistory() async {
    await _localDb.clearCache(collection: _historyCollection);
  }
}
