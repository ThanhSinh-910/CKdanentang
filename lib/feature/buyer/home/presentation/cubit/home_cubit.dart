import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'home_state.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/models/llm_chat_models.dart';
import '../../../../../core/services/auth/auth_service.dart';
import '../../../../../core/services/favorite_stall_service.dart';
import '../../../../../core/services/flash_sale_service.dart';
import '../../../../../core/services/llm_chatbot_service.dart';
import '../../../../../core/services/realtime_notification_service.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../cart/domain/usecases/cart_usecases.dart';
import '../../../ingredient/domain/repositories/ingredient_repository.dart';
import '../../../order/domain/repositories/order_repository.dart';
import '../../domain/entities/ai_chat_entity.dart';
import '../../domain/entities/market_deal_entity.dart';
import '../../domain/usecases/send_ai_message_usecase.dart';

/// Cubit quản lý state cho Home Screen & Trợ lý AI
class HomeCubit extends Cubit<HomeState> {
  final SendAiMessageUseCase? _sendAiMessageUseCase;
  final StreamAiMessageUseCase? _streamAiMessageUseCase;
  final LlmChatbotService? _llmService;
  final AuthService? _authService;
  final AddToCartUseCase? _addToCartUseCase;
  final IngredientRepository? _ingredientRepository;
  final RealtimeNotificationService? _notificationService;
  String? _lastFailedMessage;

  HomeCubit({
    SendAiMessageUseCase? sendAiMessageUseCase,
    StreamAiMessageUseCase? streamAiMessageUseCase,
    LlmChatbotService? llmService,
    AuthService? authService,
    AddToCartUseCase? addToCartUseCase,
    IngredientRepository? ingredientRepository,
    RealtimeNotificationService? notificationService,
  })  : _sendAiMessageUseCase = sendAiMessageUseCase ??
            (isDependencyRegistered<SendAiMessageUseCase>()
                ? getIt<SendAiMessageUseCase>()
                : null),
        _streamAiMessageUseCase = streamAiMessageUseCase ??
            (sendAiMessageUseCase == null &&
                    llmService == null &&
                    isDependencyRegistered<StreamAiMessageUseCase>()
                ? getIt<StreamAiMessageUseCase>()
                : null),
        _llmService = llmService ??
            (sendAiMessageUseCase == null &&
                    streamAiMessageUseCase == null &&
                    isDependencyRegistered<LlmChatbotService>()
                ? getIt<LlmChatbotService>()
                : null),
        _authService = authService ??
            (isDependencyRegistered<AuthService>() ? getIt<AuthService>() : null),
        _addToCartUseCase = addToCartUseCase ??
            (isDependencyRegistered<AddToCartUseCase>()
                ? getIt<AddToCartUseCase>()
                : null),
        _ingredientRepository = ingredientRepository ??
            (isDependencyRegistered<IngredientRepository>()
                ? getIt<IngredientRepository>()
                : null),
        _notificationService = notificationService ??
            (isDependencyRegistered<RealtimeNotificationService>()
                ? getIt<RealtimeNotificationService>()
                : null),
        super(const HomeState());

  /// Khởi tạo màn hình home với tin nhắn chào mừng, Flash Sale và Mâm cơm 1 chạm
  Future<void> initializeHome() async {
    String userName = 'bạn';
    try {
      final userData = await _authService?.getUserData();
      if (userData != null && userData.tenDangNhap.isNotEmpty) {
        userName = userData.tenDangNhap;
      }
    } catch (_) {}

    final welcomeMessage = ChatMessage(
      message: 'Chào buổi sáng $userName, bạn muốn nấu món gì hôm nay?',
      isBot: true,
      timestamp: DateTime.now(),
    );

    final flashSales = await _loadFlashSales();
    final favoriteStalls = await _loadFavoriteStalls();
    final recentItems = await _loadRecentItems();

    if (isClosed) return;
    emit(state.copyWith(
      userName: userName,
      chatMessages:
          state.chatMessages.isEmpty ? [welcomeMessage] : state.chatMessages,
      flashSales: flashSales,
      budgetCombos: DefaultMarketDeals.defaultBudgetCombos,
      favoriteStalls: favoriteStalls,
      recentItems: recentItems,
    ));
  }

