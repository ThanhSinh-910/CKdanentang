import 'dart:typed_data';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/usecase/usecase.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../cart/domain/usecases/cart_usecases.dart';
import '../../../home/presentation/widgets/market_picker_sheet.dart';
import '../../domain/entities/ai_scan_result_entity.dart';
import '../../domain/usecases/ai_scanner_usecases.dart';
import 'ai_scanner_state.dart';

class AiScannerCubit extends Cubit<AiScannerState> {
  final AnalyzeIngredientImageUseCase _analyzeImageUseCase;
  final ScanShoppingListImageUseCase _scanListImageUseCase;
  final ScanShoppingListImageWithBytesUseCase? _scanListImageWithBytesUseCase;
  final ParseShoppingListTextUseCase _parseListTextUseCase;
  final GetAiScanHistoryUseCase _getHistoryUseCase;
  final AddToCartUseCase? _addToCartUseCase;

  AiScannerCubit({
    AnalyzeIngredientImageUseCase? analyzeImageUseCase,
    ScanShoppingListImageUseCase? scanListImageUseCase,
    ScanShoppingListImageWithBytesUseCase? scanListImageWithBytesUseCase,
    ParseShoppingListTextUseCase? parseListTextUseCase,
    GetAiScanHistoryUseCase? getHistoryUseCase,
    AddToCartUseCase? addToCartUseCase,
  })  : _analyzeImageUseCase =
            analyzeImageUseCase ?? getIt<AnalyzeIngredientImageUseCase>(),
        _scanListImageUseCase =
            scanListImageUseCase ?? getIt<ScanShoppingListImageUseCase>(),
        _scanListImageWithBytesUseCase = scanListImageWithBytesUseCase ??
            (isDependencyRegistered<ScanShoppingListImageWithBytesUseCase>()
                ? getIt<ScanShoppingListImageWithBytesUseCase>()
                : null),
        _parseListTextUseCase =
            parseListTextUseCase ?? getIt<ParseShoppingListTextUseCase>(),
        _getHistoryUseCase =
            getHistoryUseCase ?? getIt<GetAiScanHistoryUseCase>(),
        _addToCartUseCase = addToCartUseCase ??
            (isDependencyRegistered<AddToCartUseCase>()
                ? getIt<AddToCartUseCase>()
                : null),
        super(const AiScannerState());

  Future<void> loadHistory() async {
    try {
      final items = await _getHistoryUseCase(const NoParams());
      if (!isClosed) {
        emit(state.copyWith(history: items));
      }
    } catch (_) {}
  }

