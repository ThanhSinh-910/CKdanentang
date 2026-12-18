import 'package:flutter/material.dart';
import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/services/admin_ai_service.dart';
import 'package:dngo/core/services/dispute_service.dart';
import 'package:dngo/core/theme/app_colors.dart';
import 'package:dngo/core/widgets/ai_settings_dialog.dart';
import 'package:dngo/core/widgets/smart_image.dart';

/// Màn hình Ban quản lý chợ xử lý Khiếu nại & Hoàn tiền đồ tươi sống trong 2 giờ.
class AdminDisputeScreen extends StatefulWidget {
  final DisputeService? disputeService;
  final AdminAiService? adminAiService;

  const AdminDisputeScreen({
    super.key,
    this.disputeService,
    this.adminAiService,
  });

  @override
  State<AdminDisputeScreen> createState() => _AdminDisputeScreenState();
}

class _AdminDisputeScreenState extends State<AdminDisputeScreen> {
  late final DisputeService _service;
  late final AdminAiService _aiService;
  bool _isLoading = true;
  String? _processingId;
  String? _analyzingId;
  List<DisputeEntity> _disputes = const [];
  final Map<String, DisputeAiAnalysisResult> _aiAnalyses = {};
  final Map<String, String> _aiErrors = {};

  @override
  void initState() {
    super.initState();
    _service = widget.disputeService ??
        (isDependencyRegistered<DisputeService>()
            ? getIt<DisputeService>()
            : DisputeService());
    _aiService = widget.adminAiService ??
        (isDependencyRegistered<AdminAiService>()
            ? getIt<AdminAiService>()
            : AdminAiService());
    _load();
  }

  Future<void> _analyzeDispute(DisputeEntity dispute) async {
    if (_analyzingId != null) return;
    setState(() {
      _analyzingId = dispute.id;
      _aiErrors.remove(dispute.id);
    });
    try {
      final result = await _aiService.analyzeFreshFoodDispute(dispute: dispute);
      if (!mounted) return;
      setState(() {
        _aiAnalyses[dispute.id] = result;
        _analyzingId = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiErrors[dispute.id] =
            e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        _analyzingId = null;
      });
    }
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final list = await _service.getAllDisputes();
      if (!mounted) return;
      setState(() {
        _disputes = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _resolve(DisputeEntity dispute, {required bool approve}) async {
    setState(() => _processingId = dispute.id);
    try {
      final aiNote = _aiAnalyses[dispute.id]?.suggestedResolutionNote;
      final defaultNote = approve
          ? 'Ban quản lý chợ đã duyệt hoàn tiền & tặng voucher bồi thường DNGO15K.'
          : 'Chưa đủ cơ sở hoàn tiền theo ảnh đối chứng.';
      await _service.resolveDispute(
        disputeId: dispute.id,
        approveRefund: approve,
        resolutionNote:
            (aiNote != null && aiNote.isNotEmpty) ? aiNote : defaultNote,
        compensationCode: approve ? 'DNGO15K' : null,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Đã duyệt hoàn tiền cho đơn #${dispute.orderId}'
                : 'Đã cập nhật từ chối khiếu nại #${dispute.orderId}',
          ),
          backgroundColor: approve ? AppColors.primaryLight : Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi xử lý khiếu nại: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? cs.surface : AppColors.mintSurface,
      appBar: AppBar(
        backgroundColor: cs.surfaceContainerLowest,
        foregroundColor: cs.onSurface,
        elevation: 0,
        title: const Text(
          'Khiếu nại & Hoàn tiền (2h)',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _disputes.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 56,
                        color: AppColors.primaryLight,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Chưa có khiếu nại chất lượng nào cần xử lý.',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _disputes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = _disputes[index];
                      final isPending = item.status == 'cho_xu_ly';
                      final isBusy = _processingId == item.id;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.mintBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Đơn #${item.orderId}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: AppColors.forestInk,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPending
                                        ? AppColors.accentOrangeSoft
                                        : (item.status == 'da_hoan_tien'
                                            ? AppColors.mintSurface
                                            : Colors.red.shade50),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    item.statusLabel,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isPending
                                          ? AppColors.accentOrange
                                          : (item.status == 'da_hoan_tien'
                                              ? AppColors.primaryLight
                                              : Colors.redAccent),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('Khách hàng: ${item.buyerName}'),
                            const SizedBox(height: 4),
                            Text(
                              'Lý do: ${item.reason}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (item.description.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.description,
                                style: const TextStyle(color: Colors.black54),
                              ),
                            ],
                            if (item.evidenceImageUrl != null &&
                                item.evidenceImageUrl!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SmartImage(
                                source: item.evidenceImageUrl,
                                height: 140,
                                width: double.infinity,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                            if (item.resolutionNote != null &&
                                item.resolutionNote!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Kết luận BQL: ${item.resolutionNote}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.primaryLight,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            _buildAiAnalysisSection(context, item),
                            if (isPending) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: isBusy
                                          ? null
                                          : () => _resolve(item, approve: false),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red,
                                        side: const BorderSide(color: Colors.red),
                                      ),
                                      child: const Text('Từ chối'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: isBusy
                                          ? null
                                          : () => _resolve(item, approve: true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primaryLight,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Duyệt hoàn tiền'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildAiAnalysisSection(BuildContext context, DisputeEntity item) {
    const violet = Color(0xFF7C3AED);
    final isAnalyzingThis = _analyzingId == item.id;
    final analysis = _aiAnalyses[item.id];
    final error = _aiErrors[item.id];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _analyzingId != null ? null : () => _analyzeDispute(item),
            icon: isAnalyzingThis
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: violet,
                  ),
            label: Text(
              isAnalyzingThis
                  ? 'AI đang phân tích bằng chứng...'
                  : (analysis == null
                      ? 'AI phân tích bằng chứng'
                      : 'AI phân tích lại'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: violet,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: violet.withValues(alpha: 0.4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    error,
                    style: TextStyle(fontSize: 12, color: Colors.red.shade900),
                  ),
                ),
                TextButton(
                  onPressed: () => showAiSettingsDialog(context),
                  child: const Text('Cài đặt AI'),
                ),
              ],
            ),
          ),
        ],
        if (analysis != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: violet.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${analysis.sourceLabel} • ${analysis.severityLabel}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF5B21B6),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: violet.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '${analysis.actionLabel} (${analysis.recommendedRefundPercent}%)',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: violet,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Đánh giá: ${analysis.reasoning}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.forestInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Bằng chứng: ${analysis.evidenceAssessment}',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
                const SizedBox(height: 3),
                Text(
                  'Gợi ý kết luận: ${analysis.suggestedResolutionNote}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
