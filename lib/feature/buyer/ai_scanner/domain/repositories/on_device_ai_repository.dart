import 'dart:typed_data';
import '../entities/ai_scan_result_entity.dart';

/// Repository trừu tượng cho tính năng Quét AI Hybrid (Gemini Vision Online + ML Kit Offline).
abstract interface class OnDeviceAiRepository {
  Future<AiScanResultEntity> analyzeIngredientImage({
    required String imagePath,
    String? hintName,
    Uint8List? imageBytes,
    String? mimeType,
    String? marketId,
    bool forceOffline = false,
  });

  Future<AiScanResultEntity> scanShoppingListImage({
    required String imagePath,
    Uint8List? imageBytes,
    String? mimeType,
    String? marketId,
    bool forceOffline = false,
  });

  Future<AiScanResultEntity> parseShoppingListText({
    required String rawText,
    String? marketId,
  });

  Future<List<AiScanHistoryEntryEntity>> getScanHistory();

  Future<void> clearScanHistory();
}
