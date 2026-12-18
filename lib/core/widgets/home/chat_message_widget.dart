import 'package:flutter/material.dart';
import '../../../feature/buyer/cart/domain/usecases/cart_usecases.dart';
import '../../../feature/buyer/home/presentation/cubit/home_state.dart';
import '../ai_settings_dialog.dart';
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

/// Widget hiển thị một tin nhắn trong chat Bếp AI
class ChatMessageWidget extends StatelessWidget {
  final ChatMessage message;
  final Function(ChatOption) onOptionTap;
  final Function(String)? onMenuSelected;
  final Function(String)? onRetryTap;
  final Function(String)? onOfflineFallbackTap;
  final VoidCallback? onOpenAiSettingsTap;

  const ChatMessageWidget({
    super.key,
    required this.message,
    required this.onOptionTap,
    this.onMenuSelected,
    this.onRetryTap,
    this.onOfflineFallbackTap,
    this.onOpenAiSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOfflineSource =
        (message.sourceLabel ?? '').toLowerCase().contains('offline');

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            message.isBot ? MainAxisAlignment.start : MainAxisAlignment.end,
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
              crossAxisAlignment: message.isBot
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              children: [
                if (message.isBot &&
                    message.sourceLabel != null &&
                    message.sourceLabel!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isOfflineSource
                            ? (isDark
                                ? const Color(0xFF3A2A12)
                                : const Color(0xFFFFF4E5))
                            : cs.primaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        message.sourceLabel!,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isOfflineSource
                              ? (isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFB45309))
                              : cs.primary,
                        ),
                      ),
                    ),
                  ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: message.isError
                        ? (isDark
                            ? const Color(0xFF450A0A)
                            : Colors.red.shade50)
                        : (message.isBot
                            ? cs.surfaceContainerLowest
                            : const Color(0x4D008EDB)),
                    borderRadius: message.isBot
                        ? const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                            bottomRight: Radius.circular(20),
                          )
                        : const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                            bottomLeft: Radius.circular(20),
                          ),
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
                      if (message.attachedImageBytes != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxHeight: 170,
                              maxWidth: 220,
                            ),
                            child: Image.memory(
                              message.attachedImageBytes!,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      _buildRichMarkdownText(
                        message.message,
                        TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 17,
                          fontWeight: FontWeight.w300,
                          height: 1.33,
                          color: message.isError
                              ? (isDark
                                  ? Colors.red.shade200
                                  : Colors.red.shade900)
                              : cs.onSurface,
                        ),
                      ),
                      if (message.isError &&
                          message.retryMessage != null &&
                          onRetryTap != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    onRetryTap!(message.retryMessage!),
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
                              if (message.isAiConfigError)
                                TextButton.icon(
                                  onPressed: onOpenAiSettingsTap ??
                                      () => showAiSettingsDialog(context),
                                  icon: const Icon(
                                    Icons.settings_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Cài đặt AI'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: cs.primary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: const Size(0, 28),
                                  ),
                                ),
                              if (onOfflineFallbackTap != null)
                                TextButton.icon(
                                  onPressed: () => onOfflineFallbackTap!(
                                    message.retryMessage!,
                                  ),
                                  icon: const Icon(
                                    Icons.offline_bolt_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Dùng tạm Offline'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFB45309),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: const Size(0, 28),
                                  ),
                                ),
                            ],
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
                      children: message.options!
                          .map((option) => ChatOptionWidget(
                                option: option,
                                onTap: () => onOptionTap(option),
                              ))
                          .toList(),
                    ),
                  ),
                if (message.monAnSuggestions != null &&
                    message.monAnSuggestions!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      height: 140,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: message.monAnSuggestions!.length,
                        itemBuilder: (context, index) {
                          final monAn = message.monAnSuggestions![index];
                          return MonAnSuggestionCard(
                            monAn: monAn,
                            onTap: () => AppRouter.navigateTo(
                              context,
                              RouteName.productDetail,
                              arguments: monAn.maMonAn,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                if (message.nguyenLieuSuggestions != null &&
                    message.nguyenLieuSuggestions!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      height: 282,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: message.nguyenLieuSuggestions!.length,
                        itemBuilder: (context, index) {
                          final nguyenLieu =
                              message.nguyenLieuSuggestions![index];
                          final chatModelNguyenLieu =
                              chat_model.NguyenLieuSuggestion(
                            maNguyenLieu: nguyenLieu.maNguyenLieu,
                            tenNguyenLieu: nguyenLieu.tenNguyenLieu,
                            donVi: nguyenLieu.donVi,
                            dinhLuong: nguyenLieu.dinhLuong,
                            hinhAnh: nguyenLieu.hinhAnh,
                            gianHangSuggest: nguyenLieu.gianHangSuggest != null
                                ? chat_model.GianHangSuggest(
                                    maGianHang:
                                        nguyenLieu.gianHangSuggest!.maGianHang,
                                    tenGianHang:
                                        nguyenLieu.gianHangSuggest!.tenGianHang,
                                    viTri: nguyenLieu.gianHangSuggest!.viTri,
                                    gia: nguyenLieu.gianHangSuggest!.gia,
                                    donViBan:
                                        nguyenLieu.gianHangSuggest!.donViBan,
                                    soLuong:
                                        nguyenLieu.gianHangSuggest!.soLuong,
                                  )
                                : null,
                            actions: chat_model.NguyenLieuActions(
                              canViewDetail: true,
                              canAddToCart: nguyenLieu.canAddToCart,
                              detailEndpoint:
                                  '/api/buyer/nguyen-lieu/${nguyenLieu.maNguyenLieu}',
                              addToCartEndpoint: nguyenLieu.canAddToCart
                                  ? '/api/cart'
                                  : null,
                            ),
                          );
                          return NguyenLieuSuggestionCard(
                            nguyenLieu: chatModelNguyenLieu,
                            onTap: () => AppRouter.navigateTo(
                              context,
                              RouteName.ingredientDetail,
                              arguments: {
                                'maNguyenLieu': nguyenLieu.maNguyenLieu,
                                'name': nguyenLieu.tenNguyenLieu,
                                'image': nguyenLieu.hinhAnh ?? '',
                                'price': nguyenLieu.gianHangSuggest?.gia ?? '',
                                'unit': nguyenLieu.gianHangSuggest?.donViBan,
                                'shopName':
                                    nguyenLieu.gianHangSuggest?.tenGianHang,
                              },
                            ),
                            onAddToCart: nguyenLieu.canAddToCart &&
                                    nguyenLieu.gianHangSuggest != null
                                ? () async {
                                    try {
                                      final shop = nguyenLieu.gianHangSuggest!;
                                      if (isDependencyRegistered<
                                          AddToCartUseCase>()) {
                                        await getIt<AddToCartUseCase>()(
                                          AddToCartParams(
                                            ingredientId:
                                                nguyenLieu.maNguyenLieu,
                                            stallId: shop.maGianHang,
                                            quantity: 1.0,
                                            stallName: shop.tenGianHang,
                                            ingredientName:
                                                nguyenLieu.tenNguyenLieu,
                                            imageUrl: nguyenLieu.hinhAnh ?? '',
                                            price:
                                                double.tryParse(shop.gia) ?? 0,
                                          ),
                                        );
                                      } else {
                                        final cartApi = isDependencyRegistered<
                                                CartApiService>()
                                            ? getIt<CartApiService>()
                                            : CartApiService();
                                        await cartApi.addToCart(
                                          maNguyenLieu:
                                              nguyenLieu.maNguyenLieu,
                                          maGianHang: shop.maGianHang,
                                          soLuong: 1.0,
                                        );
                                      }
                                      refreshCartBadge();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Đã thêm vào giỏ hàng'),
                                            duration: Duration(seconds: 2),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content:
                                                Text('Lỗi: ${e.toString()}'),
                                            duration:
                                                const Duration(seconds: 2),
                                          ),
                                        );
                                      }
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
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color.fromARGB(255, 255, 255, 255),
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