  Future<List<FavoriteStallItem>> _loadFavoriteStalls() async {
    try {
      final service = isDependencyRegistered<FavoriteStallService>()
          ? getIt<FavoriteStallService>()
          : FavoriteStallService();
      return await service.getFavoriteStallDetails();
    } catch (_) {
      return const [];
    }
  }

  Future<List<MealComboIngredient>> _loadRecentItems() async {
    if (!isDependencyRegistered<OrderRepository>()) return const [];
    try {
      final repo = getIt<OrderRepository>();
      final orders = await repo.getOrders(limit: 3);
      final seen = <String>{};
      final recent = <MealComboIngredient>[];
      for (final order in orders) {
        try {
          final detail = await repo.getOrderDetail(order.orderId);
          for (final item in detail.items) {
            if (item.ingredientId.isEmpty || seen.contains(item.ingredientId)) {
              continue;
            }
            seen.add(item.ingredientId);
            var effectivePrice = item.price;
            if (effectivePrice < 1000 && _ingredientRepository != null) {
              try {
                final ing = await _ingredientRepository
                    .getIngredientDetail(item.ingredientId);
                final catalogPrice =
                    ing.finalPrice ?? ing.originalPrice ?? 0;
                if (catalogPrice >= 1000) {
                  effectivePrice = catalogPrice;
                }
              } catch (_) {}
            }
            recent.add(MealComboIngredient(
              ingredientId: item.ingredientId,
              stallId: item.stallId,
              stallName:
                  order.shopName.isNotEmpty ? order.shopName : 'Gian hàng DNGO',
              name: item.name,
              imageUrl: item.imageUrl ?? '',
              price: effectivePrice,
              quantity: 1,
              unit: item.unit ?? 'Phần',
            ));
            if (recent.length >= 6) return recent;
          }
        } catch (_) {
          continue;
        }
      }
      return recent;
    } catch (_) {
      return const [];
    }
  }

  Future<List<FlashSaleItem>> _loadFlashSales() async {
    try {
      final dealService = isDependencyRegistered<FlashSaleService>()
          ? getIt<FlashSaleService>()
          : FlashSaleService();
      final firestoreDeals = await dealService.getActiveFlashSales(limit: 12);
      if (firestoreDeals.isNotEmpty) {
        return firestoreDeals;
      }
    } catch (e) {
      debugPrint('⚠️ [HOME] FlashSaleService fallback: $e');
    }

    if (_ingredientRepository != null) {
      try {
        final items = await _ingredientRepository.getIngredients(limit: 12);
        final candidates = items.where((e) => e.sellers.isNotEmpty).take(4).toList();
        if (candidates.isNotEmpty) {
          const discounts = [25, 30, 20, 35];
          return List.generate(candidates.length, (idx) {
            final ing = candidates[idx];
            final seller = ing.sellers.first;
            final basePrice = seller.finalPrice > 0
                ? seller.finalPrice
                : (ing.finalPrice ?? 50000);
            final discount = discounts[idx % discounts.length];
            final salePrice = ((basePrice * (100 - discount)) / 1000).round() * 10.0;
            return FlashSaleItem(
              ingredientId: ing.id,
              stallId: seller.stallId,
              name: ing.name,
              stallName: seller.stallName,
              imageUrl: ing.imageUrl ?? seller.imageUrl ?? '',
              originalPrice: basePrice,
              salePrice: salePrice > 0 ? salePrice : basePrice,
              discountPercent: discount,
              unit: ing.unit ?? seller.unit ?? 'Kg',
              remainingStock: seller.stockQuantity > 0 ? seller.stockQuantity : 5,
            );
          });
        }
      } catch (e) {
        debugPrint('⚠️ [HOME] Fallback Flash Sale mặc định: $e');
      }
    }
    return DefaultMarketDeals.defaultFlashSales;
  }

