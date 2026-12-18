import '../../../ingredient/domain/entities/ingredient_entity.dart';

enum AiScanMode { imageLabeling, receiptOcr }

/// Nhãn đối tượng được Google ML Kit nhận diện trên thiết bị.
class DetectedLabelEntity {
  final String label;
  final String vietnameseName;
  final double confidence;

  const DetectedLabelEntity({
    required this.label,
    required this.vietnameseName,
    required this.confidence,
  });
}

/// Dòng nguyên liệu được bóc tách từ ghi chú / hóa đơn OCR.
class ExtractedShoppingItemEntity {
  final String rawLine;
  final String normalizedKeyword;
  final double quantity;
  final String? unit;

  const ExtractedShoppingItemEntity({
    required this.rawLine,
    required this.normalizedKeyword,
    this.quantity = 1,
    this.unit,
  });
}

/// Nguyên liệu trong chợ khớp với kết quả nhận diện On-Device AI.
class MatchedIngredientEntity {
  final IngredientEntity ingredient;
  final double matchScore;
  final String matchedBy;
  final double suggestedQuantity;

  const MatchedIngredientEntity({
    required this.ingredient,
    required this.matchScore,
    required this.matchedBy,
    this.suggestedQuantity = 1,
  });
}

/// Kết quả tổng hợp của một phiên quét On-Device AI.
class AiScanResultEntity {
  final String id;
  final AiScanMode mode;
  final String sourceLabel;
  final List<DetectedLabelEntity> detectedLabels;
  final String recognizedText;
  final List<ExtractedShoppingItemEntity> extractedItems;
  final List<MatchedIngredientEntity> matchedIngredients;
  final DateTime createdAt;
  final String engineName;
  final int? inferenceLatencyMs;
  final bool isCloudAi;
  final String? freshnessNote;

  const AiScanResultEntity({
    required this.id,
    required this.mode,
    required this.sourceLabel,
    this.detectedLabels = const [],
    this.recognizedText = '',
    this.extractedItems = const [],
    this.matchedIngredients = const [],
    required this.createdAt,
    this.engineName = 'Google ML Kit On-Device',
    this.inferenceLatencyMs,
    this.isCloudAi = false,
    this.freshnessNote,
  });
}

/// Lịch sử quét On-Device AI lưu cục bộ.
class AiScanHistoryEntryEntity {
  final String id;
  final AiScanMode mode;
  final String summary;
  final int matchedCount;
  final DateTime createdAt;

  const AiScanHistoryEntryEntity({
    required this.id,
    required this.mode,
    required this.summary,
    required this.matchedCount,
    required this.createdAt,
  });
}
