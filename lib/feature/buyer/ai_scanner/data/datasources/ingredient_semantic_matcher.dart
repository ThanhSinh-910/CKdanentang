import '../../../ingredient/domain/entities/ingredient_entity.dart';
import '../../domain/entities/ai_scan_result_entity.dart';
import 'mlkit_vision_engine.dart';

/// Bộ dịch ngữ nghĩa Anh–Việt cho nhãn Google ML Kit & bóc tách danh sách đi chợ OCR.
class IngredientSemanticMatcher {
  const IngredientSemanticMatcher();

  static const Map<String, List<String>> _englishToVietnameseTerms = {
    'meat': ['thịt', 'ba chỉ', 'sườn', 'nạc'],
    'beef': ['thịt bò', 'bò', 'ba chỉ bò', 'bắp bò', 'thăn bò', 'gầu bò'],
    'pork': ['thịt heo', 'heo', 'ba rọi', 'sườn non', 'nạc vai', 'thịt lợn'],
    'ribs': ['sườn', 'sườn non'],
    'chicken': ['thịt gà', 'gà', 'ức gà', 'đùi gà', 'cánh gà'],
    'poultry': ['gà', 'vịt', 'trứng'],
    'duck': ['vịt', 'thịt vịt'],
    'fish': ['cá', 'cá thu', 'cá hồi', 'cá lóc', 'cá basa', 'cá nục'],
    'salmon': ['cá hồi'],
    'seafood': ['tôm', 'cá', 'mực', 'cua', 'nghêu', 'hải sản'],
    'shrimp': ['tôm', 'tôm sú', 'tôm thẻ'],
    'prawn': ['tôm', 'tôm sú', 'tôm thẻ'],
    'crab': ['cua', 'ghẹ'],
    'squid': ['mực', 'mực ống'],
    'clam': ['nghêu', 'ngao'],
    'shellfish': ['nghêu', 'sò', 'hải sản'],
    'egg': ['trứng', 'trứng gà', 'trứng vịt', 'trứng cút'],
    'vegetable': ['rau', 'cải', 'cà chua', 'cà rốt', 'khoai', 'hành'],
    'leaf vegetable': ['rau muống', 'cải ngọt', 'xà lách', 'rau cải', 'mồng tơi', 'rau răm', 'húng quế'],
    'cabbage': ['bắp cải', 'cải thảo'],
    'spinach': ['rau chân vịt', 'mồng tơi', 'rau muống'],
    'lettuce': ['xà lách'],
    'tomato': ['cà chua'],
    'carrot': ['cà rốt'],
    'potato': ['khoai tây', 'khoai lang'],
    'sweet potato': ['khoai lang'],
    'onion': ['hành tây', 'hành tím', 'hành lá'],
    'garlic': ['tỏi'],
    'ginger': ['gừng'],
    'chili': ['ớt'],
    'pepper': ['ớt', 'tiêu'],
    'cucumber': ['dưa leo', 'dưa chuột'],
    'pumpkin': ['bí đỏ'],
    'squash': ['bí xanh', 'bí đao', 'bầu', 'mướp'],
    'bitter melon': ['khổ qua', 'mướp đắng'],
    'mushroom': ['nấm', 'nấm hương', 'nấm rơm', 'nấm kim châm'],
    'corn': ['bắp', 'ngô'],
    'broccoli': ['súp lơ', 'bông cải'],
    'cauliflower': ['súp lơ trắng', 'bông cải'],
    'eggplant': ['cà tím'],
    'okra': ['đậu bắp'],
    'green bean': ['đậu que', 'đậu đũa'],
    'herb': ['rau thơm', 'ngò rí', 'hành lá', 'rau răm', 'húng quế', 'tía tô'],
    'basil': ['húng quế'],
    'cilantro': ['ngò rí', 'rau mùi'],
    'lemongrass': ['sả'],
    'spice': ['gia vị', 'tiêu', 'tỏi', 'hành', 'nước mắm', 'mật ong'],
    'honey': ['mật ong'],
    'fruit': ['trái cây', 'cam', 'táo', 'chuối', 'xoài', 'dưa hấu', 'chanh', 'bơ'],
    'avocado': ['bơ', 'bơ sáp'],
    'apple': ['táo'],
    'banana': ['chuối'],
    'orange': ['cam'],
    'lemon': ['chanh'],
    'lime': ['chanh'],
    'mango': ['xoài'],
    'watermelon': ['dưa hấu'],
    'pineapple': ['dứa', 'thơm'],
    'tofu': ['đậu hũ', 'đậu phụ'],
    'rice': ['gạo', 'gạo tấm', 'gạo lứt', 'nếp'],
    'noodle': ['bún', 'phở', 'miến', 'bánh phở'],
    'food': ['thịt', 'rau', 'cá', 'trứng', 'tôm'],
    'ingredient': ['thịt', 'rau', 'cá', 'gia vị'],
  };

