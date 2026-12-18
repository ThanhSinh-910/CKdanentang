import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get_it/get_it.dart';
import '../config/firebase_bootstrap.dart';
import '../offline/conflict_resolver.dart';
import '../offline/connectivity_service.dart';
import '../offline/desktop_sqflite_initializer.dart';
import '../offline/local_database_service.dart';
import '../offline/sync_manager.dart';
import '../services/accessibility_service.dart';
import '../services/address_book_service.dart';
import '../services/ai_gateway_service.dart';
import '../services/admin_ai_service.dart';
import '../services/api_service.dart';
import '../services/seller_ai_service.dart';
import '../services/theme_service.dart';
import '../services/location_service.dart';
import '../services/cloud_image_upload_service.dart';
import '../services/dispute_service.dart';
import '../services/favorite_stall_service.dart';
import '../services/flash_sale_service.dart';
import '../services/local_storage_service.dart';
import '../services/voucher_service.dart';
import '../services/auth/auth_service.dart';
import '../services/category_service.dart';
import '../services/mon_an_service.dart';
import '../services/nguyen_lieu_service.dart';
import '../services/gian_hang_service.dart';
import '../services/danh_muc_nguyen_lieu_service.dart';
import '../services/navigation_state_service.dart';
import '../services/khu_vuc_service.dart';
import '../services/cho_service.dart';
import '../services/chat_ai_service.dart';
import '../services/llm_chatbot_service.dart';
import '../services/search_service.dart';
import '../services/search_history_service.dart';
import '../services/cart_api_service.dart';
import '../services/geocoding_service.dart';
import '../services/market_manager_service.dart';
import '../services/nhom_nguyen_lieu_service.dart';
import '../services/order_service.dart';
import '../services/realtime_notification_service.dart';
import '../services/revenue_service.dart';
import '../services/review_api_service.dart';
import '../services/seller_order_service.dart';
import '../services/shop_api_service.dart';
import '../services/user_profile_service.dart';
import '../services/vnpay_service.dart';
import '../../feature/admin/approval/data/datasources/firebase_account_approval_datasource.dart';
import '../../feature/admin/approval/data/repositories/account_approval_repository_impl.dart';
import '../../feature/admin/approval/domain/repositories/account_approval_repository.dart';
import '../../feature/admin/approval/domain/usecases/account_approval_usecases.dart';
import '../../feature/admin/approval/presentation/cubit/account_approval_cubit.dart';
import '../../feature/admin/home/presentation/cubit/admin_home_cubit.dart';
import '../../feature/admin/map/presentation/cubit/admin_map_cubit.dart';
import '../../feature/admin/map/update/presentation/cubit/update_stall_cubit.dart';
import '../../feature/admin/market/presentation/cubit/market_info_cubit.dart';
import '../../feature/admin/seller/presentation/cubit/seller_management_cubit.dart';
import '../../feature/admin/tax_ledger/data/datasources/firebase_market_finance_datasource.dart';
import '../../feature/admin/tax_ledger/data/export/platform_csv_export_gateway.dart';
import '../../feature/admin/tax_ledger/data/repositories/market_finance_repository_impl.dart';
import '../../feature/admin/tax_ledger/domain/repositories/csv_export_gateway.dart';
import '../../feature/admin/tax_ledger/domain/repositories/market_finance_repository.dart';
import '../../feature/admin/tax_ledger/domain/usecases/market_finance_usecases.dart';
import '../../feature/admin/tax_ledger/presentation/cubit/admin_finance_cubit.dart';
import '../../feature/admin/user/presentation/cubit/admin_user_cubit.dart';
import '../../feature/auth/data/datasources/firebase_auth_datasource.dart';
import '../../feature/auth/data/repositories/auth_repository_impl.dart';
import '../../feature/auth/domain/repositories/auth_repository.dart';
import '../../feature/auth/domain/usecases/change_password_usecase.dart';
import '../../feature/auth/domain/usecases/check_auth_session_usecase.dart';
import '../../feature/auth/domain/usecases/get_current_user_usecase.dart';
import '../../feature/auth/domain/usecases/login_usecase.dart';
import '../../feature/auth/domain/usecases/logout_usecase.dart';
import '../../feature/auth/domain/usecases/register_usecase.dart';
import '../../feature/auth/domain/usecases/send_password_reset_usecase.dart';
import '../../feature/forgot_password/presentation/cubit/forgot_password_cubit.dart';
import '../../feature/buyer/ai_scanner/data/datasources/ingredient_semantic_matcher.dart';
import '../../feature/buyer/ai_scanner/data/datasources/mlkit_vision_engine.dart';
import '../../feature/buyer/ai_scanner/data/repositories/on_device_ai_repository_impl.dart';
import '../../feature/buyer/ai_scanner/domain/repositories/on_device_ai_repository.dart';
import '../../feature/buyer/ai_scanner/domain/usecases/ai_scanner_usecases.dart';
import '../../feature/buyer/ai_scanner/presentation/cubit/ai_scanner_cubit.dart';
import '../../feature/buyer/cart/data/datasources/firebase_cart_datasource.dart';
import '../../feature/buyer/cart/data/datasources/local_cart_datasource.dart';
import '../../feature/buyer/cart/data/models/cart_item_model.dart';
import '../../feature/buyer/cart/data/repositories/cart_repository_impl.dart';
import '../../feature/buyer/cart/domain/repositories/cart_repository.dart';
import '../../feature/buyer/cart/domain/usecases/cart_usecases.dart';
import '../../feature/buyer/cart/presentation/cubit/cart_cubit.dart';
import '../../feature/buyer/home/data/datasources/ai_remote_datasource.dart';
import '../../feature/buyer/home/data/repositories/ai_chat_repository_impl.dart';
import '../../feature/buyer/home/domain/repositories/ai_chat_repository.dart';
import '../../feature/buyer/home/domain/usecases/send_ai_message_usecase.dart';
import '../../feature/buyer/home/presentation/cubit/home_cubit.dart';
import '../../feature/buyer/ingredient/data/datasources/firebase_ingredient_datasource.dart';
import '../../feature/buyer/ingredient/data/datasources/local_ingredient_datasource.dart';
import '../../feature/buyer/ingredient/data/repositories/ingredient_repository_impl.dart';
import '../../feature/buyer/ingredient/domain/repositories/ingredient_repository.dart';
import '../../feature/buyer/ingredient/domain/usecases/get_categories_usecase.dart';
import '../../feature/buyer/ingredient/domain/usecases/get_ingredient_detail_usecase.dart';
import '../../feature/buyer/ingredient/domain/usecases/get_ingredients_usecase.dart';
import '../../feature/buyer/ingredient/presentation/category_ingredient/cubit/category_ingredient_cubit.dart';
import '../../feature/buyer/ingredient/presentation/ingredient/cubit/ingredient_cubit.dart';
import '../../feature/buyer/ingredient/presentation/ingredient_detail/cubit/ingredient_detail_cubit.dart';
import '../../feature/chat/data/datasources/firebase_chat_datasource.dart';
import '../../feature/chat/data/repositories/chat_repository_impl.dart';
import '../../feature/chat/domain/repositories/chat_repository.dart';
import '../../feature/chat/domain/usecases/chat_usecases.dart';
import '../../feature/chat/presentation/cubit/chat_hub_cubit.dart';
import '../../feature/buyer/order/data/datasources/firebase_order_datasource.dart';
import '../../feature/buyer/order/data/repositories/order_repository_impl.dart';
import '../../feature/buyer/order/domain/repositories/order_repository.dart';
import '../../feature/buyer/order/domain/usecases/order_usecases.dart';
import '../../feature/buyer/order/presentation/order/cubit/order_cubit.dart';
import '../../feature/buyer/order/presentation/order_detail/cubit/order_detail_cubit.dart';
import '../../feature/buyer/payment/presentation/cubit/payment_cubit.dart';
import '../../feature/buyer/product/presentation/cubit/product_cubit.dart';
import '../../feature/buyer/review/data/datasources/firebase_review_datasource.dart';
import '../../feature/buyer/review/data/repositories/review_repository_impl.dart';
import '../../feature/buyer/review/domain/repositories/review_repository.dart';
import '../../feature/buyer/review/domain/usecases/review_usecases.dart';
import '../../feature/buyer/review/presentation/cubit/review_cubit.dart';
import '../../feature/buyer/search/presentation/cubit/search_cubit.dart';
import '../../feature/buyer/shop/presentation/shop_cubit.dart';
import '../../feature/buyer/shops/presentation/cubit/all_shops_cubit.dart';
import '../../feature/login/presentation/cubit/login_cubit.dart';
import '../../feature/seller/home/presentation/cubit/home_cubit.dart';
import '../../feature/seller/main/presentation/cubit/seller_main_cubit.dart';
import '../../feature/seller/order/presentation/cubit/order_cubit.dart';
import '../../feature/seller/revenue/presentation/cubit/revenue_cubit.dart';
import '../../feature/seller/user/presentation/cubit/user_cubit.dart';
import '../../feature/shipper/data/datasources/firebase_shipper_datasource.dart';
import '../../feature/shipper/data/repositories/shipper_repository_impl.dart';
import '../../feature/shipper/domain/repositories/shipper_repository.dart';
import '../../feature/shipper/domain/usecases/shipper_usecases.dart';
import '../../feature/shipper/presentation/cubit/shipper_cubit.dart';
import '../../feature/signup/presentation/cubit/signup_cubit.dart';
import '../../feature/splash/presentation/cubit/splash_cubit.dart';
import '../../feature/user/presentation/cubit/user_cubit.dart';
import '../../feature/user/presentation/edit_profile/cubit/edit_profile_cubit.dart';
import '../utils/app_logger.dart';

