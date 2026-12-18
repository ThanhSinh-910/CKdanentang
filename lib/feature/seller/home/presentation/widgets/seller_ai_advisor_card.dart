import 'package:flutter/material.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/seller_ai_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../cubit/home_state.dart';

/// Thẻ Cố vấn Kinh doanh AI ngay trên Trang chủ Tiểu thương.
class SellerAiAdvisorCard extends StatefulWidget {
  final SellerHomeState state;
  final SellerAiService? aiService;

  const SellerAiAdvisorCard({
    super.key,
    required this.state,
    this.aiService,
  });

  @override
  State<SellerAiAdvisorCard> createState() => _SellerAiAdvisorCardState();
}

class _SellerAiAdvisorCardState extends State<SellerAiAdvisorCard> {
  bool _isAnalyzing = false;
  SellerBusinessAdviceResult? _advice;
  String? _errorMessage;

  SellerAiService _resolveService() {
    if (widget.aiService != null) return widget.aiService!;
    if (isDependencyRegistered<SellerAiService>()) {
      return getIt<SellerAiService>();
    }
    return SellerAiService();
  }

  List<String> _extractLowStockNames(List<dynamic> rawList) {
    final names = <String>[];
    for (final item in rawList) {
      if (item is Map) {
        final name =
            (item['ten_nguyen_lieu'] ?? item['name'] ?? '').toString().trim();
        if (name.isNotEmpty) names.add(name);
      } else {
        final text = item.toString().trim();
        if (text.isNotEmpty) names.add(text);
      }
    }
    return names;
  }

  Future<void> _analyze() async {
    if (_isAnalyzing) return;
    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
    });

    try {
      final service = _resolveService();
      final s = widget.state;
      final advice = await service.generateBusinessAdvice(
        shopName: s.shopName,
        isStoreOpen: s.isStoreOpen,
        todayRevenue: s.dailyOverview.revenue,
        todayOrders: s.dailyOverview.orderCount,
        pendingOrders: s.dailyOverview.pendingOrderCount,
        weekRevenue: s.analyticsInfo.totalRevenue,
        weekOrders: s.analyticsInfo.totalOrders,
        revenueChangePercent: s.revenueChangePercentage,
        totalProducts: s.productInfo.totalProducts,
        lowStockCount: s.productInfo.lowStockCount,
        lowStockNames: _extractLowStockNames(s.lowStockProducts),
        holdingAmount: s.financeInfo.holdingAmount,
        paidAmount: s.financeInfo.paidAmount,
      );
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _advice = advice;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final primary = context.colorScheme.primary;
    const violet = Color(0xFF7C3AED);

    return Container(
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
                      'Cố vấn Kinh doanh AI',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: context.inkPrimary,
                      ),
                    ),
                    Text(
                      _advice != null
                          ? '${_advice!.sourceLabel} • ${_advice!.modelName}'
                          : 'Phân tích đơn hàng, tồn kho & doanh thu thực của sạp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _advice != null ? primary : context.inkSecondary,
                        fontWeight:
                            _advice != null ? FontWeight.w600 : FontWeight.w400,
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
          if (_advice == null && _errorMessage == null && !_isAnalyzing) ...[
            const SizedBox(height: 10),
            Text(
              'AI sẽ đánh giá tốc độ ra đơn, mặt hàng sắp hết (${widget.state.productInfo.lowStockCount} món) và đề xuất 3 việc ưu tiên cho sạp hôm nay.',
              style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
            ),
          ],
          if (_isAnalyzing) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: violet),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Gemini AI đang phân tích số liệu gian hàng...',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.inkSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.red.shade200 : Colors.red.shade900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _analyze,
                        icon: const Icon(Icons.refresh, size: 15),
                        label: const Text('Thử lại'),
                      ),
                      TextButton.icon(
                        onPressed: () => showAiSettingsDialog(context),
                        icon: const Icon(Icons.tune_rounded, size: 15),
                        label: const Text('Cài đặt AI'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (_advice != null) ...[
            const SizedBox(height: 12),
            Text(
              _advice!.headline,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: context.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _advice!.summary,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: context.inkSecondary,
              ),
            ),
            if (_advice!.priorityAlert.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.amberPillBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.accentOrange.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.priority_high_rounded,
                      color: AppColors.accentOrange,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _advice!.priorityAlert,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_advice!.actionItems.isNotEmpty) ...[
              const SizedBox(height: 10),
              ..._advice!.actionItems.asMap().entries.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entry.key + 1}. ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: primary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isAnalyzing ? null : _analyze,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _advice == null ? 'Phân tích bằng AI' : 'Phân tích lại bằng AI',
                style: const TextStyle(fontWeight: FontWeight.w700),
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
        ],
      ),
    );
  }
}