  /// Chuẩn hóa chuỗi tiếng Việt (bỏ dấu & chuyển chữ thường).
  String normalizeVietnamese(String input) {
    const withDiacritics =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
    const withoutDiacritics =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';

    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      final idx = withDiacritics.indexOf(ch);
      buffer.write(idx >= 0 ? withoutDiacritics[idx] : ch);
    }
    return buffer
        .toString()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String translateLabel(String englishLabel) {
    final key = englishLabel.trim().toLowerCase();
    final terms = _englishToVietnameseTerms[key];
    if (terms != null && terms.isNotEmpty) {
      return terms.first;
    }
    for (final entry in _englishToVietnameseTerms.entries) {
      if (key.contains(entry.key) || entry.key.contains(key)) {
        return entry.value.first;
      }
    }
    return englishLabel;
  }

  List<DetectedLabelEntity> mapRawLabels(List<RawMlLabel> rawLabels) {
    return rawLabels
        .map((r) => DetectedLabelEntity(
              label: r.label,
              vietnameseName: translateLabel(r.label),
              confidence: r.confidence,
            ))
        .toList();
  }

  /// Tách từng dòng văn bản OCR thành danh sách nguyên liệu + số lượng + đơn vị.
  List<ExtractedShoppingItemEntity> parseShoppingListLines(String rawText) {
    final segments = rawText
        .split(RegExp(r'[\r\n,;•]+'))
        .map((s) => s.trim())
        .where((s) => s.length >= 2)
        .toList();

    final quantityRegex = RegExp(
      r'^(\d+(?:[.,]\d+)?)\s*(kg|g|gr|gam|gram|bó|bo|quả|qua|trái|trai|con|gói|goi|chai|lít|lit|l|hộp|hop|vỉ|vi|túi|tui|củ|cu|nhánh|nhanh)?(?=\s|$)',
      caseSensitive: false,
    );

    final items = <ExtractedShoppingItemEntity>[];
    for (final segment in segments) {
      final cleanedLine = segment.replaceFirst(
        RegExp(r'^(?:[-*+]|\d+[\.\)])\s+'),
        '',
      );
      double qty = 1;
      String? unit;
      var keyword = cleanedLine;

      final match = quantityRegex.firstMatch(cleanedLine);
      if (match != null) {
        qty = double.tryParse(
              (match.group(1) ?? '1').replaceAll(',', '.'),
            ) ??
            1;
        unit = match.group(2);
        keyword = cleanedLine.substring(match.end).trim();
      }
      if (keyword.isEmpty) {
        keyword = cleanedLine;
      }
      items.add(ExtractedShoppingItemEntity(
        rawLine: segment,
        normalizedKeyword: normalizeVietnamese(keyword),
        quantity: qty > 0 ? qty : 1,
        unit: unit,
      ));
    }
    return items;
  }

