import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/home_state_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/home/chat_message_widget.dart';
import '../../../../../core/widgets/home/typing_indicator.dart';
import '../../../home/presentation/cubit/home_cubit.dart';
import '../../../home/presentation/cubit/home_state.dart';

/// Màn hình chuyên biệt **024 • Bếp AI** đồng bộ Figma `week-7` (node 51:23190).
class BepAiScreen extends StatefulWidget {
  final String? initialPrompt;

  const BepAiScreen({super.key, this.initialPrompt});

  @override
  State<BepAiScreen> createState() => _BepAiScreenState();
}

class _BepAiScreenState extends State<BepAiScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final HomeCubit _homeCubit;
  bool _sentInitialPrompt = false;

  static const _quickPrompts = [
    (
      icon: Icons.groups_2_outlined,
      title: 'Bữa tối 150.000đ',
      subtitle: 'Dành cho 4 người • Đủ món mặn, canh, rau',
      prompt: 'Gợi ý mâm cơm gia đình 4 người tầm 150k kèm nguyên liệu',
    ),
    (
      icon: Icons.eco_outlined,
      title: 'Thực đơn nhẹ nhàng Eat Clean',
      subtitle: 'Gợi ý cho 2 người • Ít dầu mỡ, rõ calo',
      prompt: 'Thực đơn eat clean giảm cân cho 2 người dưới 100k',
    ),
    (
      icon: Icons.soup_kitchen_outlined,
      title: 'Mâm cơm một chạm 15 phút',
      subtitle: 'Nấu siêu tốc cho người bận rộn',
      prompt: 'Gợi ý bữa cơm nấu nhanh 15 phút cho 2 người',
    ),
    (
      icon: Icons.kitchen_outlined,
      title: 'Tủ lạnh còn gì nấu nấy',
      subtitle: 'Tận dụng trứng, cà chua & thịt sẵn có',
      prompt: 'Tủ lạnh có sẵn trứng gà và cà chua, gợi ý món và mua bù thêm gì?',
    ),
  ];

  static const _followUpChips = [
    'Cách nấu chi tiết',
    'Đổi thực đơn khác',
    'Giảm xuống 100k',
    'Ước tính calo',
  ];

  @override
  void initState() {
    super.initState();
    _homeCubit = HomeStateService.getOrCreateHomeCubit();
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty &&
        !_sentInitialPrompt) {
      _sentInitialPrompt = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _homeCubit.sendMessage(widget.initialPrompt!.trim());
        }
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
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

  void _submitPrompt(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _inputController.clear();
    _homeCubit.sendMessage(trimmed);
  }

  Future<void> _addAllToCart(List<NguyenLieuSuggestion> items) async {
    final count = await _homeCubit.addSuggestedIngredientsToCart(items);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: count > 0 ? context.colorScheme.primary : Colors.red,
        content: Text(
          count > 0
              ? 'Đã thêm tất cả $count nguyên liệu gợi ý vào giỏ hàng'
              : 'Không thể thêm vào giỏ hàng lúc này',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final primary = cs.primary;

    return BlocProvider.value(
      value: _homeCubit,
      child: Scaffold(
        backgroundColor: context.canvasBg,
        appBar: AppBar(
          backgroundColor: context.canvasBg,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Center(
              child: InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.subtleBorder),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: context.inkPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          centerTitle: true,
          title: Column(
            children: [
              Text(
                'Bếp AI',
                style: TextStyle(
                  color: context.inkPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              Text(
                'Trợ lý nấu ăn & RAG Chợ DNGO',
                style: TextStyle(
                  color: primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.subtleBorder),
                  ),
                  child: Icon(
                    Icons.qr_code_scanner_rounded,
                    color: primary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: BlocConsumer<HomeCubit, HomeState>(
          listenWhen: (p, c) =>
              p.chatMessages.length != c.chatMessages.length ||
              (p.chatMessages.isNotEmpty
                      ? p.chatMessages.last.message.length
                      : 0) !=
                  (c.chatMessages.isNotEmpty
                      ? c.chatMessages.last.message.length
                      : 0) ||
              p.isTyping != c.isTyping,
          listener: (_, __) => _scrollToBottom(),
          builder: (context, state) {
            final userStarted =
                state.chatMessages.any((m) => !m.isBot) || _sentInitialPrompt;

            return Column(
              children: [
                Expanded(
                  child: userStarted
                      ? _buildConversationView(context, state)
                      : _buildWelcomeView(context),
                ),
                if (userStarted && !state.isTyping)
                  _buildFollowUpBar(context, primary),
                _buildInputBar(context, state, primary),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildWelcomeView(BuildContext context) {
    final primary = context.colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFF063426),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.shopping_basket_rounded, color: Color(0xFFC9F68F), size: 46),
                SizedBox(height: 4),
                Text(
                  'BẾP AI',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Hôm nay nấu gì?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: context.inkPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Chọn gợi ý nhanh hoặc hỏi theo ngân sách, số người và nguyên liệu có sẵn.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: context.inkSecondary),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Column(
            children: List.generate(_quickPrompts.length, (i) {
              final item = _quickPrompts[i];
              return Column(
                children: [
                  InkWell(
                    onTap: () => _submitPrompt(item.prompt),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: context.mintPillBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(item.icon, color: primary, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: context.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: context.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (i < _quickPrompts.length - 1)
                    Divider(
                      height: 1,
                      indent: 70,
                      endIndent: 16,
                      color: context.subtleBorder,
                    ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildConversationView(BuildContext context, HomeState state) {
    final primary = context.colorScheme.primary;
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: state.chatMessages.length + (state.isTyping ? 1 : 0),
      itemBuilder: (context, index) {
        if (state.isTyping && index == state.chatMessages.length) {
          return const TypingIndicator();
        }
        final msg = state.chatMessages[index];
        final ings = msg.nguyenLieuSuggestions ?? const <NguyenLieuSuggestion>[];
        final totalSuggested = ings.fold<double>(
          0,
          (sum, e) => sum + (double.tryParse(e.gianHangSuggest?.gia ?? '0') ?? 0),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChatMessageWidget(
              message: msg,
              onOptionTap: (opt) => _submitPrompt(opt.label),
              onRetryTap: (retryText) => _homeCubit.retryLastMessage(retryText),
              onMenuSelected: _submitPrompt,
            ),
            if (msg.isBot && ings.length >= 2)
              Padding(
                padding: const EdgeInsets.only(left: 44, right: 12, bottom: 10),
                child: ElevatedButton.icon(
                  onPressed: () => _addAllToCart(ings),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                  ),
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: Text(
                    'Thêm tất cả (${ings.length} món • ${PriceFormatter.formatPrice(totalSuggested)})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFollowUpBar(BuildContext context, Color primary) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemBuilder: (context, i) {
          final label = _followUpChips[i];
          return ActionChip(
            label: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: primary,
              ),
            ),
            backgroundColor: context.mintPillBg,
            side: BorderSide(color: context.subtleBorder),
            onPressed: () => _submitPrompt(label),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: _followUpChips.length,
      ),
    );
  }

  Widget _buildInputBar(
    BuildContext context,
    HomeState state,
    Color primary,
  ) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: context.subtleBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inputController,
                enabled: !state.isTyping,
                style: TextStyle(color: context.inkPrimary, fontSize: 14.5),
                decoration: InputDecoration(
                  hintText: 'Nhập câu hỏi nấu ăn, ngân sách...',
                  hintStyle: TextStyle(color: context.inkSecondary),
                  border: InputBorder.none,
                  isDense: true,
                ),
                onSubmitted: _submitPrompt,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: state.isTyping
                  ? null
                  : () => _submitPrompt(_inputController.text),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: state.isTyping ? context.subtleBorder : primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool get isBepAiCartReady => isDependencyRegistered<HomeCubit>();
