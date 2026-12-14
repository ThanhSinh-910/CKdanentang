import 'package:dngo/feature/buyer/ai_scanner/data/datasources/ingredient_semantic_matcher.dart';
import 'package:dngo/feature/buyer/ai_scanner/data/datasources/mlkit_vision_engine.dart';
import 'package:dngo/feature/buyer/ingredient/domain/entities/ingredient_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const matcher = IngredientSemanticMatcher();

  final catalog = <IngredientEntity>[
    const IngredientEntity(
      id: 'NL01',
      name: 'Thịt ba chỉ bò Úc',
      categoryId: 'DM01',
      categoryName: 'Thịt tươi sống',
      finalPrice: 220000,
    ),
    const IngredientEntity(
      id: 'NL02',
      name: 'Thịt ba rọi heo sạch',
      categoryId: 'DM01',
      categoryName: 'Thịt tươi sống',
      finalPrice: 145000,
    ),
    const IngredientEntity(
      id: 'NL03',
      name: 'Đùi gà tươi thả vườn',
      categoryId: 'DM01',
      categoryName: 'Thịt tươi sống',
      finalPrice: 48000,
    ),
    const IngredientEntity(
      id: 'NL04',
      name: 'Trứng gà ta',
      categoryId: 'DM01',
      categoryName: 'Thịt và trứng',
      finalPrice: 32000,
    ),
    const IngredientEntity(
      id: 'NL05',
      name: 'Cá hồi Na Uy phi lê',
      categoryId: 'DM03',
      categoryName: 'Hải sản tươi sống',
      finalPrice: 280000,
    ),
    const IngredientEntity(
      id: 'NL06',
      name: 'Tôm sú tươi sống',
      categoryId: 'DM03',
      categoryName: 'Hải sản tươi sống',
      finalPrice: 185000,
    ),
    const IngredientEntity(
      id: 'NL07',
      name: 'Mực ống tươi',
      categoryId: 'DM03',
      categoryName: 'Hải sản tươi sống',
      finalPrice: 165000,
    ),
    const IngredientEntity(
      id: 'NL08',
      name: 'Nghêu sạch Cửa Đại',
      categoryId: 'DM03',
      categoryName: 'Hải sản tươi sống',
      finalPrice: 45000,
    ),
    const IngredientEntity(
      id: 'NL09',
      name: 'Cà chua Đà Lạt',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 25000,
    ),
    const IngredientEntity(
      id: 'NL10',
      name: 'Rau muống sạch',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 15000,
    ),
    const IngredientEntity(
      id: 'NL11',
      name: 'Cà rốt tươi',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 22000,
    ),
    const IngredientEntity(
      id: 'NL12',
      name: 'Khoai tây vàng',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 28000,
    ),
    const IngredientEntity(
      id: 'NL13',
      name: 'Hành tây Đà Lạt',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 24000,
    ),
    const IngredientEntity(
      id: 'NL14',
      name: 'Tỏi Lý Sơn',
      categoryId: 'DM04',
      categoryName: 'Gia vị',
      finalPrice: 42000,
    ),
    const IngredientEntity(
      id: 'NL15',
      name: 'Gừng tươi',
      categoryId: 'DM04',
      categoryName: 'Gia vị',
      finalPrice: 18000,
    ),
    const IngredientEntity(
      id: 'NL16',
      name: 'Dưa leo sạch',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 19000,
    ),
    const IngredientEntity(
      id: 'NL17',
      name: 'Bí đỏ hồ lô',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 20000,
    ),
    const IngredientEntity(
      id: 'NL18',
      name: 'Nấm kim châm',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 16000,
    ),
    const IngredientEntity(
      id: 'NL19',
      name: 'Bông cải xanh (Súp lơ)',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 35000,
    ),
    const IngredientEntity(
      id: 'NL20',
      name: 'Đậu hũ non',
      categoryId: 'DM05',
      categoryName: 'Đồ khô & khác',
      finalPrice: 12000,
    ),
    const IngredientEntity(
      id: 'NL21',
      name: 'Xoài cát Hòa Lộc',
      categoryId: 'DM02',
      categoryName: 'Trái cây',
      finalPrice: 55000,
    ),
    const IngredientEntity(
      id: 'NL22',
      name: 'Chanh tươi không hạt',
      categoryId: 'DM04',
      categoryName: 'Gia vị',
      finalPrice: 22000,
    ),
    const IngredientEntity(
      id: 'NL23',
      name: 'Bắp cải trắng',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 20000,
    ),
    const IngredientEntity(
      id: 'NL24',
      name: 'Cà tím dài',
      categoryId: 'DM02',
      categoryName: 'Rau củ quả',
      finalPrice: 21000,
    ),
    const IngredientEntity(
      id: 'NL25',
      name: 'Sả cây tươi',
      categoryId: 'DM04',
      categoryName: 'Gia vị',
      finalPrice: 10000,
    ),
  ];

  group('On-Device AI Benchmark (28 cases)', () {
    test('evaluates accuracy and CPU latency across ML Kit labels and OCR lines', () {
      const labelCases = <(String label, String expectedId)>[
        ('Beef', 'NL01'),
        ('Pork', 'NL02'),
        ('Chicken', 'NL03'),
        ('Egg', 'NL04'),
        ('Salmon', 'NL05'),
        ('Shrimp', 'NL06'),
        ('Squid', 'NL07'),
        ('Clam', 'NL08'),
        ('Tomato', 'NL09'),
        ('Carrot', 'NL11'),
        ('Potato', 'NL12'),
        ('Onion', 'NL13'),
        ('Garlic', 'NL14'),
        ('Ginger', 'NL15'),
        ('Cucumber', 'NL16'),
        ('Pumpkin', 'NL17'),
        ('Mushroom', 'NL18'),
        ('Broccoli', 'NL19'),
        ('Tofu', 'NL20'),
        ('Mango', 'NL21'),
        ('Lime', 'NL22'),
        ('Cabbage', 'NL23'),
        ('Eggplant', 'NL24'),
        ('Lemongrass', 'NL25'),
      ];

      const ocrCases = <(String line, String expectedId)>[
        ('500g thịt ba chỉ bò Úc', 'NL01'),
        ('2 bó rau muống sạch', 'NL10'),
        ('1kg tôm sú tươi', 'NL06'),
        ('3 quả cà chua Đà Lạt', 'NL09'),
      ];

      final latenciesUs = <int>[];
      var correct = 0;

      for (final (label, expectedId) in labelCases) {
        final sw = Stopwatch()..start();
        final mapped = matcher.mapRawLabels([RawMlLabel(label: label, confidence: 0.92)]);
        final matched = matcher.matchByDetectedLabels(mapped, catalog);
        sw.stop();
        latenciesUs.add(sw.elapsedMicroseconds);
        if (matched.any((m) => m.ingredient.id == expectedId)) {
          correct++;
        }
      }

      for (final (line, expectedId) in ocrCases) {
        final sw = Stopwatch()..start();
        final extracted = matcher.parseShoppingListLines(line);
        final matched = matcher.matchByShoppingItems(extracted, catalog);
        sw.stop();
        latenciesUs.add(sw.elapsedMicroseconds);
        if (matched.any((m) => m.ingredient.id == expectedId)) {
          correct++;
        }
      }

      final total = labelCases.length + ocrCases.length;
      final accuracyPct = (correct / total) * 100.0;
      latenciesUs.sort();
      final avgLatencyMs =
          latenciesUs.reduce((a, b) => a + b) / latenciesUs.length / 1000.0;
      final p95Index = ((latenciesUs.length - 1) * 0.95).round();
      final p95LatencyMs = latenciesUs[p95Index] / 1000.0;

      // ignore: avoid_print
      print(
        '[AI_BENCHMARK] total=$total correct=$correct accuracy=${accuracyPct.toStringAsFixed(2)}% '
        'avgLatencyMs=${avgLatencyMs.toStringAsFixed(3)} p95LatencyMs=${p95LatencyMs.toStringAsFixed(3)}',
      );

      expect(accuracyPct, greaterThanOrEqualTo(90.0));
      expect(p95LatencyMs, lessThan(50.0));
    });
  });
}
