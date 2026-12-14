import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../feature/buyer/ingredient/presentation/ingredient_detail/screen/ingredient_detail_page.dart';
import '../../feature/buyer/ingredient/presentation/category_ingredient/screen/category_ingredient_screen.dart';
import '../../feature/buyer/shops/presentation/screen/all_shops_screen.dart';
import '../../feature/buyer/shop/presentation/shop_page.dart';
import '../../feature/buyer/shop/presentation/shop_cubit.dart';
import '../../feature/seller/ingredient/presentation/cubit/ingredient_state.dart';
import '../../feature/seller/ingredient/add/presentation/screen/add_ingredient_screen.dart';
import '../../feature/seller/ingredient/update/presentation/screen/update_ingredient_screen.dart';
import '../../feature/seller/user/presentation/screen/seller_user_screen.dart';
import '../../feature/seller/main/presentation/screen/seller_main_screen.dart';
import '../../feature/seller/order/presentation/screen/order_screen.dart';
import '../../feature/seller/revenue/presentation/screen/revenue_screen.dart';
import '../../feature/admin/approval/presentation/screen/account_approval_screen.dart';
import '../../feature/admin/dispute/presentation/screen/admin_dispute_screen.dart';
import '../../feature/buyer/market_map/presentation/screen/buyer_market_map_screen.dart';
import '../../feature/admin/main/presentation/screen/admin_main_screen.dart';
import '../../feature/admin/map/presentation/screen/admin_map_screen.dart';
import '../../feature/admin/map/update/presentation/screen/update_stall_screen.dart';
import '../models/market_map_model.dart';
import '../../feature/admin/seller/presentation/screen/seller_management_screen.dart';
import '../../feature/admin/tax_ledger/presentation/screen/admin_ledger_screen.dart';
import '../../feature/admin/tax_ledger/presentation/screen/admin_tax_screen.dart';
import '../../feature/admin/user/presentation/screen/admin_user_screen.dart';
import '../../feature/admin/market/presentation/screen/market_info_screen.dart';
import '../../feature/shipper/presentation/screen/shipper_main_screen.dart';
import '../config/route_name.dart';
import '../../feature/splash/presentation/screen/splash_page.dart';
import '../../feature/login/presentation/screen/login_page.dart';
import '../../feature/forgot_password/presentation/screen/forgot_password_page.dart';
import '../../feature/auth/presentation/screen/partner_pending_screen.dart';
import '../../feature/signup/presentation/screen/signup_page.dart';
import '../../feature/buyer/main/presentation/screen/main_screen.dart';
import '../../feature/buyer/productdetail/presentation/screen/productdetail_screen.dart';
import '../../feature/buyer/menudetail/presentation/screen/menudetail_screen.dart';
import '../../feature/buyer/review/presentation/screen/review_page.dart';
import '../../feature/buyer/cart/presentation/screen/cart_page.dart';
import '../../feature/buyer/payment/presentation/screen/payment_page.dart';
import '../../feature/buyer/order/presentation/order_detail/screen/order_detail_page.dart';
import '../../feature/buyer/order/presentation/order/screen/order_page.dart';
import '../../feature/buyer/search/presentation/screen/search_screen.dart';
import '../../feature/buyer/ai_scanner/presentation/screen/ai_scanner_screen.dart';
import '../../feature/buyer/bep_ai/presentation/screen/bep_ai_screen.dart';
import '../../feature/buyer/product/presentation/screen/category_product_screen.dart';
import '../../feature/chat/presentation/screen/chat_hub_screen.dart';
import '../../feature/user/presentation/address/screen/address_book_screen.dart';
import '../../feature/user/presentation/edit_profile/screen/edit_profile_page.dart';
import '../../feature/user/presentation/screen/user_screen.dart';

/// Quản lý navigation và routing của ứng dụng
/// Sử dụng onGenerateRoute để tạo route động
class AppRouter {
  AppRouter._();

  /// Global navigator key to access navigator without context
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Generate route based on route settings
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case RouteName.splash:
        return _buildRoute(settings, const SplashPage());

      case RouteName.main:
        final args = settings.arguments as int?;
        return _buildRoute(settings, MainScreen(initialIndex: args ?? 0));

      case RouteName.home:
        return _buildRoute(settings, const MainScreen(initialIndex: 0));

      case RouteName.login:
        final initialEmail =
            settings.arguments is String ? settings.arguments as String : null;
        return _buildRoute(settings, LoginPage(initialEmail: initialEmail));

      case RouteName.forgotPassword:
        return _buildRoute(
          settings,
          ForgotPasswordPage(initialEmail: settings.arguments as String?),
        );

      case RouteName.partnerPending:
        return _buildRoute(settings, const PartnerPendingScreen());

      case RouteName.ingredient:
        return _buildRoute(settings, const MainScreen(initialIndex: 3));

      case RouteName.ingredientDetail:
        final args = settings.arguments as Map<String, dynamic>?;
        return _buildRoute(
          settings,
          IngredientDetailPage(
            maNguyenLieu: args?['maNguyenLieu'],
            ingredientName: args?['name'] ?? '',
            ingredientImage: args?['image'] ?? '',
            price: args?['price'] ?? '',
            unit: args?['unit'],
            shopName: args?['shopName'],
          ),
        );

      case RouteName.register:
        return _buildRoute(settings, const SignUpPage());

      case RouteName.productList:
        return _buildRoute(settings, const MainScreen(initialIndex: 1));

      case RouteName.productDetail:
        return _buildRoute(settings, const ProductDetailScreen());

      case RouteName.menuDetail:
        return _buildRoute(settings, const MenuDetailScreen());

      case RouteName.user:
        return _buildRoute(settings, const MainScreen(initialIndex: 4));

