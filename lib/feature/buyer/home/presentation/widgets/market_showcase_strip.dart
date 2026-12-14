import 'package:flutter/material.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/services/favorite_stall_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/dngo_image.dart';
import '../../domain/entities/market_deal_entity.dart';

/// Dải hiển thị Flash Sale cuối chợ, Mâm cơm theo ngân sách 1 chạm & Sạp ruột
/// thiết kế theo phong cách Vibrant & Block-based (`ui-ux-pro-max`).
class MarketShowcaseStrip extends StatefulWidget {
  final List<FlashSaleItem> flashSales;
  final List<BudgetMealCombo> budgetCombos;
  final List<FavoriteStallItem> favoriteStalls;
  final List<MealComboIngredient> recentItems;
  final String? addingSaleId;
  final String? addingComboId;
  final ValueChanged<FlashSaleItem> onAddFlashSale;
  final ValueChanged<BudgetMealCombo> onAddMealCombo;
  final ValueChanged<BudgetMealCombo> onAskAiAboutCombo;
  final ValueChanged<FavoriteStallItem>? onOpenFavoriteStall;
  final ValueChanged<MealComboIngredient>? onAddRecentItem;

  const MarketShowcaseStrip({
    super.key,
    required this.flashSales,
    required this.budgetCombos,
    required this.onAddFlashSale,
    required this.onAddMealCombo,
    required this.onAskAiAboutCombo,
    this.favoriteStalls = const [],
    this.recentItems = const [],
    this.onOpenFavoriteStall,
    this.onAddRecentItem,
    this.addingSaleId,
    this.addingComboId,
  });

  @override
  State<MarketShowcaseStrip> createState() => _MarketShowcaseStripState();
}

