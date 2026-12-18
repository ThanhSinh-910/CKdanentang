import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/services/cloud_image_upload_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../../core/services/seller_ai_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/ai_settings_dialog.dart';
import '../../../../core/widgets/smart_image.dart';
import '../cubit/chat_hub_cubit.dart';
import '../cubit/chat_hub_state.dart';

/// Màn hình nhắn tin realtime giữa Người mua và Người bán thông qua Clean Architecture (`ChatHubCubit`).
class ChatHubScreen extends StatelessWidget {
  final Map<String, dynamic>? initialArgs;
  final SellerAiService? aiService;

  const ChatHubScreen({super.key, this.initialArgs, this.aiService});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ChatHubCubit>(
      create: (_) {
        final cubit = getIt<ChatHubCubit>()..initialize();
        final stallId = initialArgs?['stallId']?.toString() ?? '';
        final stallName =
            initialArgs?['stallName']?.toString() ?? 'Gian hàng DNGO';
        if (stallId.isNotEmpty) {
          cubit.openStallConversation(
            stallId: stallId,
            stallName: stallName,
            sellerUid: initialArgs?['sellerUid']?.toString(),
            initialProductCard: initialArgs?['productCard'] is Map
                ? Map<String, dynamic>.from(
                    initialArgs!['productCard'] as Map)
                : null,
          );
        }
        return cubit;
      },
      child: ChatHubView(aiService: aiService),
    );
  }
}

class ChatHubView extends StatefulWidget {
  final SellerAiService? aiService;

  const ChatHubView({super.key, this.aiService});

  @override
  State<ChatHubView> createState() => _ChatHubViewState();
}

class _ChatHubViewState extends State<ChatHubView> {
  final TextEditingController _messageController = TextEditingController();
  bool _isUploadingImage = false;
  String? _aiRoomId;
  List<String> _aiReplies = const [];
  String? _aiSourceLabel;
  bool _isLoadingAiReplies = false;
  String? _aiError;

  static const List<String> _quickReplies = [
    'Đồ hôm nay mới về tươi không ạ?',
    'Sạp giúp mình làm sạch & chia túi nhé!',
    'Đơn mình đang được chuẩn bị tới đâu rồi?',
    'Sạp đang cân hàng và đóng gói cho bạn ngay!',
  ];

  Future<void> _requestAiReplies(ChatHubState state, String currentUid) async {
    if (_isLoadingAiReplies) return;
    final roomId = state.selectedRoomId;
    setState(() {
      _aiRoomId = roomId;
      _isLoadingAiReplies = true;
      _aiError = null;
    });

    try {
      var isSellerRole = false;
      if (isDependencyRegistered<LocalStorageService>()) {
        final userData = await getIt<LocalStorageService>().getUserData();
        final role =
            (userData?['role'] ?? userData?['vai_tro'] ?? '').toString().toLowerCase();
        isSellerRole = role == 'nguoi_ban' || role == 'seller';
      }

      final service = widget.aiService ??
          (isDependencyRegistered<SellerAiService>()
              ? getIt<SellerAiService>()
              : SellerAiService());
      final recent = state.messages
          .map((m) => (isMe: m.senderId == currentUid, text: m.text))
          .toList();

      final result = await service.suggestChatReplies(
        recentMessages: recent,
        peerName: state.selectedPeerName ?? 'Đối tác',
        isSellerRole: isSellerRole,
      );
      if (!mounted) return;
      setState(() {
        _aiRoomId = roomId;
        _aiReplies = result.replies;
        _aiSourceLabel = result.sourceLabel;
        _isLoadingAiReplies = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiRoomId = roomId;
        _isLoadingAiReplies = false;
        _aiError = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      });
    }
  }

  Future<void> _pickAndSendImage(BuildContext context) async {
    if (_isUploadingImage) return;
    final cubit = context.read<ChatHubCubit>();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 960,
    );
    if (picked == null || !mounted) return;
    setState(() => _isUploadingImage = true);
    try {
      final uploader = isDependencyRegistered<CloudImageUploadService>()
          ? getIt<CloudImageUploadService>()
          : CloudImageUploadService();
      final url = await uploader.uploadSingleImage(picked, folder: 'dngo_chat');
      if (url != null && url.isNotEmpty && mounted) {
        await cubit.sendMessage('[Hình ảnh thực tế]', imageUrl: url);
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChatHubCubit, ChatHubState>(
      builder: (context, state) {
        if (!state.isBackendReady) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tin nhắn với người bán')),
            body: _ChatOfflineOrUnconfiguredView(
              onBack: () => Navigator.of(context).maybePop(),
            ),
          );
        }

        final currentUid = state.currentUserId;
        if (currentUid == null || currentUid.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tin nhắn với người bán')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, size: 56, color: Colors.grey),
                    const SizedBox(height: 12),
                    const Text('Vui lòng đăng nhập để xem tin nhắn.'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Quay lại'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (state.selectedRoomId != null) {
          return _buildConversationScaffold(context, state, currentUid);
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Tin nhắn với người bán')),
          body: _buildRoomsBody(context, state),
        );
      },
    );
  }

