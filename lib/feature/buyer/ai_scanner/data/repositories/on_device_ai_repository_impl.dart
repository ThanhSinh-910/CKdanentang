import '../../../../../core/offline/local_database_service.dart';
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

  OnDeviceAiRepositoryImpl({
    required MlKitVisionEngine visionEngine,
    IngredientSemanticMatcher matcher = const IngredientSemanticMatcher(),
    required IngredientRepository ingredientRepository,
    required LocalDatabaseService localDb,
  })  : _visionEngine = visionEngine,
        _matcher = matcher,
        _ingredientRepository = ingredientRepository,
        _localDb = localDb;

  @override
  Future<AiScanResultEntity> analyzeIngredientImage({
    required String imagePath,
    String? hintName,
  }) async {
    final sw = Stopwatch()..start();
    final rawLabels = await _visionEngine.detectImageLabels(
      imagePath: imagePath,
      hintName: hintName,
    );
    final detectedLabels = _matcher.mapRawLabels(rawLabels);
    final catalog = await _loadCatalogSafe();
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
      engineName: 'Google ML Kit Image Labeling (On-Device)',
      inferenceLatencyMs: sw.elapsedMilliseconds,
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

  @override
  Future<AiScanResultEntity> scanShoppingListImage({
    required String imagePath,
  }) async {
    final sw = Stopwatch()..start();
    final ocr = await _visionEngine.recognizeTextFromImage(imagePath: imagePath);
    return _buildOcrResult(
      rawText: ocr.fullText,
      sourceLabel: imagePath.split(RegExp(r'[/\\]')).last,
      engineName: ocr.engineName,
      stopwatch: sw,
    );
  }

  @override
  Future<AiScanResultEntity> parseShoppingListText({
    required String rawText,
  }) async {
    final sw = Stopwatch()..start();
    return _buildOcrResult(
      rawText: rawText,
      sourceLabel: 'Ghi chú đi chợ',
      engineName: 'On-Device Shopping List Parser',
      stopwatch: sw,
    );
  }

  Future<AiScanResultEntity> _buildOcrResult({
    required String rawText,
    required String sourceLabel,
    required String engineName,
    Stopwatch? stopwatch,
  }) async {
    final sw = stopwatch ?? (Stopwatch()..start());
    final extracted = _matcher.parseShoppingListLines(rawText);
    final catalog = await _loadCatalogSafe();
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

  Future<List<IngredientEntity>> _loadCatalogSafe() async {
    try {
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
