import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../widgets/market_showcase_strip.dart';
import '../../../payment/presentation/widgets/address_book_sheet.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/services/geocoding_service.dart';
import '../../../../../core/services/home_state_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/home/chat_message_widget.dart';
import '../../../../../core/widgets/home/home_search_bar.dart';
import '../../../../../core/widgets/home/typing_indicator.dart';
import '../../../../../core/widgets/notification_bell_button.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: HomeStateService.getOrCreateHomeCubit(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleAddFlashSale(BuildContext context, dynamic item) async {
    final ok = await context.read<HomeCubit>().addFlashSaleToCart(item);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.primaryLight : Colors.red,
        content: Text(
          ok
              ? 'Đã thêm ${item.name} (-${item.discountPercent}%) vào giỏ hàng'
              : 'Không thể thêm vào giỏ hàng, vui lòng thử lại',
        ),
      ),
    );
  }

  Future<void> _handleAddMealCombo(BuildContext context, dynamic combo) async {
    final added = await context.read<HomeCubit>().addMealComboToCart(combo);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: added > 0 ? AppColors.primaryLight : Colors.red,
        content: Text(
          added > 0
              ? 'Đã bỏ $added nguyên liệu của "${combo.title}" vào giỏ hàng'
              : 'Không thể thêm mâm cơm vào giỏ hàng, vui lòng thử lại',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? cs.surface : AppColors.mintSurface,
      body: BlocConsumer<HomeCubit, HomeState>(
        listenWhen: (prev, curr) =>
            prev.chatMessages.length != curr.chatMessages.length ||
            prev.isTyping != curr.isTyping,
        listener: (context, state) => _scrollToBottom(),
        builder: (context, state) {
          return SafeArea(
            child: Column(
              children: [
                _buildHeroHeader(context, state),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Column(
                      children: [
                        _buildGrabServiceShortcuts(context),
                        const SizedBox(height: 8),
                        MarketShowcaseStrip(
                          flashSales: state.flashSales,
                          budgetCombos: state.budgetCombos,
                          favoriteStalls: state.favoriteStalls,
                          recentItems: state.recentItems,
                          addingSaleId: state.addingSaleId,
                          addingComboId: state.addingComboId,
                          onAddFlashSale: (item) =>
                              _handleAddFlashSale(context, item),
                          onAddMealCombo: (combo) =>
                              _handleAddMealCombo(context, combo),
                          onAskAiAboutCombo: (combo) {
                            context.read<HomeCubit>().sendMessage(combo.aiPrompt);
                            _scrollToBottom();
                          },
                          onAddRecentItem: (item) async {
                            final ok = await context
                                .read<HomeCubit>()
                                .addRecentItemToCart(item);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                backgroundColor:
                                    ok ? AppColors.primaryLight : Colors.red,
                                content: Text(
                                  ok
                                      ? 'Đã mua lại ${item.name}'
                                      : 'Không thể thêm ${item.name} vào giỏ',
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Expanded(child: _buildAiChatBox(context, state)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroHeader(BuildContext context, HomeState state) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryVariantLight,
            AppColors.primaryLight,
            AppColors.secondaryLight,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DNGO Xin chào!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    _buildLocationSubtitle(context),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () =>
                      Navigator.pushNamed(context, RouteName.buyerMarketMap),
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.document_scanner_rounded,
                          size: 16,
                          color: AppColors.primaryLight,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Quét AI',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const NotificationBellButton(
                iconColor: AppColors.primaryLight,
                backgroundColor: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Thanh tìm kiếm toàn cục kiểu GrabMart
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            elevation: 1,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            child: InkWell(
              onTap: () => Navigator.pushNamed(context, RouteName.search),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.primaryLight,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tìm thịt tươi, rau củ, món ngon, sạp chợ...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () =>
                          Navigator.pushNamed(context, RouteName.aiScanner),
                      borderRadius: BorderRadius.circular(8),
                      child: const Icon(
                        Icons.camera_alt_outlined,
                        size: 17,
                        color: AppColors.forestInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGrabServiceShortcuts(BuildContext context) {
    final shortcuts = <({
      String label,
      IconData icon,
      Color color,
      Color bg,
      String route,
    })>[
      (
        label: 'Đi chợ',
        icon: Icons.eco_rounded,
        color: AppColors.primaryLight,
        bg: AppColors.mintSurface,
        route: RouteName.ingredient,
      ),
      (
        label: 'Món ngon',
        icon: Icons.restaurant_rounded,
        color: AppColors.accentOrange,
        bg: AppColors.accentOrangeSoft,
        route: RouteName.productList,
      ),
      (
        label: 'Gian hàng',
        icon: Icons.storefront_rounded,
        color: const Color(0xFF0284C7),
        bg: const Color(0xFFE0F2FE),
        route: RouteName.allShops,
      ),
      (
        label: 'Sơ đồ chợ',
        icon: Icons.map_rounded,
        color: const Color(0xFF7C3AED),
        bg: const Color(0xFFF3E8FF),
        route: RouteName.buyerMarketMap,
      ),
      (
        label: 'Đơn hàng',
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFFD97706),
        bg: const Color(0xFFFEF3C7),
        route: RouteName.orderList,
      ),
      (
        label: 'Tin nhắn',
        icon: Icons.chat_bubble_rounded,
        color: const Color(0xFFE11D48),
        bg: const Color(0xFFFFE4E6),
        route: RouteName.chat,
      ),
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shortcuts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final item = shortcuts[i];
          return InkWell(
            onTap: () => Navigator.pushNamed(context, item.route),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.mintBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: item.bg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(item.icon, size: 14, color: item.color),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    item.label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.forestInk,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLocationSubtitle(BuildContext context) {
    Widget buildRow(SavedAddress? active) {
      final marketName = active != null
          ? (kMarketCoordinates[active.marketId]?.name ?? 'Chợ gần nhất')
          : 'Chợ Bến Thành';
      final labelText = active != null
          ? '${active.label}: ${active.address} • $marketName'
          : '$marketName • Chọn vị trí giao hàng';

      return InkWell(
        onTap: () => showAddressBookSheet(context),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 14,
                color: Color(0xFFD1FAE5),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  labelText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.95),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: Color(0xFFD1FAE5),
              ),
            ],
          ),
        ),
      );
    }

    if (!isDependencyRegistered<AddressBookService>()) {
      return buildRow(null);
    }

    return ValueListenableBuilder<SavedAddress?>(
      valueListenable: getIt<AddressBookService>().activeAddressNotifier,
      builder: (context, active, _) => buildRow(active),
    );
  }

  Widget _buildAiChatBox(BuildContext context, HomeState state) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? cs.outlineVariant : AppColors.mintBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isDark ? cs.primaryContainer : AppColors.mintSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Trợ lý AI Đầu Bếp & Gợi ý đi chợ',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark ? cs.outlineVariant : AppColors.mintSurface,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ListView.builder(
                controller: _scrollController,
                itemCount: state.chatMessages.length + (state.isTyping ? 1 : 0),
                itemBuilder: (context, index) {
                  if (state.isTyping && index == state.chatMessages.length) {
                    return const TypingIndicator();
                  }
                  return ChatMessageWidget(
                    message: state.chatMessages[index],
                    onOptionTap: (option) =>
                        context.read<HomeCubit>().selectOption(option),
                    onRetryTap: (failedText) =>
                        context.read<HomeCubit>().retryLastMessage(failedText),
                    onMenuSelected: (menuText) {
                      context.read<HomeCubit>().sendMessage(menuText);
                      _scrollToBottom();
                    },
                  );
                },
              ),
            ),
          ),
          if (state.chatMessages.length <= 1)
            SizedBox(
              height: 30,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final prompt in const [
                    'Bữa tối 150k cho 4 người',
                    'Thực đơn giảm cân 2 người',
                    'Món ăn chay thanh đạm',
                    'Nấu lẩu cuối tuần 200k',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(
                          prompt,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.forestInk,
                          ),
                        ),
                        backgroundColor: AppColors.mintSurface,
                        side: const BorderSide(color: AppColors.mintBorder),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          context.read<HomeCubit>().sendMessage(prompt);
                          _scrollToBottom();
                        },
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: HomeSearchBar(
              controller: _searchController,
              onChanged: (value) =>
                  context.read<HomeCubit>().updateSearchQuery(value),
              onSubmitted: () {
                context.read<HomeCubit>().performSearch();
                _searchController.clear();
              },
              onSendPressed: () {
                if (_searchController.text.isNotEmpty) {
                  context.read<HomeCubit>().performSearch();
                  _searchController.clear();
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