/// Dependency Injection Container sử dụng GetIt
final getIt = GetIt.instance;

/// Initialize all dependencies
Future<void> initDependencies() async {
  AppLogger.info('🚀 Initializing dependencies...');

  // ==================== Core Storage, Offline & Network ====================
  final localStorageService = await LocalStorageService.getInstance();
  getIt.registerSingleton<LocalStorageService>(localStorageService);

  final connectivityService = ConnectivityServiceImpl();
  getIt.registerSingleton<ConnectivityService>(connectivityService);

  final desktopSqfliteReady = kIsWeb ? false : initDesktopSqfliteIfNeeded();
  final localDatabaseService = LocalDatabaseService(
    forceMemoryFallback: !kIsWeb && !desktopSqfliteReady,
  );
  getIt.registerSingleton<LocalDatabaseService>(localDatabaseService);

  const conflictResolver = ConflictResolver();
  getIt.registerSingleton<ConflictResolver>(conflictResolver);

  final syncManager = SyncManager(
    connectivityService: connectivityService,
    localDatabase: localDatabaseService,
    conflictResolver: conflictResolver,
  );
  getIt.registerSingleton<SyncManager>(syncManager);

  final realtimeNotificationService = RealtimeNotificationService();
  getIt.registerSingleton<RealtimeNotificationService>(
    realtimeNotificationService,
  );

  final apiService = ApiService(localStorageService);
  getIt.registerSingleton<ApiService>(apiService);

  final authService = AuthService(
    apiService: apiService,
    localStorage: localStorageService,
  );
  apiService.onUnauthorized = authService.handleUnauthorized;
  getIt.registerSingleton<AuthService>(authService);

  // ==================== Services ====================
  getIt.registerLazySingleton<CategoryService>(() => CategoryService());
  getIt.registerLazySingleton<MonAnService>(() => MonAnService());
  getIt.registerLazySingleton<NguyenLieuService>(() => NguyenLieuService());
  getIt.registerLazySingleton<GianHangService>(() => GianHangService());
  getIt.registerLazySingleton<DanhMucNguyenLieuService>(
    () => DanhMucNguyenLieuService(),
  );
  getIt.registerLazySingleton<NhomNguyenLieuService>(
    () => NhomNguyenLieuService(apiService: apiService),
  );
  getIt.registerLazySingleton<KhuVucService>(() => KhuVucService(authService));
  getIt.registerLazySingleton<ChoService>(() => ChoService(authService));
  getIt.registerLazySingleton<ChatAIService>(() => ChatAIService());
  getIt.registerLazySingleton<LlmChatbotService>(
    () => LlmChatbotService(chatAiService: getIt<ChatAIService>()),
  );
  getIt.registerLazySingleton<AiGatewayService>(
    () => AiGatewayService(
      localStorage: localStorageService,
    ),
  );
  getIt.registerLazySingleton<SellerAiService>(
    () => SellerAiService(gateway: getIt<AiGatewayService>()),
  );
  getIt.registerLazySingleton<AdminAiService>(
    () => AdminAiService(gateway: getIt<AiGatewayService>()),
  );
  getIt.registerLazySingleton<SearchService>(() => SearchService());
  getIt.registerLazySingleton<SearchHistoryService>(
    () => SearchHistoryService(localStorageService.prefs),
  );
  getIt.registerLazySingleton<CartApiService>(() => CartApiService());
  getIt.registerLazySingleton<NavigationStateService>(
    () => NavigationStateService(localStorageService.prefs),
  );
  getIt.registerLazySingleton<GeocodingService>(
    () => GeocodingService(apiService: apiService),
  );
  getIt.registerLazySingleton<LocationService>(() => LocationService());

  final addressBookService = AddressBookService(
    localStorage: localStorageService,
  );
  await addressBookService.loadAddresses();
  getIt.registerSingleton<AddressBookService>(addressBookService);

  final accessibilityService = AccessibilityService(
    localStorage: localStorageService,
  );
  getIt.registerSingleton<AccessibilityService>(accessibilityService);

  final themeService = ThemeService(
    localStorage: localStorageService,
  );
  getIt.registerSingleton<ThemeService>(themeService);
  getIt.registerLazySingleton<VNPayService>(
    () => VNPayService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<OrderService>(
    () => OrderService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<SellerOrderService>(
    () => SellerOrderService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<UserProfileService>(
    () => UserProfileService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<MarketManagerService>(
    () => MarketManagerService(apiService: apiService),
  );
  getIt.registerLazySingleton<ReviewApiService>(
    () => ReviewApiService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<ShopApiService>(
    () => ShopApiService(apiService: apiService, authService: authService),
  );
  getIt.registerLazySingleton<RevenueService>(
    () => RevenueService(apiService: apiService),
  );
  getIt.registerLazySingleton<CloudImageUploadService>(
    () => CloudImageUploadService(dio: apiService.dio),
  );
  getIt.registerLazySingleton<FlashSaleService>(() => FlashSaleService());
  getIt.registerLazySingleton<VoucherService>(() => VoucherService());
  getIt.registerLazySingleton<FavoriteStallService>(
    () => FavoriteStallService(),
  );
  getIt.registerLazySingleton<DisputeService>(() => DisputeService());

  // ==================== DataSources ====================
  getIt.registerLazySingleton<LocalIngredientDataSource>(
    () => LocalIngredientDataSource(localDatabaseService),
  );
  getIt.registerLazySingleton<LocalCartDataSource>(
    () => LocalCartDataSource(localDatabaseService),
  );
  getIt.registerLazySingleton<AiRemoteDataSource>(
    () => AiRemoteDataSource(aiGateway: getIt<AiGatewayService>()),
  );
  getIt.registerLazySingleton<MlKitVisionEngine>(
    () => createDefaultMlKitVisionEngine(),
  );
  getIt.registerLazySingleton<IngredientSemanticMatcher>(
    () => const IngredientSemanticMatcher(),
  );

  // ==================== Repositories (Domain -> Data) ====================
  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      restAuthService: authService,
      firebaseAuthDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseAuthDataSource(localStorage: localStorageService)
          : null,
    ),
  );

  getIt.registerLazySingleton<IngredientRepository>(
    () => IngredientRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseIngredientDataSource()
          : null,
      nguyenLieuService: getIt<NguyenLieuService>(),
      danhMucService: getIt<DanhMucNguyenLieuService>(),
      localDataSource: getIt<LocalIngredientDataSource>(),
      connectivityService: connectivityService,
    ),
  );

  final firebaseCartDataSource =
      FirebaseBootstrap.isInitialized ? FirebaseCartDataSource() : null;
  final localCartDataSource = getIt<LocalCartDataSource>();

  getIt.registerLazySingleton<CartRepository>(
    () => CartRepositoryImpl(
      firebaseDataSource: firebaseCartDataSource,
      restCartApiService: getIt<CartApiService>(),
      localCartDataSource: localCartDataSource,
      connectivityService: connectivityService,
      authService: authService,
      syncManager: syncManager,
    ),
  );

  getIt.registerLazySingleton<OrderRepository>(
    () => OrderRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseOrderDataSource()
          : null,
      restOrderService: getIt<OrderService>(),
      cartRepository: getIt<CartRepository>(),
      localDb: localDatabaseService,
      connectivityService: connectivityService,
      syncManager: syncManager,
    ),
  );

  getIt.registerLazySingleton<ReviewRepository>(
    () => ReviewRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseReviewDataSource()
          : null,
      restReviewService: getIt<ReviewApiService>(),
      localDb: localDatabaseService,
      connectivityService: connectivityService,
      syncManager: syncManager,
    ),
  );

  getIt.registerLazySingleton<AiChatRepository>(
    () => AiChatRepositoryImpl(
      remoteDataSource: getIt<AiRemoteDataSource>(),
      localDb: localDatabaseService,
      connectivityService: connectivityService,
    ),
  );

  final firebaseChatDataSource =
      FirebaseBootstrap.isInitialized ? FirebaseChatDataSource() : null;

  getIt.registerLazySingleton<ChatRepository>(
    () => ChatRepositoryImpl(
      firebaseDataSource: firebaseChatDataSource,
      localDb: localDatabaseService,
      connectivityService: connectivityService,
      authService: authService,
      syncManager: syncManager,
    ),
  );

  getIt.registerLazySingleton<OnDeviceAiRepository>(
    () => OnDeviceAiRepositoryImpl(
      visionEngine: getIt<MlKitVisionEngine>(),
      matcher: getIt<IngredientSemanticMatcher>(),
      ingredientRepository: getIt<IngredientRepository>(),
      localDb: localDatabaseService,
      aiGateway: getIt<AiGatewayService>(),
      connectivityService: connectivityService,
    ),
  );

  getIt.registerLazySingleton<ShipperRepository>(
    () => ShipperRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseShipperDataSource()
          : null,
      localDb: localDatabaseService,
      connectivityService: connectivityService,
    ),
  );

  getIt.registerLazySingleton<MarketFinanceRepository>(
    () => MarketFinanceRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseMarketFinanceDataSource()
          : null,
      localDb: localDatabaseService,
      connectivityService: connectivityService,
    ),
  );
  getIt.registerLazySingleton<CsvExportGateway>(
    () => const PlatformCsvExportGateway(),
  );

  getIt.registerLazySingleton<AccountApprovalRepository>(
    () => AccountApprovalRepositoryImpl(
      firebaseDataSource: FirebaseBootstrap.isInitialized
          ? FirebaseAccountApprovalDataSource()
          : null,
    ),
  );

  // Đăng ký SyncManager handlers để đồng bộ hàng đợi Offline -> Online với ConflictResolver
  syncManager.registerHandler('cart', (item, resolver) async {
    final model = CartItemModel.fromJson(item.payload);

    if (FirebaseBootstrap.isInitialized && firebaseCartDataSource != null) {
      if (item.operation == 'delete') {
        await firebaseCartDataSource.deleteItem(model.id);
        return null;
      }

      final remoteSnap = await firebaseCartDataSource.getItemSnapshot(model.id);
      final resolved = resolver.resolve(
        clientPayload: item.payload,
        clientUpdatedAt: item.clientUpdatedAt,
        serverPayload: remoteSnap?.payload ?? const {},
        serverUpdatedAt:
            remoteSnap?.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        strategy: ConflictStrategy.lastWriteWins,
      );

      final resolvedModel = CartItemModel.fromJson(resolved.resolvedPayload);
      if (resolved.winner == ConflictWinner.client || remoteSnap == null) {
        if (resolvedModel.ingredientName.isNotEmpty) {
          await firebaseCartDataSource.upsertItem(resolvedModel);
        } else {
          await firebaseCartDataSource.updateQuantityOnly(
            model.id,
            resolvedModel.quantity,
          );
        }
      } else {
        final uid = await authService.getBuyerId() ?? 'guest';
        await localCartDataSource.upsertSyncedItem(uid, resolvedModel);
      }
      return null;
    }

    final cartApi = getIt<CartApiService>();
    if (item.operation == 'delete') {
      await cartApi.deleteCartItem(
        maNguyenLieu: model.ingredientId,
        maGianHang: model.stallId,
        cartId: model.cartId,
      );
      return null;
    }
    final resolved = resolver.resolve(
      clientPayload: item.payload,
      clientUpdatedAt: item.clientUpdatedAt,
      serverPayload: const {},
      serverUpdatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      strategy: ConflictStrategy.clientWins,
    );
    await cartApi.addToCart(
      maNguyenLieu: model.ingredientId,
      maGianHang: model.stallId,
      soLuong: (resolved.resolvedPayload['quantity'] as num?)?.toDouble() ?? 1,
    );
    return null;
  });

  syncManager.registerHandler('review', (item, resolver) async {
    await getIt<ReviewRepository>().submitReview(
      shopId: (item.payload['shopId'] ?? '').toString(),
      rating: (item.payload['rating'] as num?)?.toInt() ?? 5,
      comment: (item.payload['comment'] ?? '').toString(),
      orderId: item.payload['orderId']?.toString(),
      ingredientId: item.payload['ingredientId']?.toString(),
      images: (item.payload['images'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
    return null;
  });

  syncManager.registerHandler('order_cancel', (item, resolver) async {
    final orderId = (item.payload['orderId'] ?? item.entityId).toString();
    await getIt<OrderRepository>().cancelOrder(orderId);
    return null;
  });

  syncManager.registerHandler('chat_message', (item, resolver) async {
    if (firebaseChatDataSource == null) {
      throw Exception('Firebase chat chưa được khởi tạo để đồng bộ.');
    }
    await firebaseChatDataSource.sendMessage(
      roomId: (item.payload['roomId'] ?? '').toString(),
      senderId: (item.payload['senderId'] ?? '').toString(),
      text: (item.payload['text'] ?? '').toString(),
    );
    return null;
  });

  // ==================== UseCases ====================
  getIt.registerLazySingleton(() => LoginUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => RegisterUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => LogoutUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => GetCurrentUserUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => CheckAuthSessionUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => ChangePasswordUseCase(getIt<AuthRepository>()));
  getIt.registerLazySingleton(() => SendPasswordResetUseCase(getIt<AuthRepository>()));

  getIt.registerLazySingleton(() => GetCategoriesUseCase(getIt<IngredientRepository>()));
  getIt.registerLazySingleton(() => GetIngredientsUseCase(getIt<IngredientRepository>()));
  getIt.registerLazySingleton(() => GetIngredientDetailUseCase(getIt<IngredientRepository>()));

  getIt.registerLazySingleton(() => GetCartUseCase(getIt<CartRepository>()));
  getIt.registerLazySingleton(() => AddToCartUseCase(getIt<CartRepository>()));
  getIt.registerLazySingleton(() => UpdateCartItemUseCase(getIt<CartRepository>()));
  getIt.registerLazySingleton(() => RemoveCartItemUseCase(getIt<CartRepository>()));
  getIt.registerLazySingleton(() => CheckoutCartUseCase(getIt<CartRepository>()));

  getIt.registerLazySingleton(() => GetOrdersUseCase(getIt<OrderRepository>()));
  getIt.registerLazySingleton(() => GetOrderDetailUseCase(getIt<OrderRepository>()));
  getIt.registerLazySingleton(() => CancelOrderUseCase(getIt<OrderRepository>()));
  getIt.registerLazySingleton(() => ReorderUseCase(getIt<OrderRepository>()));

  getIt.registerLazySingleton(() => GetStoreReviewsUseCase(getIt<ReviewRepository>()));
  getIt.registerLazySingleton(() => SubmitReviewUseCase(getIt<ReviewRepository>()));

  getIt.registerLazySingleton(() => SendAiMessageUseCase(getIt<AiChatRepository>()));
  getIt.registerLazySingleton(() => StreamAiMessageUseCase(getIt<AiChatRepository>()));

  getIt.registerLazySingleton(() => GetChatBackendStatusUseCase(getIt<ChatRepository>()));
  getIt.registerLazySingleton(() => GetChatCurrentUserIdUseCase(getIt<ChatRepository>()));
  getIt.registerLazySingleton(() => WatchChatRoomsUseCase(getIt<ChatRepository>()));
  getIt.registerLazySingleton(() => WatchChatMessagesUseCase(getIt<ChatRepository>()));
  getIt.registerLazySingleton(() => SendChatMessageUseCase(getIt<ChatRepository>()));

  getIt.registerLazySingleton(() => AnalyzeIngredientImageUseCase(getIt<OnDeviceAiRepository>()));
  getIt.registerLazySingleton(() => ScanShoppingListImageUseCase(getIt<OnDeviceAiRepository>()));
  getIt.registerLazySingleton(() => ScanShoppingListImageWithBytesUseCase(getIt<OnDeviceAiRepository>()));
  getIt.registerLazySingleton(() => ParseShoppingListTextUseCase(getIt<OnDeviceAiRepository>()));
  getIt.registerLazySingleton(() => GetAiScanHistoryUseCase(getIt<OnDeviceAiRepository>()));

  // Shipper UseCases
  getIt.registerLazySingleton(() => GetAvailableShipperOrdersUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => GetMyActiveShipperOrdersUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => GetShipperHistoryUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => AcceptShipperOrderUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => MarkStallPickedUpUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => StartShippingUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => CompleteDeliveryUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => ReportDeliveryIssueUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => GetShipperWalletUseCase(getIt<ShipperRepository>()));
  getIt.registerLazySingleton(() => SubmitCodSettlementUseCase(getIt<ShipperRepository>()));

  // Admin Tax & Ledger UseCases
  getIt.registerLazySingleton(() => GetTaxOverviewUseCase(getIt<MarketFinanceRepository>()));
  getIt.registerLazySingleton(() => CollectStallTaxUseCase(getIt<MarketFinanceRepository>()));
  getIt.registerLazySingleton(() => GetMarketLedgerUseCase(getIt<MarketFinanceRepository>()));
  getIt.registerLazySingleton(() => AddMarketLedgerEntryUseCase(getIt<MarketFinanceRepository>()));
  getIt.registerLazySingleton(() => const GenerateTaxCsvUseCase());
  getIt.registerLazySingleton(() => ExportTaxCsvUseCase(getIt<CsvExportGateway>()));

  // Admin Account Approval UseCases
  getIt.registerLazySingleton(() => GetPendingAccountsUseCase(getIt<AccountApprovalRepository>()));
  getIt.registerLazySingleton(() => ApproveAccountUseCase(getIt<AccountApprovalRepository>()));
  getIt.registerLazySingleton(() => RejectAccountUseCase(getIt<AccountApprovalRepository>()));

  // ==================== BLoCs / Cubits (Factories) ====================
  getIt.registerFactory<LoginCubit>(
    () => LoginCubit(
      loginUseCase: getIt<LoginUseCase>(),
      logoutUseCase: getIt<LogoutUseCase>(),
      authService: authService,
    ),
  );
  getIt.registerFactory<SignUpCubit>(
    () => SignUpCubit(
      registerUseCase: getIt<RegisterUseCase>(),
      authService: authService,
    ),
  );
  getIt.registerFactory<ForgotPasswordCubit>(
    () => ForgotPasswordCubit(
      sendPasswordResetUseCase: getIt<SendPasswordResetUseCase>(),
    ),
  );
  getIt.registerFactory<SplashCubit>(
    () => SplashCubit(
      checkAuthSessionUseCase: getIt<CheckAuthSessionUseCase>(),
      authService: authService,
      localStorage: localStorageService,
    ),
  );
  getIt.registerFactory<HomeCubit>(
    () => HomeCubit(
      sendAiMessageUseCase: getIt<SendAiMessageUseCase>(),
      streamAiMessageUseCase: getIt<StreamAiMessageUseCase>(),
      llmService: getIt<LlmChatbotService>(),
      authService: authService,
      aiChatRepository: getIt<AiChatRepository>(),
      cartRepository: getIt<CartRepository>(),
      localStorageService: localStorageService,
    ),
  );
  getIt.registerFactory<CartCubit>(
    () => CartCubit(
      cartApiService: getIt<CartApiService>(),
      nguyenLieuService: getIt<NguyenLieuService>(),
      getCartUseCase: getIt<GetCartUseCase>(),
      updateCartItemUseCase: getIt<UpdateCartItemUseCase>(),
      removeCartItemUseCase: getIt<RemoveCartItemUseCase>(),
      checkoutCartUseCase: getIt<CheckoutCartUseCase>(),
    ),
  );
  getIt.registerFactory<PaymentCubit>(
    () => PaymentCubit(
      geocodingService: getIt<GeocodingService>(),
      vnpayService: getIt<VNPayService>(),
      cartApiService: getIt<CartApiService>(),
      userProfileService: getIt<UserProfileService>(),
    ),
  );
  getIt.registerFactory<ShopCubit>(
    () => ShopCubit(
      gianHangService: getIt<GianHangService>(),
      cartApiService: getIt<CartApiService>(),
    ),
  );
  getIt.registerFactory<OrderCubit>(
    () => OrderCubit(
      orderService: getIt<OrderService>(),
      getOrdersUseCase: getIt<GetOrdersUseCase>(),
    ),
  );
  getIt.registerFactory<OrderDetailCubit>(
    () => OrderDetailCubit(
      orderService: getIt<OrderService>(),
      getOrderDetailUseCase: getIt<GetOrderDetailUseCase>(),
      cancelOrderUseCase: getIt<CancelOrderUseCase>(),
      reorderUseCase: getIt<ReorderUseCase>(),
      cartApiService: getIt<CartApiService>(),
    ),
  );
  getIt.registerFactory<ReviewCubit>(
    () => ReviewCubit(
      getStoreReviewsUseCase: getIt<GetStoreReviewsUseCase>(),
      submitReviewUseCase: getIt<SubmitReviewUseCase>(),
    ),
  );
  getIt.registerFactory<IngredientDetailCubit>(
    () => IngredientDetailCubit(
      nguyenLieuService: getIt<NguyenLieuService>(),
      reviewService: getIt<ReviewApiService>(),
      cartApiService: getIt<CartApiService>(),
      getDetailUseCase: getIt<GetIngredientDetailUseCase>(),
      addToCartUseCase: getIt<AddToCartUseCase>(),
    ),
  );
  getIt.registerFactory<SearchCubit>(() => SearchCubit());
  getIt.registerFactory<ProductCubit>(() => ProductCubit());
  getIt.registerFactory<IngredientCubit>(() => IngredientCubit());
  getIt.registerFactory<CategoryIngredientCubit>(
    () => CategoryIngredientCubit(
      getIngredientsUseCase: getIt<GetIngredientsUseCase>(),
      nguyenLieuService: getIt<NguyenLieuService>(),
    ),
  );
  getIt.registerFactory<ChatHubCubit>(
    () => ChatHubCubit(
      getBackendStatusUseCase: getIt<GetChatBackendStatusUseCase>(),
      getCurrentUserIdUseCase: getIt<GetChatCurrentUserIdUseCase>(),
      watchRoomsUseCase: getIt<WatchChatRoomsUseCase>(),
      watchMessagesUseCase: getIt<WatchChatMessagesUseCase>(),
      sendMessageUseCase: getIt<SendChatMessageUseCase>(),
    ),
  );
  getIt.registerFactory<AiScannerCubit>(
    () => AiScannerCubit(
      analyzeImageUseCase: getIt<AnalyzeIngredientImageUseCase>(),
      scanListImageUseCase: getIt<ScanShoppingListImageUseCase>(),
      scanListImageWithBytesUseCase: getIt<ScanShoppingListImageWithBytesUseCase>(),
      parseListTextUseCase: getIt<ParseShoppingListTextUseCase>(),
      getHistoryUseCase: getIt<GetAiScanHistoryUseCase>(),
      addToCartUseCase: getIt<AddToCartUseCase>(),
    ),
  );
  getIt.registerFactory<AllShopsCubit>(() => AllShopsCubit());
  getIt.registerFactory<UserCubit>(
    () => UserCubit(
      authService: authService,
      orderService: getIt<OrderService>(),
      getOrdersUseCase: getIt<GetOrdersUseCase>(),
    ),
  );
  getIt.registerFactory<EditProfileCubit>(
    () => EditProfileCubit(
      profileService: getIt<UserProfileService>(),
      geocodingService: getIt<GeocodingService>(),
    ),
  );
  getIt.registerFactory<AdminHomeCubit>(
    () => AdminHomeCubit(
      service: getIt<MarketManagerService>(),
      authService: authService,
    ),
  );
  getIt.registerFactory<AdminMapCubit>(
    () => AdminMapCubit(marketManagerService: getIt<MarketManagerService>()),
  );
  getIt.registerFactory<MarketInfoCubit>(
    () => MarketInfoCubit(service: getIt<MarketManagerService>()),
  );
  getIt.registerFactory<SellerManagementCubit>(
    () => SellerManagementCubit(service: getIt<MarketManagerService>()),
  );
  getIt.registerFactory<AdminUserCubit>(
    () => AdminUserCubit(
      authService: authService,
      profileService: getIt<UserProfileService>(),
      marketManagerService: getIt<MarketManagerService>(),
      changePasswordUseCase: getIt<ChangePasswordUseCase>(),
    ),
  );
  getIt.registerFactory<UpdateStallCubit>(
    () => UpdateStallCubit(marketManagerService: getIt<MarketManagerService>()),
  );
  getIt.registerFactory<SellerMainCubit>(() => SellerMainCubit());
  getIt.registerFactory<SellerHomeCubit>(
    () => SellerHomeCubit(
      authService: authService,
      orderService: getIt<SellerOrderService>(),
      revenueService: getIt<RevenueService>(),
      shopService: getIt<GianHangService>(),
      localStorageService: localStorageService,
    ),
  );
  getIt.registerFactory<SellerOrderCubit>(
    () => SellerOrderCubit(orderService: getIt<SellerOrderService>()),
  );
  getIt.registerFactory<SellerUserCubit>(
    () => SellerUserCubit(
      authService: authService,
      profileService: getIt<UserProfileService>(),
      orderService: getIt<SellerOrderService>(),
      shopService: getIt<GianHangService>(),
    ),
  );
  getIt.registerFactory<SellerRevenueCubit>(
    () => SellerRevenueCubit(
      revenueService: getIt<RevenueService>(),
      orderService: getIt<SellerOrderService>(),
    ),
  );
  getIt.registerFactory<ShipperCubit>(
    () => ShipperCubit(
      getAvailableOrders: getIt<GetAvailableShipperOrdersUseCase>(),
      getActiveOrders: getIt<GetMyActiveShipperOrdersUseCase>(),
      getHistory: getIt<GetShipperHistoryUseCase>(),
      acceptOrder: getIt<AcceptShipperOrderUseCase>(),
      markStallPickedUp: getIt<MarkStallPickedUpUseCase>(),
      startShipping: getIt<StartShippingUseCase>(),
      completeDelivery: getIt<CompleteDeliveryUseCase>(),
      reportIssue: getIt<ReportDeliveryIssueUseCase>(),
      getWallet: getIt<GetShipperWalletUseCase>(),
      submitSettlement: getIt<SubmitCodSettlementUseCase>(),
    ),
  );
  getIt.registerFactory<AdminFinanceCubit>(
    () => AdminFinanceCubit(
      getTaxOverview: getIt<GetTaxOverviewUseCase>(),
      collectTax: getIt<CollectStallTaxUseCase>(),
      getLedger: getIt<GetMarketLedgerUseCase>(),
      addLedgerEntry: getIt<AddMarketLedgerEntryUseCase>(),
      generateTaxCsv: getIt<GenerateTaxCsvUseCase>(),
      exportTaxCsv: getIt<ExportTaxCsvUseCase>(),
    ),
  );
  getIt.registerFactory<AccountApprovalCubit>(
    () => AccountApprovalCubit(
      getPendingAccounts: getIt<GetPendingAccountsUseCase>(),
      approveAccount: getIt<ApproveAccountUseCase>(),
      rejectAccount: getIt<RejectAccountUseCase>(),
    ),
  );

  AppLogger.info('✅ All dependencies initialized successfully');
}

/// Clear all dependencies (useful for testing)
Future<void> clearDependencies() async {
  await getIt.reset();
  AppLogger.info('🧹 All dependencies cleared');
}

/// Check if a dependency is registered
bool isDependencyRegistered<T extends Object>() {
  return getIt.isRegistered<T>();
}

/// Get a registered dependency
T getDependency<T extends Object>() {
  return getIt<T>();
}

/// Unregister a specific dependency
void unregisterDependency<T extends Object>() {
  if (isDependencyRegistered<T>()) {
    getIt.unregister<T>();
    AppLogger.info('🗑️ ${T.toString()} unregistered');
  }
}
