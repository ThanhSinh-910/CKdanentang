import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/home_state_service.dart';
import '../../../../../core/services/voice_input_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/platform_image_source.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../../../../../core/widgets/home/chat_message_widget.dart';
import '../../../../../core/widgets/home/typing_indicator.dart';
import '../../../home/domain/entities/ai_chat_entity.dart';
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
  final ImagePicker _imagePicker = ImagePicker();
  final VoiceInputService _voiceService = VoiceInputService();
  late final HomeCubit _homeCubit;

  bool _sentInitialPrompt = false;
  bool _isListeningVoice = false;
  Uint8List? _attachedImageBytes;
  String? _attachedImageMimeType;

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
    _voiceService.cancel();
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
    final imageBytes = _attachedImageBytes;
    final mime = _attachedImageMimeType;
    if (trimmed.isEmpty && (imageBytes == null || imageBytes.isEmpty)) return;

    _inputController.clear();
    if (imageBytes != null) {
      setState(() {
        _attachedImageBytes = null;
        _attachedImageMimeType = null;
      });
    }
    _homeCubit.sendMessage(
      trimmed,
      imageBytes: imageBytes,
      imageMimeType: mime,
    );
  }

  String _inferMime(String nameOrPath) {
    final lower = nameOrPath.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickAttachmentImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh tủ lạnh / món ăn'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final file = await _imagePicker.pickImage(
        source: resolveSupportedImageSource(source),
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _attachedImageBytes = bytes;
        _attachedImageMimeType = _inferMime(
          file.name.isNotEmpty ? file.name : file.path,
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể chọn ảnh: $e')),
      );
    }
  }

  Future<void> _toggleVoiceInput() async {
    if (_isListeningVoice) {
      await _voiceService.stopListening();
      if (mounted) setState(() => _isListeningVoice = false);
      return;
    }

    setState(() => _isListeningVoice = true);
    final started = await _voiceService.startListening(
      onPartialResult: (words) {
        if (!mounted) return;
        _inputController.value = TextEditingValue(
          text: words,
          selection: TextSelection.collapsed(offset: words.length),
        );
      },
      onDone: () {
        if (mounted) setState(() => _isListeningVoice = false);
      },
      onError: (msg) {
        if (!mounted) return;
        setState(() => _isListeningVoice = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      },
    );

    if (!started && mounted) {
      setState(() => _isListeningVoice = false);
    }
  }

  Future<void> _showChatHistorySheet(
    BuildContext context,
    HomeState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Lịch sử hội thoại Bếp AI',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: context.inkPrimary,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      _homeCubit.startNewConversation();
                    },
                    icon: const Icon(Icons.add_comment_outlined, size: 17),
                    label: const Text('Chat mới'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.chatSessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Chưa có cuộc trò chuyện nào được lưu.',
                      style: TextStyle(color: context.inkSecondary),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.chatSessions.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: context.subtleBorder),
                    itemBuilder: (_, idx) {
                      final s = state.chatSessions[idx];
                      final selected = s.id == state.conversationId;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: selected
                              ? context.colorScheme.primary
                              : context.inkSecondary,
                        ),
                        title: Text(
                          s.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: context.inkPrimary,
                          ),
                        ),
                        subtitle: Text(
                          '${s.updatedAt.day}/${s.updatedAt.month} • ${s.updatedAt.hour.toString().padLeft(2, '0')}:${s.updatedAt.minute.toString().padLeft(2, '0')}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.inkSecondary,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          _homeCubit.loadConversation(s.id);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDietaryProfileSheet(
    BuildContext context,
    AiDietaryProfile current,
  ) async {
    var servings = current.servings;
    var dietMode = current.dietMode;
    final allergies = List<String>.from(current.allergies);
    final allergyCtrl = TextEditingController();
    final noteCtrl = TextEditingController(text: current.note);

    const commonAllergies = [
      'Hải sản',
      'Tôm cua',
      'Đậu phộng',
      'Sữa',
      'Thịt bò',
      'Ớt cay',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hồ sơ Khẩu vị & Dị ứng',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: context.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bếp AI tự động ghi nhớ số người ăn, chế độ ăn và tránh nguyên liệu kiêng kỵ.',
                      style:
                          TextStyle(fontSize: 12.5, color: context.inkSecondary),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Số người ăn mặc định:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.inkPrimary,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: servings > 1
                                  ? () => setModalState(() => servings--)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text(
                              '$servings',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: context.inkPrimary,
                              ),
                            ),
                            IconButton(
                              onPressed: servings < 12
                                  ? () => setModalState(() => servings++)
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: dietMode,
                      decoration: const InputDecoration(
                        labelText: 'Chế độ ăn',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'binh_thuong',
                          child: Text('Cân bằng gia đình Việt'),
                        ),
                        DropdownMenuItem(
                          value: 'eat_clean',
                          child: Text('Eat Clean / Ít dầu mỡ / Giảm cân'),
                        ),
                        DropdownMenuItem(
                          value: 'an_chay',
                          child: Text('Ăn chay / Thanh đạm'),
                        ),
                        DropdownMenuItem(
                          value: 'tiet_kiem',
                          child: Text('Tiết kiệm chi phí'),
                        ),
                        DropdownMenuItem(
                          value: 'tre_em',
                          child: Text('Gia đình có trẻ nhỏ (ít cay)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => dietMode = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Món dị ứng / cần tránh:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in commonAllergies)
                          FilterChip(
                            label: Text(item),
                            selected: allergies.contains(item),
                            onSelected: (selected) {
                              setModalState(() {
                                if (selected) {
                                  allergies.add(item);
                                } else {
                                  allergies.remove(item);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: allergyCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Thêm món kiêng khác (vd: mắm tôm)...',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () {
                            final t = allergyCtrl.text.trim();
                            if (t.isNotEmpty && !allergies.contains(t)) {
                              setModalState(() {
                                allergies.add(t);
                                allergyCtrl.clear();
                              });
                            }
                          },
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú thêm (vd: thích canh chua, ít ngọt)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          _homeCubit.updateDietaryProfile(
                            AiDietaryProfile(
                              servings: servings,
                              dietMode: dietMode,
                              allergies: allergies,
                              note: noteCtrl.text.trim(),
                            ),
                          );
                          Navigator.pop(sheetCtx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: const Text(
                          'Lưu hồ sơ khẩu vị',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    allergyCtrl.dispose();
    noteCtrl.dispose();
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
          centerTitle: false,
          title: BlocBuilder<HomeCubit, HomeState>(
            buildWhen: (p, c) =>
                p.activeAiSourceLabel != c.activeAiSourceLabel,
            builder: (_, state) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bếp AI',
                  style: TextStyle(
                    color: context.inkPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                Text(
                  state.activeAiSourceLabel ?? 'Gemini RAG Chợ DNGO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Đoạn chat mới',
              onPressed: () => _homeCubit.startNewConversation(),
              icon: Icon(Icons.add_comment_outlined, color: context.inkPrimary),
              visualDensity: VisualDensity.compact,
            ),
            BlocBuilder<HomeCubit, HomeState>(
              buildWhen: (p, c) => p.chatSessions != c.chatSessions,
              builder: (ctx, state) => IconButton(
                tooltip: 'Lịch sử chat',
                onPressed: () => _showChatHistorySheet(ctx, state),
                icon: Icon(Icons.history_rounded, color: context.inkPrimary),
                visualDensity: VisualDensity.compact,
              ),
            ),
            BlocBuilder<HomeCubit, HomeState>(
              buildWhen: (p, c) => p.dietaryProfile != c.dietaryProfile,
              builder: (ctx, state) => IconButton(
                tooltip: 'Khẩu vị & Dị ứng',
                onPressed: () =>
                    _showDietaryProfileSheet(ctx, state.dietaryProfile),
                icon: Icon(
                  Icons.tune_rounded,
                  color: state.dietaryProfile.hasCustomPreferences
                      ? primary
                      : context.inkPrimary,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
            IconButton(
              tooltip: 'Cài đặt AI',
              onPressed: () => showAiSettingsDialog(context),
              icon: Icon(Icons.settings_outlined, color: context.inkPrimary),
              visualDensity: VisualDensity.compact,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                onTap: () => Navigator.pushNamed(context, RouteName.aiScanner),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.subtleBorder),
                  ),
                  child: Icon(
                    Icons.qr_code_scanner_rounded,
                    color: primary,
                    size: 19,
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
                Icon(Icons.shopping_basket_rounded,
                    color: Color(0xFFC9F68F), size: 46),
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
          'Chọn gợi ý nhanh, chụp ảnh tủ lạnh hoặc nói giọng nói theo ngân sách & số người ăn.',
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
        final ings =
            msg.nguyenLieuSuggestions ?? const <NguyenLieuSuggestion>[];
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
              onRetryTap: (retryText) =>
                  _homeCubit.retryLastMessage(retryText),
              onOfflineFallbackTap: (retryText) =>
                  _homeCubit.retryLastMessageOffline(retryText),
              onOpenAiSettingsTap: () => showAiSettingsDialog(context),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_attachedImageBytes != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _attachedImageBytes!,
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: InkWell(
                      onTap: () => setState(() {
                        _attachedImageBytes = null;
                        _attachedImageMimeType = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_isListeningVoice)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                '🎙️ Đang nghe giọng nói tiếng Việt...',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: context.subtleBorder),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Đính kèm ảnh tủ lạnh / món ăn',
                  onPressed: state.isTyping ? null : _pickAttachmentImage,
                  icon: Icon(
                    Icons.add_photo_alternate_outlined,
                    color: primary,
                    size: 21,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: _isListeningVoice
                      ? 'Dừng ghi âm'
                      : 'Nhập bằng giọng nói tiếng Việt',
                  onPressed: state.isTyping ? null : _toggleVoiceInput,
                  icon: Icon(
                    _isListeningVoice
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    color: _isListeningVoice ? Colors.red : primary,
                    size: 21,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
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
                const SizedBox(width: 6),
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
        ],
      ),
    );
  }
}

bool get isBepAiCartReady => isDependencyRegistered<HomeCubit>();
