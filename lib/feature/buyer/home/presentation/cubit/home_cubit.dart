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
import '../../../../../core/services/local_storage_service.dart';
import '../../../../../core/services/realtime_notification_service.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/domain/usecases/cart_usecases.dart';
import '../../../ingredient/domain/repositories/ingredient_repository.dart';
import '../../../order/domain/repositories/order_repository.dart';
import '../../domain/entities/ai_chat_entity.dart';
import '../../domain/entities/market_deal_entity.dart';
import '../../domain/repositories/ai_chat_repository.dart';
import '../../domain/usecases/send_ai_message_usecase.dart';
import '../widgets/market_picker_sheet.dart';

/// Cubit quản lý state cho Home Screen & Trợ lý Bếp AI
class HomeCubit extends Cubit<HomeState> {
  final SendAiMessageUseCase? _sendAiMessageUseCase;
  final StreamAiMessageUseCase? _streamAiMessageUseCase;
  final LlmChatbotService? _llmService;
  final AuthService? _authService;
  final AddToCartUseCase? _addToCartUseCase;
  final IngredientRepository? _ingredientRepository;
  final RealtimeNotificationService? _notificationService;
  final AiChatRepository? _aiChatRepository;
  final CartRepository? _cartRepository;
  final LocalStorageService? _localStorageService;
  String? _lastFailedMessage;
  Uint8List? _lastFailedImageBytes;
  String? _lastFailedImageMimeType;