  /// Thêm nhanh 1 món hay mua gần đây vào giỏ
  Future<bool> addRecentItemToCart(MealComboIngredient item) async {
    if (_addToCartUseCase == null) return false;
    try {
      await _addToCartUseCase(AddToCartParams(
        ingredientId: item.ingredientId,
        stallId: item.stallId,
        quantity: 1,
        stallName: item.stallName,
        ingredientName: item.name,
        imageUrl: item.imageUrl,
        price: item.price,
      ));
      refreshCartBadge();
      addToCart();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Thêm 1 món Flash Sale vào giỏ hàng
  Future<bool> addFlashSaleToCart(FlashSaleItem item) async {
    if (_addToCartUseCase == null) return false;
    emit(state.copyWith(addingSaleId: item.ingredientId));
    try {
      await _addToCartUseCase(AddToCartParams(
        ingredientId: item.ingredientId,
        stallId: item.stallId,
        quantity: 1,
        stallName: item.stallName,
        ingredientName: item.name,
        imageUrl: item.imageUrl,
        price: item.salePrice,
      ));
      refreshCartBadge();
      addToCart();
      _notificationService?.pushLocalNotification(
        title: 'Đã săn ưu đãi cuối chợ',
        body: 'Đã thêm ${item.name} (-${item.discountPercent}%) vào giỏ hàng.',
        type: 'deal',
        playSound: false,
      );
      if (!isClosed) {
        emit(state.copyWith(clearAddingSaleId: true));
      }
      return true;
    } catch (e) {
      debugPrint('❌ [HOME] Lỗi thêm Flash Sale: $e');
      if (!isClosed) {
        emit(state.copyWith(clearAddingSaleId: true));
      }
      return false;
    }
  }

  /// Thêm toàn bộ nguyên liệu của một Mâm cơm vào giỏ hàng trong 1 chạm
  Future<int> addMealComboToCart(BudgetMealCombo combo) async {
    if (_addToCartUseCase == null) return 0;
    emit(state.copyWith(addingComboId: combo.id));
    var addedCount = 0;
    try {
      for (final ing in combo.ingredients) {
        await _addToCartUseCase(AddToCartParams(
          ingredientId: ing.ingredientId,
          stallId: ing.stallId,
          quantity: ing.quantity.toDouble(),
          stallName: ing.stallName,
          ingredientName: ing.name,
          imageUrl: ing.imageUrl,
          price: ing.price,
        ));
        addedCount++;
      }
      refreshCartBadge();
      emit(state.copyWith(
        cartItemCount: state.cartItemCount + addedCount,
        clearAddingComboId: true,
      ));
      _notificationService?.pushLocalNotification(
        title: 'Đã thêm ${combo.title}',
        body: 'Đã bỏ $addedCount nguyên liệu tươi vào giỏ hàng.',
        type: 'deal',
        playSound: false,
      );
      return addedCount;
    } catch (e) {
      debugPrint('❌ [HOME] Lỗi thêm mâm cơm: $e');
      if (!isClosed) {
        emit(state.copyWith(clearAddingComboId: true));
      }
      return addedCount;
    }
  }

  /// Thêm tất cả nguyên liệu AI gợi ý vào giỏ hàng chỉ trong 1 chạm
  Future<int> addSuggestedIngredientsToCart(
    List<NguyenLieuSuggestion> items,
  ) async {
    if (_addToCartUseCase == null || items.isEmpty) return 0;
    var addedCount = 0;
    try {
      for (final ing in items) {
        final shop = ing.gianHangSuggest;
        final qty =
            shop?.soLuong ?? double.tryParse(ing.dinhLuong ?? '1') ?? 1.0;
        final price = double.tryParse(shop?.gia ?? '0') ?? 0;
        await _addToCartUseCase(AddToCartParams(
          ingredientId: ing.maNguyenLieu,
          stallId: shop?.maGianHang ?? 'GH01',
          quantity: qty > 0 ? qty : 1.0,
          stallName: shop?.tenGianHang ?? 'Gian hàng DNGO',
          ingredientName: ing.tenNguyenLieu,
          imageUrl: ing.hinhAnh ?? '',
          price: price,
        ));
        addedCount++;
      }
      refreshCartBadge();
      if (!isClosed && addedCount > 0) {
        emit(state.copyWith(cartItemCount: state.cartItemCount + addedCount));
      }
      return addedCount;
    } catch (e) {
      debugPrint('❌ [HOME] Lỗi thêm danh sách gợi ý AI: $e');
      return addedCount;
    }
  }

  /// Gửi tin nhắn từ người dùng
  Future<void> sendMessage(String message) async {
    if (message.trim().isEmpty) return;

    final userMessage = ChatMessage(
      message: message,
      isBot: false,
      timestamp: DateTime.now(),
    );

    final updatedMessages = [...state.chatMessages, userMessage];
    emit(state.copyWith(
      chatMessages: updatedMessages,
      isTyping: true,
      errorMessage: null,
    ));

    await _sendToAI(message);
  }

  /// Thử gửi lại tin nhắn AI vừa bị lỗi
  Future<void> retryLastMessage([String? explicitMessage]) async {
    final target = explicitMessage ?? _lastFailedMessage;
    if (target == null || target.trim().isEmpty) return;

    final filtered = state.chatMessages.where((m) => !m.isError).toList();
    emit(state.copyWith(
      chatMessages: filtered,
      isTyping: true,
      errorMessage: null,
    ));
    await _sendToAI(target);
  }

  Future<void> _sendToAI(String message) async {
    var streamBotAdded = false;
    try {
      final historyItems = state.history;
      late final ChatMessage botMessage;
      late final String replyText;
      late final String sessionId;

      if (_streamAiMessageUseCase != null) {
        final streamTimestamp = DateTime.now();
        AiReplyEntity? completedReply;
        var lastAccumulated = '';

        await for (final event in _streamAiMessageUseCase(
          SendAiMessageParams(
            message: message,
            sessionId: state.conversationId,
            history: historyItems
                .map((h) => AiChatHistoryEntity(role: h.role, content: h.content))
                .toList(),
          ),
        )) {
          if (isClosed) return;
          lastAccumulated = event.accumulatedText;
          if (!event.isDone) {
            if (lastAccumulated.isEmpty) continue;
            final partialMsg = ChatMessage(
              message: lastAccumulated,
              isBot: true,
              timestamp: streamTimestamp,
              responseType: 'text',
            );
            final current = List<ChatMessage>.from(state.chatMessages);
            if (!streamBotAdded) {
              current.add(partialMsg);
              streamBotAdded = true;
            } else {
              current[current.length - 1] = partialMsg;
            }
            emit(state.copyWith(chatMessages: current, isTyping: false));
          } else {
            completedReply = event.finalReply ??
                AiReplyEntity(
                  reply: lastAccumulated,
                  sessionId: state.conversationId ?? '',
                );
          }
        }

        if (isClosed) return;
        final resolvedReply = completedReply ??
            AiReplyEntity(
              reply: lastAccumulated,
              sessionId: state.conversationId ?? '',
            );
        replyText = resolvedReply.reply;
        sessionId = resolvedReply.sessionId;
        botMessage = _mapAiReplyToChatMessage(
          resolvedReply,
          timestamp: streamTimestamp,
        );
      } else if (_sendAiMessageUseCase != null) {
        final aiReply = await _sendAiMessageUseCase(SendAiMessageParams(
          message: message,
          sessionId: state.conversationId,
          history: historyItems
              .map((h) => AiChatHistoryEntity(role: h.role, content: h.content))
              .toList(),
        ));
        replyText = aiReply.reply;
        sessionId = aiReply.sessionId;
        botMessage = _mapAiReplyToChatMessage(aiReply);
      } else if (_llmService != null) {
        final response = await _llmService.sendMessage(
          message: message,
          sessionId: state.conversationId,
          history: historyItems,
        );
        replyText = response.reply;
        sessionId = response.sessionId;
        final monAnSuggestions = response.dishes.isNotEmpty
            ? response.dishes
                .map((dish) => MonAnSuggestion(
                      maMonAn: (dish.raw['dish_id'] ??
                              dish.raw['ma_mon_an'] ??
                              dish.id)
                          .toString(),
                      tenMonAn: dish.title,
                      hinhAnh: (dish.raw['image'] ??
                              dish.raw['hinh_anh'] ??
                              dish.image)
                          .toString(),
                    ))
                .toList()
            : null;
        final nguyenLieuSuggestions = response.ingredients.isNotEmpty
            ? response.ingredients
                .map((ing) => NguyenLieuSuggestion(
                      maNguyenLieu: ing.id,
                      tenNguyenLieu: ing.name,
                      donVi: ing.unit,
                      dinhLuong: ing.quantity,
                      hinhAnh: ing.imageUrl,
                      gianHangSuggest: ing.shop != null
                          ? GianHangSuggest(
                              maGianHang: ing.shop!.id,
                              tenGianHang: ing.shop!.name,
                              viTri: (ing.shop!.raw['vi_tri'] ?? '').toString(),
                              gia: (ing.shop!.raw['gia'] ?? '0').toString(),
                              donViBan:
                                  (ing.shop!.raw['don_vi_ban'] ?? ing.unit ?? '')
                                      .toString(),
                              soLuong:
                                  (ing.shop!.raw['so_luong'] as num?)?.toDouble() ??
                                      1.0,
                            )
                          : null,
                      canAddToCart: ing.canAddToCart,
                    ))
                .toList()
            : null;
        final hintText = response.shops.isNotEmpty
            ? 'Tìm thấy ${response.shops.length} gian hàng'
            : null;
        final hasSuggestions =
            (monAnSuggestions != null && monAnSuggestions.isNotEmpty) ||
                (nguyenLieuSuggestions != null &&
                    nguyenLieuSuggestions.isNotEmpty);
        botMessage = ChatMessage(
          message: replyText.isNotEmpty
              ? replyText
              : 'Mình chưa có dữ liệu phù hợp, bạn thử nói rõ hơn nhé.',
          isBot: true,
          timestamp: DateTime.now(),
          responseType: hasSuggestions ? 'suggestions' : 'text',
          monAnSuggestions: monAnSuggestions,
          nguyenLieuSuggestions: nguyenLieuSuggestions,
          hint: hintText,
        );
      } else {
        throw ServerException(message: 'Chưa khởi tạo dịch vụ AI.');
      }

      if (isClosed) return;
      _lastFailedMessage = null;

      final updatedHistory = [
        ...historyItems,
        LlmChatHistoryItem(role: 'user', content: message),
        LlmChatHistoryItem(role: 'assistant', content: replyText),
      ];

      final nextMessages = List<ChatMessage>.from(state.chatMessages);
      if (streamBotAdded && nextMessages.isNotEmpty) {
        nextMessages[nextMessages.length - 1] = botMessage;
      } else {
        nextMessages.add(botMessage);
      }

      emit(state.copyWith(
        chatMessages: nextMessages,
        isTyping: false,
        conversationId:
            sessionId.isNotEmpty ? sessionId : state.conversationId,
        history: updatedHistory,
      ));
    } catch (e) {
      debugPrint('❌ Error sending message to LLM: $e');
      if (isClosed) return;

      _lastFailedMessage = message;
      final readableError = _classifyAiError(e);

      final errorMessage = ChatMessage(
        message: readableError,
        isBot: true,
        timestamp: DateTime.now(),
        isError: true,
        retryMessage: message,
      );

      final nextMessages = List<ChatMessage>.from(state.chatMessages);
      if (streamBotAdded && nextMessages.isNotEmpty) {
        nextMessages[nextMessages.length - 1] = errorMessage;
      } else {
        nextMessages.add(errorMessage);
      }

      emit(state.copyWith(
        chatMessages: nextMessages,
        isTyping: false,
        errorMessage: readableError,
      ));
    }
  }

  ChatMessage _mapAiReplyToChatMessage(
    AiReplyEntity aiReply, {
    DateTime? timestamp,
  }) {
    final monAnSuggestions = aiReply.dishes.isNotEmpty
        ? aiReply.dishes
            .map((dish) => MonAnSuggestion(
                  maMonAn: (dish.raw['dish_id'] ??
                          dish.raw['ma_mon_an'] ??
                          dish.id)
                      .toString(),
                  tenMonAn: dish.title,
                  hinhAnh: (dish.raw['image'] ??
                          dish.raw['hinh_anh'] ??
                          dish.image)
                      .toString(),
                ))
            .toList()
        : null;
    final nguyenLieuSuggestions = aiReply.ingredients.isNotEmpty
        ? aiReply.ingredients
            .map((ing) => NguyenLieuSuggestion(
                  maNguyenLieu: ing.id,
                  tenNguyenLieu: ing.name,
                  donVi: ing.unit,
                  dinhLuong: ing.quantity,
                  hinhAnh: ing.imageUrl,
                  gianHangSuggest:
                      ing.stallId != null && ing.stallId!.isNotEmpty
                          ? GianHangSuggest(
                              maGianHang: ing.stallId!,
                              tenGianHang: ing.stallName ?? '',
                              viTri: ing.stallPosition ?? '',
                              gia: ing.price ?? '0',
                              donViBan: ing.sellUnit ?? ing.unit ?? '',
                              soLuong: ing.stockQuantity ?? 1.0,
                            )
                          : null,
                  canAddToCart: ing.canAddToCart,
                ))
            .toList()
        : null;
    final hintText = aiReply.shops.isNotEmpty
        ? 'Tìm thấy ${aiReply.shops.length} gian hàng'
        : null;
    final hasSuggestions =
        (monAnSuggestions != null && monAnSuggestions.isNotEmpty) ||
            (nguyenLieuSuggestions != null &&
                nguyenLieuSuggestions.isNotEmpty);

    return ChatMessage(
      message: aiReply.reply.isNotEmpty
          ? aiReply.reply
          : 'Mình chưa có dữ liệu phù hợp, bạn thử nói rõ hơn nhé.',
      isBot: true,
      timestamp: timestamp ?? DateTime.now(),
      responseType: hasSuggestions ? 'suggestions' : 'text',
      monAnSuggestions: monAnSuggestions,
      nguyenLieuSuggestions: nguyenLieuSuggestions,
      hint: hintText,
    );
  }

  String _classifyAiError(Object error) {
    if (error is NetworkException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return 'Trợ lý AI phản hồi quá lâu. Vui lòng thử lại.';
    }
    if (error is ServerException && error.statusCode == 429) {
      return 'Hệ thống AI đang quá tải (429). Vui lòng đợi giây lát rồi thử lại.';
    }
    return 'Không thể kết nối trợ lý AI. Vui lòng thử lại.';
  }

  void selectOption(ChatOption option) {
    sendMessage(option.label);
  }

  void updateSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  void performSearch() {
    if (state.searchQuery.trim().isNotEmpty) {
      sendMessage(state.searchQuery);
      emit(state.copyWith(searchQuery: ''));
    }
  }

  void changeBottomNavIndex(int index) {
    emit(state.copyWith(selectedBottomNavIndex: index));
  }

  void addToCart() {
    emit(state.copyWith(cartItemCount: state.cartItemCount + 1));
  }
}
