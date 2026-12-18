import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/entities/ai_scan_result_entity.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/repositories/on_device_ai_repository.dart';
import 'package:dngo/feature/buyer/ai_scanner/domain/usecases/ai_scanner_usecases.dart';
import 'package:dngo/feature/buyer/ai_scanner/presentation/cubit/ai_scanner_cubit.dart';
import 'package:dngo/feature/buyer/ai_scanner/presentation/screen/ai_scanner_screen.dart';
import 'package:dngo/feature/buyer/cart/domain/repositories/cart_repository.dart';
import 'package:dngo/feature/buyer/cart/domain/usecases/cart_usecases.dart';
import 'package:dngo/feature/buyer/ingredient/domain/entities/ingredient_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockOnDeviceAiRepository extends Mock implements OnDeviceAiRepository {}

class MockCartRepository extends Mock implements CartRepository {}

void main() {
  late MockOnDeviceAiRepository mockAiRepo;
  late MockCartRepository mockCartRepo;

  const sampleIngredient = IngredientEntity(
    id: 'NL02',
    name: 'Cà chua Đà Lạt',
    categoryId: 'DM02',
    categoryName: 'Rau củ quả',
    finalPrice: 25000,
    sellers: [
      StallSellerEntity(
        stallId: 'GH02',
        stallName: 'Vựa Rau Chú Bảy',
        position: 'B5',
        originalPrice: 25000,
        finalPrice: 25000,
      ),
    ],
  );

  setUp(() async {
    await clearDependencies();
    mockAiRepo = MockOnDeviceAiRepository();
    mockCartRepo = MockCartRepository();

    when(() => mockAiRepo.getScanHistory()).thenAnswer((_) async => const []);
    when(() => mockCartRepo.addToCart(
          ingredientId: any(named: 'ingredientId'),
          stallId: any(named: 'stallId'),
          quantity: any(named: 'quantity'),
          stallName: any(named: 'stallName'),
          ingredientName: any(named: 'ingredientName'),
          imageUrl: any(named: 'imageUrl'),
          price: any(named: 'price'),
        )).thenAnswer((_) async {});
  });

  tearDown(() async {
    await clearDependencies();
  });

  AiScannerCubit buildCubit() => AiScannerCubit(
        analyzeImageUseCase: AnalyzeIngredientImageUseCase(mockAiRepo),
        scanListImageUseCase: ScanShoppingListImageUseCase(mockAiRepo),
        parseListTextUseCase: ParseShoppingListTextUseCase(mockAiRepo),
        getHistoryUseCase: GetAiScanHistoryUseCase(mockAiRepo),
        addToCartUseCase: AddToCartUseCase(mockCartRepo),
      );

  testWidgets('AiScannerScreen renders ML Kit banner, runs sample image scan and adds matched item to cart',
      (tester) async {
    when(() => mockAiRepo.analyzeIngredientImage(
          imagePath: 'sample_tomato.jpg',
          hintName: 'tomato',
        )).thenAnswer(
      (_) async => AiScanResultEntity(
        id: 'scan_w1',
        mode: AiScanMode.imageLabeling,
        sourceLabel: 'tomato',
        detectedLabels: const [
          DetectedLabelEntity(
            label: 'Tomato',
            vietnameseName: 'cà chua',
            confidence: 0.94,
          ),
        ],
        matchedIngredients: const [
          MatchedIngredientEntity(
            ingredient: sampleIngredient,
            matchScore: 0.94,
            matchedBy: 'Tomato (cà chua)',
          ),
        ],
        createdAt: DateTime(2026),
        engineName: 'Google ML Kit Image Labeling (On-Device)',
      ),
    );

    final cubit = buildCubit();

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const AiScannerView(),
        ),
      ),
    );

    expect(
      find.text('Hybrid AI • Gemini Vision (Online) + ML Kit (Offline)'),
      findsOneWidget,
    );

    await tester.tap(find.text('Mẫu: Cà chua'));
    await tester.pumpAndSettle();

    expect(find.text('Tomato (cà chua)'), findsOneWidget);
    expect(find.text('Cà chua Đà Lạt'), findsOneWidget);

    await tester.ensureVisible(find.text('Thêm giỏ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm giỏ'));
    await tester.pumpAndSettle();

    verify(() => mockCartRepo.addToCart(
          ingredientId: 'NL02',
          stallId: 'GH02',
          quantity: 1,
          stallName: 'Vựa Rau Chú Bảy',
          ingredientName: 'Cà chua Đà Lạt',
          imageUrl: '',
          price: 25000,
        )).called(1);

    await cubit.close();
  });

  testWidgets('AiScannerScreen switches to OCR tab and analyzes shopping text',
      (tester) async {
    when(() => mockAiRepo.parseShoppingListText(rawText: '2 quả cà chua'))
        .thenAnswer(
      (_) async => AiScanResultEntity(
        id: 'scan_w2',
        mode: AiScanMode.receiptOcr,
        sourceLabel: 'Ghi chú',
        extractedItems: const [
          ExtractedShoppingItemEntity(
            rawLine: '2 quả cà chua',
            normalizedKeyword: 'ca chua',
            quantity: 2,
            unit: 'quả',
          ),
        ],
        matchedIngredients: const [
          MatchedIngredientEntity(
            ingredient: sampleIngredient,
            matchScore: 0.92,
            matchedBy: '2 quả cà chua',
            suggestedQuantity: 2,
          ),
        ],
        createdAt: DateTime(2026),
      ),
    );

    final cubit = buildCubit();

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const AiScannerView(),
        ),
      ),
    );

    await tester.tap(find.text('Quét danh sách OCR'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '2 quả cà chua');
    await tester.tap(find.text('Phân tích & Tìm nguyên liệu'));
    await tester.pumpAndSettle();

    expect(find.text('Cà chua Đà Lạt'), findsOneWidget);
    await cubit.close();
  });
}
