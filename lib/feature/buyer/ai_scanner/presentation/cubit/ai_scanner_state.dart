import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import '../../domain/entities/ai_scan_result_entity.dart';

class AiScannerState extends Equatable {
  final AiScanMode mode;
  final bool isScanning;
  final bool isAddingToCart;
  final AiScanResultEntity? result;
  final List<AiScanHistoryEntryEntity> history;
  final String? errorMessage;
  final String? successMessage;
  final Uint8List? selectedImageBytes;
  final String? selectedImagePath;
  final String? selectedImageMimeType;
  final String? selectedHintName;
  final bool isCloudAiError;

  const AiScannerState({
    this.mode = AiScanMode.imageLabeling,
    this.isScanning = false,
    this.isAddingToCart = false,
    this.result,
    this.history = const [],
    this.errorMessage,
    this.successMessage,
    this.selectedImageBytes,
    this.selectedImagePath,
    this.selectedImageMimeType,
    this.selectedHintName,
    this.isCloudAiError = false,
  });

  AiScannerState copyWith({
    AiScanMode? mode,
    bool? isScanning,
    bool? isAddingToCart,
    AiScanResultEntity? result,
    bool clearResult = false,
    List<AiScanHistoryEntryEntity>? history,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
    Uint8List? selectedImageBytes,
    bool clearSelectedImage = false,
    String? selectedImagePath,
    String? selectedImageMimeType,
    String? selectedHintName,
    bool? isCloudAiError,
  }) {
    return AiScannerState(
      mode: mode ?? this.mode,
      isScanning: isScanning ?? this.isScanning,
      isAddingToCart: isAddingToCart ?? this.isAddingToCart,
      result: clearResult ? null : (result ?? this.result),
      history: history ?? this.history,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
      selectedImageBytes: clearSelectedImage
          ? null
          : (selectedImageBytes ?? this.selectedImageBytes),
      selectedImagePath: clearSelectedImage
          ? null
          : (selectedImagePath ?? this.selectedImagePath),
      selectedImageMimeType: clearSelectedImage
          ? null
          : (selectedImageMimeType ?? this.selectedImageMimeType),
      selectedHintName: clearSelectedImage
          ? null
          : (selectedHintName ?? this.selectedHintName),
      isCloudAiError:
          clearError ? false : (isCloudAiError ?? this.isCloudAiError),
    );
  }

  @override
  List<Object?> get props => [
        mode,
        isScanning,
        isAddingToCart,
        result,
        history,
        errorMessage,
        successMessage,
        selectedImagePath,
        selectedImageMimeType,
        selectedHintName,
        selectedImageBytes?.length,
        isCloudAiError,
      ];
}