class _MarketShowcaseStripState extends State<MarketShowcaseStrip> {
  int _selectedTab = 0; // 0: Flash Sale, 1: Mâm cơm 1 chạm
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    if (widget.flashSales.isEmpty && widget.budgetCombos.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.subtleBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDarkMode ? 0.22 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _SegmentTabButton(
                          label: 'Flash Sale cuối chợ',
                          icon: Icons.bolt_rounded,
                          isSelected: _selectedTab == 0,
                          activeColor: AppColors.accentOrange,
                          onTap: () => setState(() {
                            _selectedTab = 0;
                            _isExpanded = true;
                          }),
                        ),
                        const SizedBox(width: 6),
                        _SegmentTabButton(
                          label: 'Mâm cơm 1 chạm',
                          icon: Icons.restaurant_menu_rounded,
                          isSelected: _selectedTab == 1,
                          activeColor: AppColors.primaryLight,
                          onTap: () => setState(() {
                            _selectedTab = 1;
                            _isExpanded = true;
                          }),
                        ),
                        const SizedBox(width: 6),
                        _SegmentTabButton(
                          label: 'Sạp ruột',
                          icon: Icons.favorite_rounded,
                          isSelected: _selectedTab == 2,
                          activeColor: const Color(0xFFE11D48),
                          onTap: () => setState(() {
                            _selectedTab = 2;
                            _isExpanded = true;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _openAllSheet(context),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryLight,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(40, 36),
                  ),
                  child: const Text(
                    'Tất cả',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: context.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isExpanded)
            SizedBox(
              height: 126,
              child: _selectedTab == 0
                  ? ListView.separated(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.flashSales.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final item = widget.flashSales[index];
                        return _FlashSaleMiniCard(
                          item: item,
                          isAdding: widget.addingSaleId == item.ingredientId,
                          onAdd: () => widget.onAddFlashSale(item),
                        );
                      },
                    )
                  : _selectedTab == 1
                      ? ListView.separated(
                          padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                          scrollDirection: Axis.horizontal,
                          itemCount: widget.budgetCombos.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final combo = widget.budgetCombos[index];
                            return _BudgetComboMiniCard(
                              combo: combo,
                              isAdding: widget.addingComboId == combo.id,
                              onAddCombo: () => widget.onAddMealCombo(combo),
                              onAskAi: () => widget.onAskAiAboutCombo(combo),
                            );
                          },
                        )
                      : _buildFavoritesAndRecentStrip(context),
            ),
        ],
      ),
    );
  }

  Widget _buildFavoritesAndRecentStrip(BuildContext context) {
    if (widget.favoriteStalls.isEmpty && widget.recentItems.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.storefront_outlined, color: context.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Thả tim gian hàng quen hoặc đặt đơn đầu tiên để hiện Sạp ruột & món hay mua tại đây!',
                style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () =>
                  Navigator.pushNamed(context, RouteName.buyerMarketMap),
              child: const Text('Xem sơ đồ chợ'),
            ),
          ],
        ),
      );
    }

    final totalCount =
        widget.favoriteStalls.length + widget.recentItems.length;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
      scrollDirection: Axis.horizontal,
      itemCount: totalCount,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        if (index < widget.favoriteStalls.length) {
          final stall = widget.favoriteStalls[index];
          return InkWell(
            onTap: () {
              if (widget.onOpenFavoriteStall != null) {
                widget.onOpenFavoriteStall!(stall);
              } else {
                Navigator.pushNamed(context, RouteName.shop,
                    arguments: stall.stallId);
              }
            },
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 175,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.isDarkMode
                    ? const Color(0xFF331820)
                    : const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.isDarkMode
                      ? const Color(0xFF6B2336)
                      : const Color(0xFFFECDD3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite, size: 15, color: Color(0xFFE11D48)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          stall.stallName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.isDarkMode
                                ? const Color(0xFFFDA4AF)
                                : const Color(0xFF881337),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    stall.viTri.isNotEmpty ? stall.viTri : 'Sạp ruột của bạn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: context.inkSecondary),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        stall.isOpen ? 'Đang mở' : 'Tạm nghỉ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: stall.isOpen
                              ? AppColors.primaryLight
                              : Colors.redAccent,
                        ),
                      ),
                      const Text(
                        'Ghé sạp →',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFE11D48),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }

        final recent = widget.recentItems[index - widget.favoriteStalls.length];
        return Container(
          width: 175,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.mintPillBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                recent.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: context.inkPrimary,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    PriceFormatter.formatPrice(recent.price),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryLight,
                    ),
                  ),
                  InkWell(
                    onTap: () => widget.onAddRecentItem?.call(recent),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '+ Mua lại',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _openAllSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.subtleBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _selectedTab == 0
                          ? 'Flash Sale cuối chợ hôm nay'
                          : 'Gợi ý Mâm cơm theo ngân sách',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedTab == 0
                          ? 'Hàng tươi trong ngày giảm giá trước giờ đóng sạp'
                          : 'Bấm 1 chạm để thêm đủ nguyên liệu vào giỏ hàng',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _selectedTab == 0
                          ? ListView.separated(
                              controller: scrollController,
                              itemCount: widget.flashSales.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = widget.flashSales[index];
                                return _FlashSaleSheetCard(
                                  item: item,
                                  onAdd: () {
                                    Navigator.pop(sheetCtx);
                                    widget.onAddFlashSale(item);
                                  },
                                );
                              },
                            )
                          : ListView.separated(
                              controller: scrollController,
                              itemCount: widget.budgetCombos.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final combo = widget.budgetCombos[index];
                                return _BudgetComboSheetCard(
                                  combo: combo,
                                  onAddCombo: () {
                                    Navigator.pop(sheetCtx);
                                    widget.onAddMealCombo(combo);
                                  },
                                  onAskAi: () {
                                    Navigator.pop(sheetCtx);
                                    widget.onAskAiAboutCombo(combo);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _SegmentTabButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : context.subtleCardBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : context.inkSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : context.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlashSaleMiniCard extends StatelessWidget {
  final FlashSaleItem item;
  final bool isAdding;
  final VoidCallback onAdd;

  const _FlashSaleMiniCard({
    required this.item,
    required this.isAdding,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 224,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.amberPillBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.accentOrange.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              DngoImage(
                imagePath: item.imageUrl,
                width: 70,
                height: 92,
                borderRadius: BorderRadius.circular(10),
              ),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentOrange,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '-${item.discountPercent}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Còn ${item.remainingStock} ${item.unit}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: context.inkSecondary,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            PriceFormatter.formatPrice(item.salePrice),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentOrange,
                            ),
                          ),
                          Text(
                            PriceFormatter.formatPrice(item.originalPrice),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF94A3B8),
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: isAdding ? null : onAdd,
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: isAdding
                              ? const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.add_shopping_cart_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetComboMiniCard extends StatelessWidget {
  final BudgetMealCombo combo;
  final bool isAdding;
  final VoidCallback onAddCombo;
  final VoidCallback onAskAi;

  const _BudgetComboMiniCard({
    required this.combo,
    required this.isAdding,
    required this.onAddCombo,
    required this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.mintPillBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  combo.budgetLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  combo.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            combo.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: context.inkSecondary,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: ElevatedButton.icon(
                    onPressed: isAdding ? null : onAddCombo,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryLight,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    icon: isAdding
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.shopping_bag_outlined, size: 14),
                    label: Text(
                      'Bỏ cả mâm (${combo.ingredients.length})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 32,
                child: OutlinedButton(
                  onPressed: onAskAi,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryLight,
                    side: const BorderSide(color: AppColors.primaryLight),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text(
                    'Cách nấu',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FlashSaleSheetCard extends StatelessWidget {
  final FlashSaleItem item;
  final VoidCallback onAdd;

  const _FlashSaleSheetCard({
    required this.item,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.amberPillBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.accentOrange.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          DngoImage(
            imagePath: item.imageUrl,
            width: 64,
            height: 64,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.stallName} • Còn ${item.remainingStock} ${item.unit}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.inkSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      PriceFormatter.formatPrice(item.salePrice),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentOrange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      PriceFormatter.formatPrice(item.originalPrice),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onAdd,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }
}

class _BudgetComboSheetCard extends StatelessWidget {
  final BudgetMealCombo combo;
  final VoidCallback onAddCombo;
  final VoidCallback onAskAi;

  const _BudgetComboSheetCard({
    required this.combo,
    required this.onAddCombo,
    required this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.mintPillBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  combo.title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  PriceFormatter.formatPrice(combo.totalPrice),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${combo.budgetLabel} • ${combo.subtitle}',
            style: TextStyle(
              fontSize: 12.5,
              color: context.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: combo.ingredients
                .map(
                  (ing) => Chip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    backgroundColor: context.cardBg,
                    side: BorderSide(color: context.subtleBorder),
                    label: Text(
                      '${ing.name} (${PriceFormatter.formatPrice(ing.price)})',
                      style: TextStyle(fontSize: 11.5, color: context.inkPrimary),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onAddCombo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                  label: const Text('Bỏ cả mâm vào giỏ'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onAskAi,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryLight,
                  side: const BorderSide(color: AppColors.primaryLight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: const Text('Hỏi AI'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