      case RouteName.reviews:
        return _buildRoute(settings, const ReviewPage());

      case RouteName.cart:
        return _buildRoute(settings, const CartPage());

      case RouteName.payment:
      case RouteName.checkout:
        return _buildRoute(settings, const PaymentPage());

      case RouteName.orderDetail:
        return _buildRoute(
          settings,
          OrderDetailPage(orderId: settings.arguments as String?),
        );

      case RouteName.orderList:
        return _buildRoute(settings, const OrderPage());

      case RouteName.search:
        return _buildRoute(settings, const SearchScreen());

      case RouteName.chat:
        final args = settings.arguments is Map<String, dynamic>
            ? settings.arguments as Map<String, dynamic>
            : null;
        return _buildRoute(settings, ChatHubScreen(initialArgs: args));

      case RouteName.buyerMarketMap:
        return _buildRoute(settings, const BuyerMarketMapScreen());

      case RouteName.adminDisputes:
        return _buildRoute(settings, const AdminDisputeScreen());

      case RouteName.aiScanner:
        return _buildRoute(settings, const AiScannerScreen());

      case RouteName.bepAi:
        return _buildRoute(
          settings,
          BepAiScreen(initialPrompt: settings.arguments as String?),
        );

      case RouteName.address:
        return _buildRoute(settings, const AddressBookScreen());

      case RouteName.categoryProducts:
        final args = settings.arguments as Map<String, String>?;
        return _buildRoute(
          settings,
          CategoryProductScreen(
            categoryId: args?['categoryId'] ?? '',
            categoryName: args?['categoryName'] ?? 'Danh mục',
          ),
        );

      case RouteName.categoryIngredients:
        final args = settings.arguments as Map<String, dynamic>?;
        return _buildRoute(
          settings,
          CategoryIngredientScreen(
            categoryId: args?['categoryId']?.toString() ?? '',
            categoryName: args?['categoryName']?.toString() ?? 'Danh mục',
          ),
        );

      case RouteName.allShops:
        return _buildRoute(settings, const AllShopsScreen());

      case RouteName.profile:
        return _buildRoute(settings, const UserScreen());

      case RouteName.editProfile:
        return _buildRoute(settings, const EditProfilePage());

      case RouteName.shop:
        final shopId = settings.arguments as String? ?? '';
        return _buildRoute(
          settings,
          BlocProvider(
            create: (_) => ShopCubit(),
            child: ShopPage(shopId: shopId),
          ),
        );

      // Seller Routes
      case RouteName.sellerMain:
      case RouteName.sellerHome:
        final initialIndex = settings.arguments as int? ?? 0;
        return _buildRoute(settings, SellerMainScreen(initialIndex: initialIndex));

      case RouteName.sellerAddIngredient:
        return _buildRoute(settings, const AddIngredientScreen());

      case RouteName.sellerUpdateIngredient:
        final ingredient = settings.arguments as SellerIngredient;
        return _buildRoute(settings, UpdateIngredientScreen(ingredient: ingredient));

      case RouteName.sellerUser:
        return _buildRoute(settings, const SellerUserScreen());

      case RouteName.sellerOrder:
        return _buildRoute(settings, const SellerOrderScreen());

      case RouteName.sellerRevenue:
        return _buildRoute(settings, const SellerRevenueScreen());

      // Admin Routes
      case RouteName.adminHome:
        final tabIndex = settings.arguments as int? ?? 0;
        return _buildRoute(settings, AdminMainScreen(initialIndex: tabIndex));

      case RouteName.adminMap:
        return _buildRoute(settings, const AdminMapScreen());

      case RouteName.adminUpdateStall:
        final store = settings.arguments as MapStoreInfo?;
        return _buildRoute(settings, UpdateStallScreen(store: store));

      case RouteName.adminSellerManagement:
        return _buildRoute(settings, const SellerManagementScreen());

      case RouteName.adminUser:
        return _buildRoute(settings, const AdminUserScreen());

      case RouteName.adminMarketInfo:
        return _buildRoute(settings, const MarketInfoScreen());

      case RouteName.adminTaxes:
        return _buildRoute(settings, const AdminTaxScreen());

      case RouteName.adminLedger:
        return _buildRoute(settings, const AdminLedgerScreen());

      case RouteName.adminApprovals:
        return _buildRoute(settings, const AccountApprovalScreen());

      // Shipper Routes
      case RouteName.shipperMain:
        final initialTab = settings.arguments as int? ?? 0;
        return _buildRoute(settings, ShipperMainScreen(initialTab: initialTab));

      default:
        return _buildRoute(settings, const _NotFoundScreen());
    }
  }

  static MaterialPageRoute _buildRoute(RouteSettings settings, Widget page) {
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }

  static Future<T?> navigateTo<T>(BuildContext context, String routeName, {Object? arguments}) {
    return Navigator.pushNamed<T>(context, routeName, arguments: arguments);
  }

  static Future<T?> navigateAndRemoveUntil<T>(BuildContext context, String routeName, {Object? arguments}) {
    return Navigator.pushNamedAndRemoveUntil<T>(context, routeName, (route) => false, arguments: arguments);
  }

  static Future<T?> navigateAndReplace<T>(BuildContext context, String routeName, {Object? arguments}) {
    return Navigator.pushReplacementNamed<T, void>(context, routeName, arguments: arguments);
  }

  static void goBack(BuildContext context, {Object? result}) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, result);
    }
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('404')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text('Không tìm thấy trang', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => AppRouter.goBack(context),
              icon: const Icon(Icons.home),
              label: const Text('Về trang chủ'),
            ),
          ],
        ),
      ),
    );
  }
}
