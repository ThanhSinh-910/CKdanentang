import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../widgets/market_picker_sheet.dart';
import '../widgets/market_showcase_strip.dart';
import '../../../bep_ai/presentation/screen/bep_ai_screen.dart';
import '../../../home/domain/entities/market_deal_entity.dart';
import '../../../payment/presentation/widgets/address_book_sheet.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/services/home_state_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../../../../../core/widgets/home/chat_message_widget.dart';
import '../../../../../core/widgets/home/home_search_bar.dart';
import '../../../../../core/widgets/home/typing_indicator.dart';
import '../../../../../core/widgets/notification_bell_button.dart';
import '../../../../../core/widgets/theme_mode_selector.dart';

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

  static const _todayItems = [
    (
      id: 'NL01',
      stallId: 'GH01',
      stallName: 'Gia cầm cô Lan',
      name: 'Đùi gà tươi',
      unit: 'Vỉ 500 g',
      price: 48000.0,
      image: 'assets/img/ingredient_product_1.png',
    ),
    (
      id: 'NL02',
      stallId: 'GH01',
      stallName: 'Gia cầm cô Lan',
      name: 'Trứng gà ta',
      unit: 'Hộp 10 quả',
      price: 32000.0,
      image: 'assets/img/ingredient_product_2-46bf93.png',
    ),
    (
      id: 'NL03',
      stallId: 'GH02',
      stallName: 'Thịt tươi chú Tư',
      name: 'Ba rọi rút sườn',
      unit: 'Khay 500 g',
      price: 75000.0,
      image: 'assets/img/cart_product_1.png',
    ),
    (
      id: 'NL06',
      stallId: 'GH03',
      stallName: 'Hải sản Cửa Đại',
      name: 'Cá lóc đồng tươi',
      unit: 'Con ~800 g',
      price: 82000.0,
      image: 'assets/img/seller_ingredient_fish1.png',
    ),
  ];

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

  void _openBepAi(BuildContext context, {String? initialPrompt}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: RouteName.bepAi),
        builder: (_) => BepAiScreen(initialPrompt: initialPrompt),
      ),
    );
  }

  Future<void> _handleAddTodayItem(
    BuildContext context,
    dynamic item,
  ) async {
    final cubit = context.read<HomeCubit>();
    final ok = await cubit.addRecentItemToCart(
      MealComboIngredient(
        ingredientId: item.id as String,
        stallId: item.stallId as String,
        stallName: item.stallName as String,
        name: item.name as String,
        imageUrl: item.image as String,
        price: item.price as double,
        quantity: 1,
        unit: item.unit as String,
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.primaryLight : Colors.red,
        content: Text(
          ok
              ? 'Đã thêm ${item.name} vào giỏ hàng'
              : 'Không thể thêm vào giỏ hàng lúc này',
        ),
      ),
    );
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
    super.build(context);
    return Scaffold(
      backgroundColor: AppColors.forestDeep,
      body: BlocConsumer<HomeCubit, HomeState>(
        listenWhen: (prev, curr) =>
            prev.chatMessages.length != curr.chatMessages.length ||
            (prev.chatMessages.isNotEmpty
                    ? prev.chatMessages.last.message.length
                    : 0) !=
                (curr.chatMessages.isNotEmpty
                    ? curr.chatMessages.last.message.length
                    : 0) ||
            prev.isTyping != curr.isTyping,
        listener: (context, state) => _scrollToBottom(),
        builder: (context, state) {
          return SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeroHeader(context, state),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.canvasBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildFigmaShortcuts(context),
                          const SizedBox(height: 16),
                          _buildBepAiHeroBanner(context),
                          const SizedBox(height: 18),
                          _buildTodayMarketSection(context),
                          const SizedBox(height: 14),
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
                          const SizedBox(height: 12),
                          _buildAiChatBox(context, state),
                        ],
                      ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.forestDeep, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<MarketOption>(
                  valueListenable: MarketSessionController.activeMarket,
                  builder: (context, market, _) {
                    return InkWell(
                      onTap: () => MarketSessionController.showPicker(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${market.district.split(',').last.trim()} • Chợ đang chọn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  market.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              _HeaderCircleBtn(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'Tin nhắn',
                onTap: () => Navigator.pushNamed(context, RouteName.chat),
              ),
              const SizedBox(width: 6),
              const NotificationBellButton(
                iconColor: Colors.white,
                backgroundColor: Color(0xFF1F6652),
              ),
              const SizedBox(width: 4),
              const ThemeModeActionButton(iconColor: Colors.white),
            ],
          ),
          const SizedBox(height: 6),
          _buildLocationSubtitle(context),
          const SizedBox(height: 12),
          Material(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              onTap: () => Navigator.pushNamed(context, RouteName.search),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: context.inkSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tìm nguyên liệu, món ăn, gian hàng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: context.inkSecondary,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
                      borderRadius: BorderRadius.circular(10),
                      child: Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 19,
                        color: context.colorScheme.primary,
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

  Widget _buildLocationSubtitle(BuildContext context) {
    Widget buildRow(SavedAddress? active) {
      final labelText = active != null
          ? 'Giao tới ${active.label}: ${active.address}'
          : 'Chọn địa chỉ giao hàng & ghim vị trí';

      return InkWell(
        onTap: () => showAddressBookSheet(context),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 14,
                color: Color(0xFFC9F68F),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  labelText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w500,
                  ),
                ),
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

  Widget _buildFigmaShortcuts(BuildContext context) {
    final shortcuts = [
      (
        label: 'Đi chợ',
        icon: Icons.eco_rounded,
        bg: const Color(0xFFDCF6EA),
        fg: AppColors.primaryLight,
        onTap: () => Navigator.pushNamed(context, RouteName.ingredient),
      ),
      (
        label: 'Bếp AI',
        icon: Icons.restaurant_rounded,
        bg: const Color(0xFFFFF0DA),
        fg: const Color(0xFFAE450D),
        onTap: () => _openBepAi(context),
      ),
      (
        label: 'Quét AI',
        icon: Icons.qr_code_scanner_rounded,
        bg: const Color(0xFFE0F2FE),
        fg: const Color(0xFF0284C7),
        onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
      ),
      (
        label: 'Đơn hàng',
        icon: Icons.receipt_long_rounded,
        bg: const Color(0xFFF3E8FF),
        fg: const Color(0xFF7C3AED),
        onTap: () => Navigator.pushNamed(context, RouteName.orderList),
      ),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: shortcuts.map((s) {
        return Expanded(
          child: InkWell(
            onTap: s.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.isDarkMode
                        ? s.fg.withValues(alpha: 0.22)
                        : s.bg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(s.icon, color: s.fg, size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  s.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBepAiHeroBanner(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.forestDeep,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BẾP AI',
                    style: TextStyle(
                      color: Color(0xFFC9F68F),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Bún bò Huế',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '4 người  •  60 phút',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _openBepAi(
                      context,
                      initialPrompt:
                          'Cách nấu Bún bò Huế cho 4 người kèm giỏ nguyên liệu',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFC9F68F),
                      foregroundColor: AppColors.forestDeep,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Xem món',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: SizedBox(
              height: 152,
              child: Image.asset(
                'assets/img/product_bun_bo_hue.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.ramen_dining_rounded,
                  color: Color(0xFFC9F68F),
                  size: 56,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayMarketSection(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Đi chợ hôm nay',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.inkPrimary,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, RouteName.ingredient),
              child: Text(
                'Xem tất cả',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _todayItems.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.80,
          ),
          itemBuilder: (ctx, i) {
            final item = _todayItems[i];
            return InkWell(
              onTap: () => Navigator.pushNamed(
                context,
                RouteName.ingredientDetail,
                arguments: {
                  'maNguyenLieu': item.id,
                  'name': item.name,
                  'image': item.image,
                  'price': item.price.round().toString(),
                  'unit': item.unit,
                  'shopName': item.stallName,
                },
              ),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.subtleBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          color: context.subtleCardBg,
                          child: Image.asset(
                            item.image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.shopping_bag_outlined,
                              color: primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: context.inkPrimary,
                      ),
                    ),
                    Text(
                      item.unit,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          PriceFormatter.formatPrice(item.price),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                        InkWell(
                          onTap: () => _handleAddTodayItem(context, item),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAiChatBox(BuildContext context, HomeState state) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: context.mintPillBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 17,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Trợ lý Bếp AI • Hỏi công thức & Giỏ chợ',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: context.inkPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _openBepAi(context),
                  child: const Text('Mở lớn'),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.subtleBorder),
          SizedBox(
            height: 220,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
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
                    onOfflineFallbackTap: (failedText) => context
                        .read<HomeCubit>()
                        .retryLastMessageOffline(failedText),
                    onOpenAiSettingsTap: () => showAiSettingsDialog(context),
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
              height: 32,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final prompt in const [
                    'Bữa tối 150k cho 4 người',
                    'Thực đơn eat clean 2 người',
                    'Món chay thanh đạm',
                    'Cách nấu Bún bò Huế',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(
                          prompt,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: cs.primary,
                          ),
                        ),
                        backgroundColor: context.mintPillBg,
                        side: BorderSide(color: context.subtleBorder),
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
                final text = _searchController.text.trim();
                if (text.isEmpty) return;
                context.read<HomeCubit>().sendMessage(text);
                _searchController.clear();
                _scrollToBottom();
              },
              onSendPressed: () {
                final text = _searchController.text.trim();
                if (text.isEmpty) return;
                context.read<HomeCubit>().sendMessage(text);
                _searchController.clear();
                _scrollToBottom();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderCircleBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.16),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 19, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
