import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../approval/presentation/screen/account_approval_screen.dart';
import '../../../home/presentation/screen/admin_home_screen.dart';
import '../../../map/presentation/screen/admin_map_screen.dart';
import '../../../tax_ledger/presentation/screen/admin_ledger_screen.dart';

/// Màn hình chính 4 tab của Ban Quản lý Chợ đồng bộ Figma `081 • Chợ Hàn / Quản lý chợ`:
/// Tổng quan | Sơ đồ | Duyệt hồ sơ | Sổ chợ.
class AdminMainScreen extends StatefulWidget {
  final int initialIndex;

  const AdminMainScreen({super.key, this.initialIndex = 0});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  late int _currentIndex;
  late final Set<int> _activatedTabs;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _activatedTabs = {_currentIndex};
  }

  Widget _buildTab(int index) {
    if (!_activatedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    return switch (index) {
      0 => const AdminHomeScreen(),
      1 => const AdminMapScreen(),
      2 => const AccountApprovalScreen(),
      _ => const AdminLedgerScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: List.generate(4, _buildTab),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: context.cardBg,
        selectedItemColor: primary,
        unselectedItemColor: context.inkSecondary,
        selectedLabelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 11.5),
        onTap: (index) => setState(() {
          _currentIndex = index;
          _activatedTabs.add(index);
        }),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard_rounded),
            label: 'Tổng quan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            activeIcon: Icon(Icons.map_rounded),
            label: 'Sơ đồ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.group_outlined),
            activeIcon: Icon(Icons.group_rounded),
            label: 'Duyệt hồ sơ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu_book_outlined),
            activeIcon: Icon(Icons.menu_book_rounded),
            label: 'Sổ chợ',
          ),
        ],
      ),
    );
  }
}