  HomeCubit({
    SendAiMessageUseCase? sendAiMessageUseCase,
    StreamAiMessageUseCase? streamAiMessageUseCase,
    LlmChatbotService? llmService,
    AuthService? authService,
    AddToCartUseCase? addToCartUseCase,
    IngredientRepository? ingredientRepository,
    RealtimeNotificationService? notificationService,
    AiChatRepository? aiChatRepository,
    CartRepository? cartRepository,
    LocalStorageService? localStorageService,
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
        _aiChatRepository = aiChatRepository ??
            (isDependencyRegistered<AiChatRepository>()
                ? getIt<AiChatRepository>()
                : null),
        _cartRepository = cartRepository ??
            (isDependencyRegistered<CartRepository>()
                ? getIt<CartRepository>()
                : null),
        _localStorageService = localStorageService ??
            (isDependencyRegistered<LocalStorageService>()
                ? getIt<LocalStorageService>()
                : null),
        super(const HomeState());

  bool get _hasLiveContextDependencies =>
      _aiChatRepository != null ||
      _cartRepository != null ||
      _localStorageService != null ||
      isDependencyRegistered<AiChatRepository>() ||
      isDependencyRegistered<CartRepository>() ||
      isDependencyRegistered<LocalStorageService>();

  /// Khởi tạo màn hình home với tin nhắn chào mừng, hồ sơ khẩu vị, lịch sử chat, Flash Sale và Mâm cơm 1 chạm
  Future<void> initializeHome() async {
    String userName = 'bạn';
    try {
      final userData = await _authService?.getUserData();
      if (userData != null && userData.tenDangNhap.isNotEmpty) {
        userName = userData.tenDangNhap;
      }
    } catch (_) {}

    final dietaryProfile = AiDietaryProfile.fromJson(
      _localStorageService?.getDietaryProfile(),
    );

    List<AiChatSessionSummary> sessions = const [];
    List<AiChatHistoryEntity> cachedHistory = const [];
    if (_aiChatRepository != null) {
      try {
        sessions = await _aiChatRepository.listSessions();
      } catch (_) {}
      if (state.chatMessages.isEmpty) {
        try {
          cachedHistory = await _aiChatRepository.getCachedHistory();
        } catch (_) {}
      }
    }

    final welcomeMessage = ChatMessage(
      message: 'Chào buổi sáng $userName, bạn muốn nấu món gì hôm nay?',
      isBot: true,
      timestamp: DateTime.now(),
    );

    final restoredMessages = cachedHistory.isNotEmpty
        ? cachedHistory
            .map((h) => ChatMessage(
                  message: h.content,
                  isBot: h.role == 'assistant',
                  timestamp: DateTime.now(),
                ))
            .toList()
        : <ChatMessage>[welcomeMessage];

    final restoredHistory = cachedHistory
        .map((h) => LlmChatHistoryItem(role: h.role, content: h.content))
        .toList();

    final flashSales = await _loadFlashSales();
    final favoriteStalls = await _loadFavoriteStalls();
    final recentItems = await _loadRecentItems();

    if (isClosed) return;
    final hasExistingChat = state.chatMessages.isNotEmpty;
    emit(state.copyWith(
      userName: userName,
      chatMessages: hasExistingChat ? state.chatMessages : restoredMessages,
      history: hasExistingChat ? state.history : restoredHistory,
      chatSessions: sessions,
      dietaryProfile: dietaryProfile,
      conversationId: !hasExistingChat && sessions.isNotEmpty
          ? sessions.first.id
          : state.conversationId,
      flashSales: flashSales,
      budgetCombos: DefaultMarketDeals.defaultBudgetCombos,
      favoriteStalls: favoriteStalls,
      recentItems: recentItems,
    ));
  }

  /// Tạo đoạn hội thoại mới sạch cho Bếp AI
  Future<void> startNewConversation() async {
    final welcomeMessage = ChatMessage(
      message:
          'Chào ${state.userName}, mình đã sẵn sàng gợi ý thực đơn mới theo chợ ${MarketSessionController.activeMarket.value.name}!',
      isBot: true,
      timestamp: DateTime.now(),
    );
    _lastFailedMessage = null;
    _lastFailedImageBytes = null;
    _lastFailedImageMimeType = null;
    emit(state.copyWith(
      chatMessages: [welcomeMessage],
      history: const [],
      clearConversationId: true,
      clearActiveAiSourceLabel: true,
      clearErrorMessage: true,
    ));
  }

  /// Nạp lại một phiên hội thoại cũ từ lịch sử
  Future<void> loadConversation(String sessionId) async {
    if (_aiChatRepository == null) return;
    try {
      final items = await _aiChatRepository.loadSessionMessages(sessionId);
      if (isClosed) return;
      if (items.isEmpty) return;
      final restoredMessages = items
          .map((h) => ChatMessage(
                message: h.content,
                isBot: h.role == 'assistant',
                timestamp: DateTime.now(),
              ))
          .toList();
      final restoredHistory = items
          .map((h) => LlmChatHistoryItem(role: h.role, content: h.content))
          .toList();
      emit(state.copyWith(
        conversationId: sessionId,
        chatMessages: restoredMessages,
        history: restoredHistory,
        clearErrorMessage: true,
      ));
    } catch (_) {}
  }

  /// Cập nhật & lưu hồ sơ khẩu vị / dị ứng
  Future<void> updateDietaryProfile(AiDietaryProfile profile) async {
    try {
      await _localStorageService?.saveDietaryProfile(profile.toJson());
    } catch (_) {}
    if (!isClosed) {
      emit(state.copyWith(dietaryProfile: profile));
    }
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

  static double _normalizeCartQty(
    double? shopSuggestedQty,
    String? rawQuantity,
    String? sellUnit,
  ) {
    if (shopSuggestedQty != null &&
        shopSuggestedQty >= 1 &&
        shopSuggestedQty <= 20) {
      return shopSuggestedQty;
    }
    final qtyStr = (rawQuantity ?? '').trim().toLowerCase();
    final numMatch = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(qtyStr);
    if (numMatch == null) return 1.0;
    final parsed =
        double.tryParse(numMatch.group(1)!.replaceAll(',', '.')) ?? 1.0;
    if (parsed <= 0) return 1.0;
    if (parsed >= 50 && !qtyStr.contains('quả') && !qtyStr.contains('trứng')) {
      return 1.0;
    }
    return parsed < 1.0 ? 1.0 : parsed.roundToDouble().clamp(1.0, 20.0);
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
        final qty = _normalizeCartQty(
          shop?.soLuong,
          ing.dinhLuong,
          shop?.donViBan ?? ing.donVi,
        );
        final price = double.tryParse(shop?.gia ?? '0') ?? 0;
        await _addToCartUseCase(AddToCartParams(
          ingredientId: ing.maNguyenLieu,
          stallId: shop?.maGianHang ?? 'GH01',
          quantity: qty,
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

  /// Gửi tin nhắn (hỗ trợ text + ảnh Multimodal + chế độ dùng tạm Offline)
  Future<void> sendMessage(
    String message, {
    Uint8List? imageBytes,
    String? imageMimeType,
    bool allowOfflineFallback = false,
  }) async {
    final hasImage = imageBytes != null && imageBytes.isNotEmpty;
    final trimmed = message.trim();
    if (trimmed.isEmpty && !hasImage) return;

    final effectiveText = trimmed.isNotEmpty
        ? trimmed
        : 'Hãy xem ảnh này, nhận diện nguyên liệu/món ăn và gợi ý thực đơn kèm nguyên liệu cần mua thêm tại chợ DNGO.';

    final userMessage = ChatMessage(
      message: effectiveText,
      isBot: false,
      timestamp: DateTime.now(),
      attachedImageBytes: imageBytes,
    );

    final updatedMessages = [...state.chatMessages, userMessage];
    emit(state.copyWith(
      chatMessages: updatedMessages,
      isTyping: true,
      clearErrorMessage: true,
    ));

    await _sendToAI(
      effectiveText,
      imageBytes: imageBytes,
      imageMimeType: imageMimeType,
      allowOfflineFallback: allowOfflineFallback,
    );
  }

  /// Thử gửi lại tin nhắn AI vừa bị lỗi
  Future<void> retryLastMessage([String? explicitMessage]) async {
    final target = explicitMessage ?? _lastFailedMessage;
    if (target == null || target.trim().isEmpty) return;

    final filtered = state.chatMessages.where((m) => !m.isError).toList();
    emit(state.copyWith(
      chatMessages: filtered,
      isTyping: true,
      clearErrorMessage: true,
    ));
    await _sendToAI(
      target,
      imageBytes: _lastFailedImageBytes,
      imageMimeType: _lastFailedImageMimeType,
    );
  }

  /// Chủ động chuyển sang gợi ý Offline cục bộ khi user bấm "Dùng tạm Offline"
  Future<void> retryLastMessageOffline([String? explicitMessage]) async {
    final target = explicitMessage ?? _lastFailedMessage;
    if (target == null || target.trim().isEmpty) return;

    final filtered = state.chatMessages.where((m) => !m.isError).toList();
    emit(state.copyWith(
      chatMessages: filtered,
      isTyping: true,
      clearErrorMessage: true,
    ));
    await _sendToAI(
      target,
      allowOfflineFallback: true,
    );
  }

  Future<List<String>> _readCurrentCartNames() async {
    if (_cartRepository == null) return const [];
    try {
      final snapshot = await _cartRepository.getCart();
      return snapshot.items
          .map((e) => e.ingredientName.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _sendToAI(
    String message, {
    Uint8List? imageBytes,
    String? imageMimeType,
    bool allowOfflineFallback = false,
  }) async {
    var streamBotAdded = false;
    try {
      final historyItems = state.history;
      late final ChatMessage botMessage;
      late final String replyText;
      late final String sessionId;

      final attachContext = _hasLiveContextDependencies ||
          imageBytes != null ||
          allowOfflineFallback ||
          state.dietaryProfile.hasCustomPreferences;

      final activeMarket = MarketSessionController.activeMarket.value;
      final cartNames =
          attachContext ? await _readCurrentCartNames() : const <String>[];

      final params = SendAiMessageParams(
        message: message,
        sessionId: state.conversationId,
        history: historyItems
            .map((h) => AiChatHistoryEntity(role: h.role, content: h.content))
            .toList(),
        imageBytes: imageBytes,
        imageMimeType: imageMimeType,
        marketId: attachContext ? activeMarket.id : null,
        marketName: attachContext
            ? '${activeMarket.name} (${activeMarket.district})'
            : null,
        cartItems: cartNames,
        dietaryProfile: attachContext ? state.dietaryProfile : null,
        allowOfflineFallback: allowOfflineFallback,
      );

      if (_streamAiMessageUseCase != null) {
        final streamTimestamp = DateTime.now();
        AiReplyEntity? completedReply;
        var lastAccumulated = '';
        String? lastSourceLabel;

        await for (final event in _streamAiMessageUseCase(params)) {
          if (isClosed) return;
          lastAccumulated = event.accumulatedText;
          if (event.sourceLabel != null) {
            lastSourceLabel = event.sourceLabel;
          }
          if (!event.isDone) {
            if (lastAccumulated.isEmpty) continue;
            final partialMsg = ChatMessage(
              message: lastAccumulated,
              isBot: true,
              timestamp: streamTimestamp,
              responseType: 'text',
              sourceLabel: lastSourceLabel,
            );
            final current = List<ChatMessage>.from(state.chatMessages);
            if (!streamBotAdded) {
              current.add(partialMsg);
              streamBotAdded = true;
            } else {
              current[current.length - 1] = partialMsg;
            }
            emit(state.copyWith(
              chatMessages: current,
              isTyping: false,
              activeAiSourceLabel: lastSourceLabel,
            ));
          } else {
            completedReply = event.finalReply ??
                AiReplyEntity(
                  reply: lastAccumulated,
                  sessionId: state.conversationId ?? '',
                  sourceLabel: lastSourceLabel,
                );
          }
        }

        if (isClosed) return;
        final resolvedReply = completedReply ??
            AiReplyEntity(
              reply: lastAccumulated,
              sessionId: state.conversationId ?? '',
              sourceLabel: lastSourceLabel,
            );
        replyText = resolvedReply.reply;
        sessionId = resolvedReply.sessionId;
        botMessage = _mapAiReplyToChatMessage(
          resolvedReply,
          timestamp: streamTimestamp,
        );
      } else if (_sendAiMessageUseCase != null) {
        final aiReply = await _sendAiMessageUseCase(params);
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
      _lastFailedImageBytes = null;
      _lastFailedImageMimeType = null;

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

      List<AiChatSessionSummary> updatedSessions = state.chatSessions;
      if (_aiChatRepository != null) {
        try {
          updatedSessions = await _aiChatRepository.listSessions();
        } catch (_) {}
      }

      if (isClosed) return;
      emit(state.copyWith(
        chatMessages: nextMessages,
        isTyping: false,
        conversationId:
            sessionId.isNotEmpty ? sessionId : state.conversationId,
        history: updatedHistory,
        chatSessions: updatedSessions,
        activeAiSourceLabel: botMessage.sourceLabel,
      ));
    } catch (e) {
      debugPrint('❌ Error sending message to LLM: $e');
      if (isClosed) return;

      _lastFailedMessage = message;
      _lastFailedImageBytes = imageBytes;
      _lastFailedImageMimeType = imageMimeType;
      final readableError = _classifyAiError(e);
      final isConfigIssue = e is NetworkException ||
          (e is ServerException &&
              (e.statusCode == 403 ||
                  e.statusCode == 429 ||
                  e.statusCode == 503));

      final errorMessage = ChatMessage(
        message: readableError,
        isBot: true,
        timestamp: DateTime.now(),
        isError: true,
        retryMessage: message,
        isAiConfigError: isConfigIssue,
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
      sourceLabel: aiReply.sourceLabel,
    );
  }

  String _classifyAiError(Object error) {
    if (error is NetworkException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return error.message.trim().isNotEmpty
          ? error.message
          : 'Trợ lý AI phản hồi quá lâu. Vui lòng thử lại.';
    }
    if (error is ServerException) {
      if (error.statusCode == 429) {
        return error.message.trim().isNotEmpty
            ? error.message
            : 'Hệ thống AI đang quá tải (429). Vui lòng đợi giây lát rồi thử lại.';
      }
      if (error.message.trim().isNotEmpty) {
        return error.message;
      }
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
