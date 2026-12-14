import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/usecase/usecase.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../cart/domain/usecases/cart_usecases.dart';
import '../../domain/entities/ai_scan_result_entity.dart';
import '../../domain/usecases/ai_scanner_usecases.dart';
import 'ai_scanner_state.dart';

class AiScannerCubit extends Cubit<AiScannerState> {
  final AnalyzeIngredientImageUseCase _analyzeImageUseCase;
  final ScanShoppingListImageUseCase _scanListImageUseCase;
  final ParseShoppingListTextUseCase _parseListTextUseCase;
  final GetAiScanHistoryUseCase _getHistoryUseCase;
  final AddToCartUseCase? _addToCartUseCase;

  AiScannerCubit({
    AnalyzeIngredientImageUseCase? analyzeImageUseCase,
    ScanShoppingListImageUseCase? scanListImageUseCase,
    ParseShoppingListTextUseCase? parseListTextUseCase,
    GetAiScanHistoryUseCase? getHistoryUseCase,
    AddToCartUseCase? addToCartUseCase,
  })  : _analyzeImageUseCase =
            analyzeImageUseCase ?? getIt<AnalyzeIngredientImageUseCase>(),
        _scanListImageUseCase =
            scanListImageUseCase ?? getIt<ScanShoppingListImageUseCase>(),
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

  Future<void> scanImage(String imagePath, {String? hintName}) async {
    if (imagePath.trim().isEmpty) return;

    emit(state.copyWith(
      isScanning: true,
      clearError: true,
      clearSuccess: true,
    ));

    try {
      final result = state.mode == AiScanMode.imageLabeling
          ? await _analyzeImageUseCase(
              AnalyzeIngredientImageParams(
                imagePath: imagePath,
                hintName: hintName,
              ),
            )
          : await _scanListImageUseCase(imagePath);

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
          errorMessage: 'Không thể phân tích ảnh: $e',
        ));
      }
    }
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
