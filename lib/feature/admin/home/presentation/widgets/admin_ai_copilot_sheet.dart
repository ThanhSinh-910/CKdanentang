import 'package:flutter/material.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/admin_ai_service.dart';
import '../../../../../core/services/ai_gateway_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';

/// Mở bottom sheet Trợ lý Điều hành Chợ AI (Admin Copilot) hỏi-đáp trực tiếp trên dữ liệu thật.
Future<void> showAdminAiCopilotSheet(
  BuildContext context, {
  String? marketContextHint,
  AdminAiService? aiService,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _AdminAiCopilotSheet(
      marketContextHint: marketContextHint,
      aiService: aiService,
    ),
  );
}

class _CopilotMessage {
  final bool isUser;
  final String text;
  final List<String> citedMetrics;
  final List<String> followUps;
  final String? sourceLabel;
  final bool isError;

  const _CopilotMessage({
    required this.isUser,
    required this.text,
    this.citedMetrics = const [],
    this.followUps = const [],
    this.sourceLabel,
    this.isError = false,
  });
}

class _AdminAiCopilotSheet extends StatefulWidget {
  final String? marketContextHint;
  final AdminAiService? aiService;

  const _AdminAiCopilotSheet({
    this.marketContextHint,
    this.aiService,
  });

  @override
  State<_AdminAiCopilotSheet> createState() => _AdminAiCopilotSheetState();
}

class _AdminAiCopilotSheetState extends State<_AdminAiCopilotSheet> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_CopilotMessage> _messages = [];
  bool _isLoading = false;

  static const _quickPrompts = [
    'Tình hình đơn hàng và khiếu nại hôm nay?',
    'Có sạp nào đang tạm nghỉ hoặc cần lưu ý không?',
    'Có bao nhiêu hồ sơ đối tác chờ duyệt?',
    'Ban Quản Lý cần ưu tiên xử lý việc gì trước?',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  AdminAiService _resolveService() {
    if (widget.aiService != null) return widget.aiService!;
    if (isDependencyRegistered<AdminAiService>()) {
      return getIt<AdminAiService>();
    }
    return AdminAiService();
  }

  Future<void> _ask(String rawQuestion) async {
    final question = rawQuestion.trim();
    if (question.isEmpty || _isLoading) return;
    _inputCtrl.clear();

    final history = _messages
        .where((m) => !m.isError)
        .map((m) => AiChatTurn(
              role: m.isUser ? 'user' : 'assistant',
              content: m.text,
            ))
        .toList();

    setState(() {
      _messages.add(_CopilotMessage(isUser: true, text: question));
      _isLoading = true;
    });
    _scrollToEnd();

    try {
      final reply = await _resolveService().askMarketCopilot(
        question: question,
        history: history,
        marketContextHint: widget.marketContextHint,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _messages.add(
          _CopilotMessage(
            isUser: false,
            text: reply.answer,
            citedMetrics: reply.citedMetrics,
            followUps: reply.followUpQuestions,
            sourceLabel: '${reply.sourceLabel} • ${reply.modelName}',
          ),
        );
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _messages.add(
          _CopilotMessage(
            isUser: false,
            text: e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
            isError: true,
          ),
        );
      });
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final primary = context.colorScheme.primary;
    const violet = Color(0xFF7C3AED);

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.82,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.subtleBorder)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: violet.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: violet,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trợ lý Quản lý Chợ AI',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: context.inkPrimary,
                          ),
                        ),
                        Text(
                          'Hỏi-đáp trực tiếp trên dữ liệu chợ thực tế',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cài đặt AI',
                    onPressed: () => showAiSettingsDialog(context),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (_messages.isEmpty)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Câu hỏi gợi ý cho Ban Quản Lý:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: context.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickPrompts
                          .map(
                            (q) => ActionChip(
                              label: Text(
                                q,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: context.mintPillBg,
                              onPressed: () => _ask(q),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.all(14),
                itemCount: _messages.length + (_isLoading ? 1 : 0),
                itemBuilder: (ctx, idx) {
                  if (_isLoading && idx == _messages.length) {
                    return const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: violet,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text('AI đang tổng hợp dữ liệu chợ...'),
                          ],
                        ),
                      ),
                    );
                  }
                  final msg = _messages[idx];
                  if (msg.isUser) {
                    return Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10, left: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          msg.text,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    );
                  }
                  if (msg.isError) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              msg.text,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.red.shade900,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => showAiSettingsDialog(context),
                            child: const Text('Cài đặt AI'),
                          ),
                        ],
                      ),
                    );
                  }
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12, right: 24),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.subtleCardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.subtleBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (msg.sourceLabel != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              msg.sourceLabel!,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ),
                        Text(
                          msg.text,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: context.inkPrimary,
                          ),
                        ),
                        if (msg.citedMetrics.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: msg.citedMetrics
                                .map(
                                  (m) => Chip(
                                    label: Text(
                                      m,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    backgroundColor: context.mintPillBg,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        if (msg.followUps.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: msg.followUps
                                .map(
                                  (q) => ActionChip(
                                    label: Text(
                                      q,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    onPressed: () => _ask(q),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      decoration: const InputDecoration(
                        hintText: 'Hỏi về đơn hàng, gian hàng, khiếu nại...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isLoading ? null : () => _ask(_inputCtrl.text),
                    style: IconButton.styleFrom(backgroundColor: violet),
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