  void switchMode(AiScanMode mode) {
    emit(state.copyWith(
      mode: mode,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void clearSelectedImage() {
    emit(state.copyWith(clearSelectedImage: true));
  }

  Future<void> scanImage(
    String imagePath, {
    String? hintName,
    Uint8List? imageBytes,
    String? mimeType,
    String? marketId,
    bool forceOffline = false,
  }) async {
    if (imagePath.trim().isEmpty) return;

    final hasBytes = imageBytes != null && imageBytes.isNotEmpty;
    final resolvedMarketId = hasBytes
        ? (marketId ?? MarketSessionController.activeMarket.value.id)
        : marketId;

    emit(state.copyWith(
      isScanning: true,
      clearError: true,
      clearSuccess: true,
      selectedImageBytes: imageBytes,
      selectedImagePath: imagePath,
      selectedImageMimeType: mimeType,
      selectedHintName: hintName,
      clearSelectedImage: !hasBytes,
    ));

    try {
      final AiScanResultEntity result;
      if (state.mode == AiScanMode.imageLabeling) {
        result = await _analyzeImageUseCase(
          AnalyzeIngredientImageParams(
            imagePath: imagePath,
            hintName: hintName,
            imageBytes: imageBytes,
            mimeType: mimeType,
            marketId: resolvedMarketId,
            forceOffline: forceOffline,
          ),
        );
      } else if (hasBytes && _scanListImageWithBytesUseCase != null) {
        result = await _scanListImageWithBytesUseCase(
          ScanShoppingListImageParams(
            imagePath: imagePath,
            imageBytes: imageBytes,
            mimeType: mimeType,
            marketId: resolvedMarketId,
            forceOffline: forceOffline,
          ),
        );
      } else {
        result = await _scanListImageUseCase(imagePath);
      }

      final history = await _getHistoryUseCase(const NoParams());
      if (!isClosed) {
        emit(state.copyWith(
          isScanning: false,
          result: result,
          history: history,
        ));
      }
    } catch (e) {
      if (!isClosed) {
        final readable = e is AppException
            ? e.message
            : 'Không thể phân tích ảnh: $e';
        emit(state.copyWith(
          isScanning: false,
          errorMessage: readable,
          isCloudAiError: hasBytes && !forceOffline,
        ));
      }
    }
  }

  /// Quét lại ảnh đang chọn bằng bộ ML Kit On-Device Offline khi Gemini Cloud lỗi.
  Future<void> retryScanOffline() async {
    final path = state.selectedImagePath;
    if (path == null || path.isEmpty) return;
    await scanImage(
      path,
      hintName: state.selectedHintName,
      imageBytes: state.selectedImageBytes,
      mimeType: state.selectedImageMimeType,
      forceOffline: true,
    );
  }

  /// Thử lại phân tích ảnh đang chọn bằng Gemini Vision Cloud.
  Future<void> retryLastImageScan() async {
    final path = state.selectedImagePath;
    if (path == null || path.isEmpty) return;
    await scanImage(
      path,
      hintName: state.selectedHintName,
      imageBytes: state.selectedImageBytes,
      mimeType: state.selectedImageMimeType,
      forceOffline: false,
    );
  }

  Future<void> analyzeShoppingText(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      emit(state.copyWith(
        errorMessage: 'Vui lòng nhập hoặc dán danh sách nguyên liệu cần tìm.',
        clearSuccess: true,
      ));
      return;
    }

    emit(state.copyWith(
      mode: AiScanMode.receiptOcr,
      isScanning: true,
      clearError: true,
      clearSuccess: true,
    ));

    try {
      final result = await _parseListTextUseCase(trimmed);
      final history = await _getHistoryUseCase(const NoParams());
      if (!isClosed) {
        emit(state.copyWith(
          isScanning: false,
          result: result,
          history: history,
        ));
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(
          isScanning: false,
          errorMessage: 'Không thể bóc tách danh sách: $e',
        ));
      }
    }
  }

  Future<void> addMatchedToCart(MatchedIngredientEntity match) async {
    final addUseCase = _addToCartUseCase;
    if (addUseCase == null) {
      emit(state.copyWith(
        errorMessage: 'Chưa khởi tạo chức năng giỏ hàng.',
        clearSuccess: true,
      ));
      return;
    }

    final ing = match.ingredient;
    final firstSeller = ing.sellers.isNotEmpty ? ing.sellers.first : null;
    final stallId = firstSeller?.stallId ?? 'GH_DEFAULT';
    final stallName = firstSeller?.stallName ?? 'Gian hàng DNGO';
    final price = firstSeller?.finalPrice ??
        ing.finalPrice ??
        ing.originalPrice ??
        0;

    emit(state.copyWith(
      isAddingToCart: true,
      clearError: true,
      clearSuccess: true,
    ));

    try {
      await addUseCase(
        AddToCartParams(
          ingredientId: ing.id,
          stallId: stallId,
          quantity: match.suggestedQuantity,
          stallName: stallName,
          ingredientName: ing.name,
          imageUrl: ing.imageUrl ?? '',
          price: price,
        ),
      );
      refreshCartBadge();
      if (!isClosed) {
        emit(state.copyWith(
          isAddingToCart: false,
          successMessage: 'Đã thêm "${ing.name}" vào giỏ hàng',
        ));
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(
          isAddingToCart: false,
          errorMessage: 'Không thể thêm vào giỏ hàng: $e',
        ));
      }
    }
  }

  /// Thêm toàn bộ nguyên liệu khớp vào giỏ hàng trong một chạm
  Future<int> addAllMatchedToCart() async {
    final addUseCase = _addToCartUseCase;
    final matches = state.result?.matchedIngredients ?? const [];
    if (addUseCase == null || matches.isEmpty) return 0;

    emit(state.copyWith(
      isAddingToCart: true,
      clearError: true,
      clearSuccess: true,
    ));

    var added = 0;
    try {
      for (final match in matches) {
        final ing = match.ingredient;
        final firstSeller = ing.sellers.isNotEmpty ? ing.sellers.first : null;
        final stallId = firstSeller?.stallId ?? 'GH_DEFAULT';
        final stallName = firstSeller?.stallName ?? 'Gian hàng DNGO';
        final price = firstSeller?.finalPrice ??
            ing.finalPrice ??
            ing.originalPrice ??
            0;

        await addUseCase(
          AddToCartParams(
            ingredientId: ing.id,
            stallId: stallId,
            quantity: match.suggestedQuantity,
            stallName: stallName,
            ingredientName: ing.name,
            imageUrl: ing.imageUrl ?? '',
            price: price,
          ),
        );
        added++;
      }
      refreshCartBadge();
      if (!isClosed) {
        emit(state.copyWith(
          isAddingToCart: false,
          successMessage: 'Đã thêm tất cả $added nguyên liệu vào giỏ hàng',
        ));
      }
      return added;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(
          isAddingToCart: false,
          errorMessage: 'Không thể thêm tất cả vào giỏ hàng: $e',
        ));
      }
      return added;
    }
  }
}