  /// Khớp các nhãn ML Kit với danh sách nguyên liệu hiện có trong chợ DNGO.
  List<MatchedIngredientEntity> matchByDetectedLabels(
    List<DetectedLabelEntity> labels,
    List<IngredientEntity> catalog,
  ) {
    final bestByIngredientId = <String, MatchedIngredientEntity>{};

    for (final label in labels) {
      final candidateTerms = _expandTerms(label.label);
      final normVietName = normalizeVietnamese(label.vietnameseName);
      final vietTokens = normVietName
          .split(' ')
          .where((t) => t.length >= 2)
          .toList();

      for (final ing in catalog) {
        final normName = normalizeVietnamese(ing.name);
        final normCat = normalizeVietnamese(ing.categoryName);
        double score = 0;

        // Ưu tiên khớp trực tiếp tên thực phẩm tiếng Việt từ Gemini Vision
        if (normVietName.isNotEmpty) {
          if (normName == normVietName) {
            score = label.confidence;
          } else if (normName.contains(normVietName) ||
              normVietName.contains(normName)) {
            score = label.confidence * 0.96;
          } else if (vietTokens.length >= 2) {
            final hits = vietTokens.where((t) => normName.contains(t)).length;
            if (hits > 0) {
              final ratio = hits / vietTokens.length;
              if (ratio >= 0.5) {
                score = label.confidence * (0.65 + 0.28 * ratio);
              }
            }
          }
        }

        for (final term in candidateTerms) {
          final normTerm = normalizeVietnamese(term);
          if (normTerm.isEmpty) continue;
          if (normName == normTerm) {
            if (label.confidence > score) score = label.confidence;
          } else if (normName.contains(normTerm)) {
            final s = label.confidence * 0.92;
            if (s > score) score = s;
          } else if (normCat.contains(normTerm)) {
            final s = label.confidence * 0.72;
            if (s > score) score = s;
          }
        }

        if (score >= 0.35) {
          final existing = bestByIngredientId[ing.id];
          if (existing == null || score > existing.matchScore) {
            bestByIngredientId[ing.id] = MatchedIngredientEntity(
              ingredient: ing,
              matchScore: double.parse(score.clamp(0, 1).toStringAsFixed(2)),
              matchedBy: '${label.label} (${label.vietnameseName})',
            );
          }
        }
      }
    }

    final list = bestByIngredientId.values.toList()
      ..sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return list.take(12).toList();
  }

  /// Khớp các mục bóc tách từ OCR với danh sách nguyên liệu DNGO.
  List<MatchedIngredientEntity> matchByShoppingItems(
    List<ExtractedShoppingItemEntity> items,
    List<IngredientEntity> catalog,
  ) {
    final bestByIngredientId = <String, MatchedIngredientEntity>{};

    for (final item in items) {
      final normQuery = item.normalizedKeyword;
      if (normQuery.isEmpty) continue;
      final queryTokens =
          normQuery.split(' ').where((t) => t.length >= 2).toList();

      for (final ing in catalog) {
        final normName = normalizeVietnamese(ing.name);
        final normCat = normalizeVietnamese(ing.categoryName);

        double score = 0;
        if (normName == normQuery) {
          score = 1.0;
        } else if (normName.contains(normQuery) ||
            normQuery.contains(normName)) {
          score = 0.92;
        } else if (queryTokens.isNotEmpty) {
          final hits = queryTokens.where((t) => normName.contains(t)).length;
          if (hits > 0) {
            score = 0.55 + (0.35 * (hits / queryTokens.length));
          } else if (queryTokens.any((t) => normCat.contains(t))) {
            score = 0.48;
          }
        }

        if (score >= 0.5) {
          final existing = bestByIngredientId[ing.id];
          if (existing == null || score > existing.matchScore) {
            bestByIngredientId[ing.id] = MatchedIngredientEntity(
              ingredient: ing,
              matchScore: double.parse(score.clamp(0, 1).toStringAsFixed(2)),
              matchedBy: item.rawLine,
              suggestedQuantity: item.quantity,
            );
          }
        }
      }
    }

    final list = bestByIngredientId.values.toList()
      ..sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return list.take(16).toList();
  }

  List<String> _expandTerms(String englishLabel) {
    final key = englishLabel.trim().toLowerCase();
    final direct = _englishToVietnameseTerms[key];
    if (direct != null) {
      return [...direct, key];
    }
    final collected = <String>[key];
    for (final entry in _englishToVietnameseTerms.entries) {
      if (key.contains(entry.key)) {
        collected.addAll(entry.value);
      }
    }
    return collected;
  }
}
