import 'dart:typed_data';
import '../../../../../core/usecase/usecase.dart';
import '../entities/ai_scan_result_entity.dart';
import '../repositories/on_device_ai_repository.dart';

class AnalyzeIngredientImageParams {
  final String imagePath;
  final String? hintName;
  final Uint8List? imageBytes;
  final String? mimeType;
  final String? marketId;
  final bool forceOffline;

  const AnalyzeIngredientImageParams({
    required this.imagePath,
    this.hintName,
    this.imageBytes,
    this.mimeType,
    this.marketId,
    this.forceOffline = false,
  });
}

class AnalyzeIngredientImageUseCase
    implements UseCase<AiScanResultEntity, AnalyzeIngredientImageParams> {
  final OnDeviceAiRepository _repository;

  const AnalyzeIngredientImageUseCase(this._repository);

  @override
  Future<AiScanResultEntity> call(AnalyzeIngredientImageParams params) {
    return _repository.analyzeIngredientImage(
      imagePath: params.imagePath,
      hintName: params.hintName,
      imageBytes: params.imageBytes,
      mimeType: params.mimeType,
      marketId: params.marketId,
      forceOffline: params.forceOffline,
    );
  }
}

class ScanShoppingListImageParams {
  final String imagePath;
  final Uint8List? imageBytes;
  final String? mimeType;
  final String? marketId;
  final bool forceOffline;

  const ScanShoppingListImageParams({
    required this.imagePath,
    this.imageBytes,
    this.mimeType,
    this.marketId,
    this.forceOffline = false,
  });
}

class ScanShoppingListImageWithBytesUseCase
    implements UseCase<AiScanResultEntity, ScanShoppingListImageParams> {
  final OnDeviceAiRepository _repository;

  const ScanShoppingListImageWithBytesUseCase(this._repository);

  @override
  Future<AiScanResultEntity> call(ScanShoppingListImageParams params) {
    return _repository.scanShoppingListImage(
      imagePath: params.imagePath,
      imageBytes: params.imageBytes,
      mimeType: params.mimeType,
      marketId: params.marketId,
      forceOffline: params.forceOffline,
    );
  }
}

class ScanShoppingListImageUseCase
    implements UseCase<AiScanResultEntity, String> {
  final OnDeviceAiRepository _repository;

  const ScanShoppingListImageUseCase(this._repository);

  @override
  Future<AiScanResultEntity> call(String imagePath) {
    return _repository.scanShoppingListImage(imagePath: imagePath);
  }
}

class ParseShoppingListTextUseCase
    implements UseCase<AiScanResultEntity, String> {
  final OnDeviceAiRepository _repository;

  const ParseShoppingListTextUseCase(this._repository);

  @override
  Future<AiScanResultEntity> call(String rawText) {
    return _repository.parseShoppingListText(rawText: rawText);
  }
}

class GetAiScanHistoryUseCase
    implements UseCase<List<AiScanHistoryEntryEntity>, NoParams> {
  final OnDeviceAiRepository _repository;

  const GetAiScanHistoryUseCase(this._repository);

  @override
  Future<List<AiScanHistoryEntryEntity>> call(NoParams params) {
    return _repository.getScanHistory();
  }
}
