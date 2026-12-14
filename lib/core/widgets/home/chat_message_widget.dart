import 'package:flutter/material.dart';
import '../../../feature/buyer/cart/domain/usecases/cart_usecases.dart';
import '../../../feature/buyer/home/presentation/cubit/home_state.dart';
import '../cart_badge_icon.dart';
import '../../dependency/injection.dart';
import 'chat_option_widget.dart';
import 'mon_an_suggestion_card.dart';
import 'nguyen_lieu_suggestion_card.dart';
import 'menu_selection_card.dart';
import 'menu_detail_card.dart';
import '../../router/app_router.dart';
import '../../config/route_name.dart';
import '../../models/chat_ai_model.dart' as chat_model;
import '../../services/cart_api_service.dart';

/// Widget hiển thị một tin nhắn trong chat
class ChatMessageWidget extends StatelessWidget {
  final ChatMessage message;
  final Function(ChatOption) onOptionTap;
  final Function(String)? onMenuSelected;
  final Function(String)? onRetryTap;

  const ChatMessageWidget({
    super.key,
    required this.message,
    required this.onOptionTap,
    this.onMenuSelected,
    this.onRetryTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: message.isBot ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (message.isBot) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/img/logo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: message.isBot ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: message.isError
                        ? (isDark ? const Color(0xFF450A0A) : Colors.red.shade50)
                        : (message.isBot
                            ? cs.surfaceContainerLowest
                            : const Color(0x4D008EDB)),
                    borderRadius: message.isBot
                        ? const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomRight: Radius.circular(20))
                        : const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomLeft: Radius.circular(20)),
                    border: message.isBot
                        ? Border.all(
                            color: message.isError
                                ? Colors.red.shade300
                                : cs.outlineVariant,
                            width: 1,
                          )
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRichMarkdownText(
                        message.message,
                        TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 17,
                          fontWeight: FontWeight.w300,
                          height: 1.33,
                          color: message.isError
                              ? (isDark ? Colors.red.shade200 : Colors.red.shade900)
                              : cs.onSurface,
                        ),
                      ),
                      if (message.isError &&
                          message.retryMessage != null &&
                          onRetryTap != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: TextButton.icon(
                            onPressed: () => onRetryTap!(message.retryMessage!),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Thử lại'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              minimumSize: const Size(0, 28),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (message.options != null && message.options!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: message.options!.map((option) => ChatOptionWidget(option: option, onTap: () => onOptionTap(option))).toList(),
                    ),
                  ),
                if (message.monAnSuggestions != null && message.monAnSuggestions!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      height: 140,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: message.monAnSuggestions!.length,
                        itemBuilder: (context, index) {
                          final monAn = message.monAnSuggestions![index];
                          return MonAnSuggestionCard(monAn: monAn, onTap: () => AppRouter.navigateTo(context, RouteName.productDetail, arguments: monAn.maMonAn));
                        },
                      ),
                    ),
                  ),
                if (message.nguyenLieuSuggestions != null && message.nguyenLieuSuggestions!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      height: 282,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: message.nguyenLieuSuggestions!.length,
                        itemBuilder: (context, index) {
                          final nguyenLieu = message.nguyenLieuSuggestions![index];
                          final chatModelNguyenLieu = chat_model.NguyenLieuSuggestion(
                            maNguyenLieu: nguyenLieu.maNguyenLieu,
                            tenNguyenLieu: nguyenLieu.tenNguyenLieu,
                            donVi: nguyenLieu.donVi,
                            dinhLuong: nguyenLieu.dinhLuong,
                            hinhAnh: nguyenLieu.hinhAnh,
                            gianHangSuggest: nguyenLieu.gianHangSuggest != null
                                ? chat_model.GianHangSuggest(
                                    maGianHang: nguyenLieu.gianHangSuggest!.maGianHang,
                                    tenGianHang: nguyenLieu.gianHangSuggest!.tenGianHang,
                                    viTri: nguyenLieu.gianHangSuggest!.viTri,
                                    gia: nguyenLieu.gianHangSuggest!.gia,
                                    donViBan: nguyenLieu.gianHangSuggest!.donViBan,
                                    soLuong: nguyenLieu.gianHangSuggest!.soLuong,
                                  )
                                : null,
                            actions: chat_model.NguyenLieuActions(
                              canViewDetail: true,
                              canAddToCart: nguyenLieu.canAddToCart,
                              detailEndpoint: '/api/buyer/nguyen-lieu/${nguyenLieu.maNguyenLieu}',
                              addToCartEndpoint: nguyenLieu.canAddToCart ? '/api/cart' : null,
                            ),
                          );
                          return NguyenLieuSuggestionCard(
                            nguyenLieu: chatModelNguyenLieu,
                              onTap: () => AppRouter.navigateTo(context, RouteName.ingredientDetail, arguments: {
                                'maNguyenLieu': nguyenLieu.maNguyenLieu,
                                'name': nguyenLieu.tenNguyenLieu,
                                'image': nguyenLieu.hinhAnh ?? '',
                                'price': nguyenLieu.gianHangSuggest?.gia ?? '',
                                'unit': nguyenLieu.gianHangSuggest?.donViBan,
                                'shopName': nguyenLieu.gianHangSuggest?.tenGianHang,
                              }),
                              onAddToCart: nguyenLieu.canAddToCart && nguyenLieu.gianHangSuggest != null
                                  ? () async {
                                      try {
                                        final shop = nguyenLieu.gianHangSuggest!;
                                        if (isDependencyRegistered<AddToCartUseCase>()) {
                                          await getIt<AddToCartUseCase>()(
                                            AddToCartParams(
                                              ingredientId: nguyenLieu.maNguyenLieu,
                                              stallId: shop.maGianHang,
                                              quantity: 1.0,
                                              stallName: shop.tenGianHang,
                                              ingredientName: nguyenLieu.tenNguyenLieu,
                                              imageUrl: nguyenLieu.hinhAnh ?? '',
                                              price: double.tryParse(shop.gia) ?? 0,
                                            ),
                                          );
                                        } else {
                                          final cartApi = isDependencyRegistered<CartApiService>()
                                              ? getIt<CartApiService>()
                                              : CartApiService();
                                          await cartApi.addToCart(
                                            maNguyenLieu: nguyenLieu.maNguyenLieu,
                                            maGianHang: shop.maGianHang,
                                            soLuong: 1.0,
                                          );
                                        }
                                        refreshCartBadge();
                                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thêm vào giỏ hàng'), duration: Duration(seconds: 2)));
                                      } catch (e) {
                                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: ${e.toString()}'), duration: const Duration(seconds: 2)));
                                      }
                                    }
                                  : null,
                          );
                        },
                      ),
                    ),
                  ),
                // Menu selection cards
                if (message.menus != null && message.menus!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 320,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: message.menus!.length,
                            itemBuilder: (context, index) {
                              final menu = message.menus![index];
                              return MenuSelectionCard(
                                menu: menu,
                                onTap: () {
                                  if (onMenuSelected != null) {
                                    onMenuSelected!('Menu ${menu.menuId}');
                                  }
                                },
                              );
                            },
                          ),
                        ),
                        if (message.hint != null && message.hint!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              message.hint!,
                              style: TextStyle(
                                fontSize: 13,
                                color: const Color.fromARGB(255, 255, 255, 255),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                // Menu detail cards (after selection) - scroll ngang
                if (message.selectedMenu != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 580,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: message.selectedMenu!.monAn.length,
                            itemBuilder: (context, index) {
                              final monAn = message.selectedMenu!.monAn[index];
                              return MenuDetailCard(monAn: monAn);
                            },
                          ),
                        ),
                        if (message.hint != null && message.hint!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              message.hint!,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRichMarkdownText(String text, TextStyle baseStyle) {
    final regex = RegExp(r'\*\*(.+?)\*\*');
    final matches = regex.allMatches(text);
    if (matches.isEmpty) {
      return Text(text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    var lastIndex = 0;
    for (final match in matches) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(text: text.substring(lastIndex, match.start)));
      }
      spans.add(TextSpan(
        text: match.group(1),
        style: baseStyle.copyWith(fontWeight: FontWeight.w700),
      ));
      lastIndex = match.end;
    }
    if (lastIndex < text.length) {
      spans.add(TextSpan(text: text.substring(lastIndex)));
    }
    return Text.rich(TextSpan(style: baseStyle, children: spans));
  }
}
