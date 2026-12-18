class AiChatHistoryEntity {
  final String role;
  final String content;

  const AiChatHistoryEntity({
    required this.role,
    required this.content,
  });
}

/// Tóm tắt một phiên hội thoại Bếp AI để hiển thị lịch sử và khôi phục.
class AiChatSessionSummary {
  final String id;
  final String title;
  final DateTime updatedAt;
  final int messageCount;

  const AiChatSessionSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.messageCount = 0,
  });
}

/// Hồ sơ khẩu vị, số người ăn & dị ứng của hộ gia đình cho Trợ lý Bếp AI.
class AiDietaryProfile {
  final int servings;
  final String dietMode; // 'binh_thuong', 'eat_clean', 'an_chay', 'tiet_kiem', 'tre_em'
  final List<String> allergies;
  final String note;

  const AiDietaryProfile({
    this.servings = 4,
    this.dietMode = 'binh_thuong',
    this.allergies = const [],
    this.note = '',
  });

  bool get hasCustomPreferences =>
      servings != 4 ||
      dietMode != 'binh_thuong' ||
      allergies.isNotEmpty ||
      note.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'servings': servings,
        'dietMode': dietMode,
        'allergies': allergies,
        'note': note,
      };

  factory AiDietaryProfile.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AiDietaryProfile();
    final rawServings = json['servings'];
    final servings = rawServings is num
        ? rawServings.toInt().clamp(1, 20)
        : 4;
    final rawAllergies = json['allergies'];
    final allergies = rawAllergies is List
        ? rawAllergies
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    return AiDietaryProfile(
      servings: servings,
      dietMode: (json['dietMode'] ?? 'binh_thuong').toString(),
      allergies: allergies,
      note: (json['note'] ?? '').toString(),
    );
  }

  String toPromptSummary() {
    final modeLabel = switch (dietMode) {
      'eat_clean' => 'Eat Clean / Ít dầu mỡ / Giảm cân',
      'an_chay' => 'Ăn chay / Thanh đạm',
      'tiet_kiem' => 'Tiết kiệm chi phí',
      'tre_em' => 'Gia đình có trẻ nhỏ (ít cay)',
      _ => 'Cân bằng dinh dưỡng gia đình Việt',
    };
    final parts = <String>[
      'Khẩu phần mặc định: $servings người ăn',
      'Chế độ ăn: $modeLabel',
      if (allergies.isNotEmpty)
        'TUYỆT ĐỐI TRÁNH nguyên liệu dị ứng/kiêng: ${allergies.join(', ')}',
      if (note.trim().isNotEmpty) 'Ghi chú khẩu vị: ${note.trim()}',
    ];
    return parts.join('\n- ');
  }

  AiDietaryProfile copyWith({
    int? servings,
    String? dietMode,
    List<String>? allergies,
    String? note,
  }) {
    return AiDietaryProfile(
      servings: servings ?? this.servings,
      dietMode: dietMode ?? this.dietMode,
      allergies: allergies ?? this.allergies,
      note: note ?? this.note,
    );
  }
}

class AiDishEntity {
  final String id;
  final String title;
  final String image;
  final Map<String, dynamic> raw;

  const AiDishEntity({
    required this.id,
    required this.title,
    required this.image,
    this.raw = const {},
  });
}

class AiShopEntity {
  final String id;
  final String name;
  final Map<String, dynamic> raw;

  const AiShopEntity({
    required this.id,
    required this.name,
    this.raw = const {},
  });
}

class AiIngredientEntity {
  final String id;
  final String name;
  final String? unit;
  final String? quantity;
  final String? imageUrl;
  final String? stallId;
  final String? stallName;
  final String? stallPosition;
  final String? price;
  final String? sellUnit;
  final double? stockQuantity;
  final bool canAddToCart;

  const AiIngredientEntity({
    required this.id,
    required this.name,
    this.unit,
    this.quantity,
    this.imageUrl,
    this.stallId,
    this.stallName,
    this.stallPosition,
    this.price,
    this.sellUnit,
    this.stockQuantity,
    this.canAddToCart = false,
  });
}

class AiReplyEntity {
  final String reply;
  final String sessionId;
  final String responseType;
  final List<AiDishEntity> dishes;
  final List<AiShopEntity> shops;
  final List<AiIngredientEntity> ingredients;
  final String? sourceLabel;
  final String? modelName;

  const AiReplyEntity({
    required this.reply,
    required this.sessionId,
    this.responseType = 'text',
    this.dishes = const [],
    this.shops = const [],
    this.ingredients = const [],
    this.sourceLabel,
    this.modelName,
  });
}

/// Sự kiện streaming từng phần phản hồi từ LLM API.
class AiStreamEventEntity {
  final String accumulatedText;
  final bool isDone;
  final AiReplyEntity? finalReply;
  final String? sourceLabel;

  const AiStreamEventEntity({
    required this.accumulatedText,
    this.isDone = false,
    this.finalReply,
    this.sourceLabel,
  });
}
