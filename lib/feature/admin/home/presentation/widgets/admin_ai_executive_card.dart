import 'package:flutter/material.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/admin_ai_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../cubit/admin_home_state.dart';
import 'admin_ai_copilot_sheet.dart';

/// Thẻ Tóm tắt Điều hành AI & lối vào Trợ lý Quản lý Chợ AI trên AdminHomeScreen.
class AdminAiExecutiveCard extends StatefulWidget {
  final AdminHomeState state;
  final AdminAiService? aiService;

  const AdminAiExecutiveCard({
    super.key,
    required this.state,
    this.aiService,
  });

  @override
  State<AdminAiExecutiveCard> createState() => _AdminAiExecutiveCardState();
}

class _AdminAiExecutiveCardState extends State<AdminAiExecutiveCard> {
  bool _isLoading = false;
  AdminExecutiveSummaryResult? _summary;
  String? _errorMessage;

  AdminAiService _resolveService() {
    if (widget.aiService != null) return widget.aiService!;
    if (isDependencyRegistered<AdminAiService>()) {
      return getIt<AdminAiService>();
    }
    return AdminAiService();
  }

  String _buildContextHint() {
    final s = widget.state;
    return 'Chợ: ${s.marketLocation} | Quản lý: ${s.managerName} | '
        'Tiểu thương hoạt động: ${s.activeSellers}, Đang khóa: ${s.lockedSellers} | '
        'Đơn hôm nay: ${s.ordersToday} | Chờ duyệt đối tác: ${s.pendingApprovals} | '
        'Khiếu nại mở: ${s.openDisputes}';
  }

  Future<void> _generateSummary() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final s = widget.state;
      final result = await _resolveService().generateExecutiveSummary(
        marketName: s.marketLocation,
        activeSellers: s.activeSellers,
        lockedSellers: s.lockedSellers,
        ordersToday: s.ordersToday,
        pendingApprovals: s.pendingApprovals,
        openDisputes: s.openDisputes,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _summary = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final primary = context.colorScheme.primary;
    const violet = Color(0xFF7C3AED);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: violet.withValues(alpha: isDark ? 0.35 : 0.22),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: violet.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: violet,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trung tâm Điều hành AI',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: context.inkPrimary,
                        ),
                      ),
                      Text(
                        _summary != null
                            ? '${_summary!.sourceLabel} • ${_summary!.modelName}'
                            : 'Tóm tắt vận hành chợ & Trợ lý Hỏi-Đáp dữ liệu thật',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _summary != null ? primary : context.inkSecondary,
                          fontWeight: _summary != null
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cài đặt AI',
                  onPressed: () => showAiSettingsDialog(context),
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: context.inkSecondary,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (_isLoading) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: violet),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Gemini AI đang tổng hợp báo cáo điều hành...',
                    style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
                  ),
                ],
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF3F1517) : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.red.shade200 : Colors.red.shade900,
                        ),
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
            if (_summary != null) ...[
              const SizedBox(height: 12),
              Text(
                _summary!.headline,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: context.inkPrimary,
                ),
              ),
              if (_summary!.highlights.isNotEmpty) ...[
                const SizedBox(height: 6),
                ..._summary!.highlights.map(
                  (h) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• $h',
                      style: TextStyle(fontSize: 12.5, color: primary),
                    ),
                  ),
                ),
              ],
              if (_summary!.risks.isNotEmpty) ...[
                const SizedBox(height: 6),
                ..._summary!.risks.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '⚠ $r',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.accentOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              if (_summary!.recommendedActions.isNotEmpty) ...[
                const SizedBox(height: 6),
                ..._summary!.recommendedActions.asMap().entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '${e.key + 1}. ${e.value}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.inkPrimary,
                          ),
                        ),
                      ),
                    ),
              ],
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _generateSummary,
                    icon: const Icon(Icons.analytics_outlined, size: 17),
                    label: Text(
                      _summary == null ? 'Tóm tắt điều hành AI' : 'Phân tích lại',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showAdminAiCopilotSheet(
                      context,
                      marketContextHint: _buildContextHint(),
                      aiService: widget.aiService,
                    ),
                    icon: Icon(Icons.chat_outlined, size: 17, color: primary),
                    label: Text(
                      'Hỏi Trợ lý Chợ AI',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: primary.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
