class AiChatHistoryEntity {
  final String role;
  final String content;

  const AiChatHistoryEntity({
    required this.role,
    required this.content,
  });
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

  const AiReplyEntity({
    required this.reply,
    required this.sessionId,
    this.responseType = 'text',
    this.dishes = const [],
    this.shops = const [],
    this.ingredients = const [],
  });
}

/// Sự kiện streaming từng phần phản hồi từ LLM API.
class AiStreamEventEntity {
  final String accumulatedText;
  final bool isDone;
  final AiReplyEntity? finalReply;

  const AiStreamEventEntity({
    required this.accumulatedText,
    this.isDone = false,
    this.finalReply,
  });
}