  Widget _buildRoomsBody(BuildContext context, ChatHubState state) {
    if (state.isLoadingRooms && state.rooms.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.errorMessage != null && state.rooms.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(state.errorMessage!, textAlign: TextAlign.center),
        ),
      );
    }
    if (state.rooms.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Chưa có cuộc trò chuyện nào. Hãy chọn một gian hàng để bắt đầu nhắn tin.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: state.rooms.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final room = state.rooms[index];
        return ListTile(
          leading: const CircleAvatar(child: Icon(Icons.storefront)),
          title: Text(room.peerName),
          subtitle: Text(
            room.lastMessage.isEmpty ? 'Bắt đầu trò chuyện' : room.lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.read<ChatHubCubit>().selectRoom(room),
        );
      },
    );
  }

  Widget _buildConversationScaffold(
    BuildContext context,
    ChatHubState state,
    String currentUid,
  ) {
    final sameRoom = _aiRoomId == state.selectedRoomId;
    final aiReplies = sameRoom ? _aiReplies : const <String>[];
    final aiError = sameRoom ? _aiError : null;
    final aiSource = sameRoom ? _aiSourceLabel : null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.read<ChatHubCubit>().exitRoom(),
        ),
        title: Text(state.selectedPeerName ?? 'Trò chuyện'),
      ),
      body: Column(
        children: [
          if (state.errorMessage != null)
            MaterialBanner(
              content: Text(state.errorMessage!),
              actions: [
                TextButton(
                  onPressed: () => context.read<ChatHubCubit>().initialize(),
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          Expanded(
            child: _buildMessagesList(state, currentUid),
          ),
          if (aiError != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      aiError,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: Colors.red.shade900),
                    ),
                  ),
                  TextButton(
                    onPressed: () => showAiSettingsDialog(context),
                    child: const Text('Cài đặt AI'),
                  ),
                ],
              ),
            ),
          if (aiReplies.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: aiReplies.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final text = aiReplies[idx];
                  return ActionChip(
                    avatar: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: Color(0xFF7C3AED),
                    ),
                    label: Tooltip(
                      message: aiSource ?? 'Gemini AI',
                      child: Text(
                        text,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF4C1D95),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    backgroundColor: const Color(0xFFF5F3FF),
                    side: BorderSide(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.4),
                    ),
                    onPressed: () {
                      _messageController.text = text;
                      _messageController.selection = TextSelection.collapsed(
                        offset: text.length,
                      );
                    },
                  );
                },
              ),
            ),
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  ActionChip(
                    avatar: _isLoadingAiReplies
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.auto_awesome_rounded,
                            size: 15,
                            color: Color(0xFF7C3AED),
                          ),
                    label: Text(
                      _isLoadingAiReplies ? 'Đang gợi ý...' : 'Gợi ý AI',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF5B21B6),
                      ),
                    ),
                    backgroundColor: const Color(0xFFEDE9FE),
                    side: BorderSide(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                    ),
                    onPressed: _isLoadingAiReplies
                        ? null
                        : () => _requestAiReplies(state, currentUid),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickReplies.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) => ActionChip(
                        label: Text(
                          _quickReplies[idx],
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        backgroundColor: AppColors.mintSurface,
                        side: const BorderSide(color: AppColors.mintBorder),
                        onPressed: () => context
                            .read<ChatHubCubit>()
                            .sendMessage(_quickReplies[idx]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    onPressed:
                        _isUploadingImage ? null : () => _pickAndSendImage(context),
                    icon: _isUploadingImage
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: AppColors.primaryLight,
                          ),
                    tooltip: 'Gửi ảnh thực tế',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: 'Nhập tin nhắn...',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () {
                      final text = _messageController.text;
                      _messageController.clear();
                      context.read<ChatHubCubit>().sendMessage(text);
                    },
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesList(ChatHubState state, String currentUid) {
    if (state.isLoadingMessages && state.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.messages.isEmpty) {
      return const Center(child: Text('Hãy gửi tin nhắn đầu tiên!'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: state.messages.length,
      itemBuilder: (context, index) {
        final msg = state.messages[index];
        final isMe = msg.senderId == currentUid;
        return Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: isMe ? const Color(0xFF00B40F) : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (msg.productCard != null) ...[
                  Container(
                    width: 210,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.mintBorder),
                    ),
                    child: Row(
                      children: [
                        SmartImage(
                          source: msg.productCard!['imageUrl']?.toString(),
                          width: 40,
                          height: 40,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (msg.productCard!['name'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.forestInk,
                                ),
                              ),
                              if (msg.productCard!['price'] != null)
                                Text(
                                  msg.productCard!['price'].toString(),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.accentOrange,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (msg.imageUrl != null && msg.imageUrl!.isNotEmpty) ...[
                  SmartImage(
                    source: msg.imageUrl,
                    width: 190,
                    height: 150,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  msg.text,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black87,
                  ),
                ),
                if (msg.isPendingSync) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Đang chờ đồng bộ',
                    style: TextStyle(
                      fontSize: 10,
                      color: isMe ? Colors.white70 : Colors.grey[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChatOfflineOrUnconfiguredView extends StatelessWidget {
  final VoidCallback onBack;

  const _ChatOfflineOrUnconfiguredView({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 16),
            Text(
              'Kênh chat realtime với người bán sử dụng Cloud Firestore.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Hãy cấu hình Firebase (--dart-define hoặc google-services.json) để đồng bộ tin nhắn trực tiếp.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
              label: const Text('Quay lại'),
            ),
          ],
        ),
      ),
    );
  }
}
