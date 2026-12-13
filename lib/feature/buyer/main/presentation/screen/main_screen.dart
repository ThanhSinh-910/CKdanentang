import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../buyer/home/presentation/screen/home_screen.dart';
import '../../../../buyer/product/presentation/screen/product_screen.dart';
import '../../../../buyer/ingredient/presentation/ingredient/screen/ingredient_screen.dart';
import '../../../../user/presentation/screen/user_screen.dart';
import '../../../../buyer/cart/presentation/screen/cart_page.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/realtime_notification_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/shared_bottom_navigation.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';

/// Main Screen với IndexedStack để giữ state của các trang
class MainScreen extends StatefulWidget {
  final int initialIndex;

  const MainScreen({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex;
  StreamSubscription<AppNotificationItem>? _notifSub;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _initRealtimeNotifications();
  }

  void _initRealtimeNotifications() {
    if (!isDependencyRegistered<RealtimeNotificationService>()) return;
    final service = getIt<RealtimeNotificationService>();
    service.startListeningForCurrentUser(role: 'nguoi_mua');

    _notifSub = service.onNotificationStream.listen((item) {
      if (!mounted) return;
      if (item.type == 'deal') return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primaryLight,
          duration: const Duration(seconds: 3),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(item.body, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  // Danh sách các trang
  final List<Widget> _pages = const [
    HomeScreen(),
    ProductScreen(),
    CartPage(), // Trang giỏ hàng
    IngredientScreen(),
    UserScreen(),
  ];

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
    if (index == 2) {
      refreshCartBadge();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: SharedBottomNavigation(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
      ),
    );
  }
}
