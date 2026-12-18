import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/admin_ai_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../../domain/entities/market_finance_entities.dart';
import '../cubit/admin_finance_cubit.dart';
import '../cubit/admin_finance_state.dart';

class AdminTaxScreen extends StatelessWidget {
  final AdminFinanceCubit? cubit;
  final AdminAiService? adminAiService;

  const AdminTaxScreen({super.key, this.cubit, this.adminAiService});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminFinanceCubit>(
      create: (_) => (cubit ?? getIt<AdminFinanceCubit>())..loadTaxOverview(),
      child: _AdminTaxView(adminAiService: adminAiService),
    );
  }
}

class _AdminTaxView extends StatelessWidget {
  final AdminAiService? adminAiService;

  const _AdminTaxView({this.adminAiService});

  static const Color _brandGreen = Color(0xFF2F8000);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: BlocConsumer<AdminFinanceCubit, AdminFinanceState>(
        listener: (context, state) {
          if (state.successMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.successMessage!),
                backgroundColor: _brandGreen,
              ),
            );
          } else if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          final summary = state.taxOverview;
          final cs = Theme.of(context).colorScheme;
          return Scaffold(
            backgroundColor: cs.surface,
            appBar: AppBar(
              backgroundColor: _brandGreen,
              foregroundColor: Colors.white,
              iconTheme: const IconThemeData(color: Colors.white),
              actionsIconTheme: const IconThemeData(color: Colors.white),
              title: const Text(
                'Thu Thuế Gian Hàng',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'Phân tích thuế AI',
                  onPressed: summary == null
                      ? null
                      : () => _showTaxAiAnalysisSheet(context, state, summary),
                  icon: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: 'Xuất CSV',
                  onPressed: summary == null
                      ? null
                      : () async {
                          final result = await context
                              .read<AdminFinanceCubit>()
                              .exportTaxCsv();
                          if (result != null && context.mounted) {
                            _showCsvPreviewDialog(context, result.csvContent);
                          }
                        },
                  icon: const Icon(Icons.download_outlined, color: Colors.white),
                ),
              ],
              bottom: const TabBar(
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: [
                  Tab(text: 'Gian hàng trong tháng'),
                  Tab(text: 'Lịch sử hóa đơn'),
                ],
              ),
            ),
            body: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      _buildMonthAndKpi(context, state, summary),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildStallsList(context, state, summary),
                            _buildReceiptsList(context, summary),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildMonthAndKpi(
    BuildContext context,
    AdminFinanceState state,
    TaxOverviewSummaryEntity? summary,
  ) {
    final expected = summary?.totalExpected ?? 0;
    final collected = summary?.totalCollected ?? 0;
    final ratio = expected > 0 ? (collected / expected * 100) : 0;
    final months = _recentMonths();

    final cs = Theme.of(context).colorScheme;
    return Container(
      color: cs.surfaceContainerLowest,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Kỳ thu thuế:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
              DropdownButton<String>(
                value: months.contains(state.selectedMonth)
                    ? state.selectedMonth
                    : months.first,
                items: months
                    .map((m) => DropdownMenuItem(value: m, child: Text('Tháng $m')))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    context.read<AdminFinanceCubit>().loadTaxOverview(month: value);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kpiTile(
                  context,
                  'Phải thu',
                  _formatMoney(expected),
                  context.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  context,
                  'Đã thu',
                  _formatMoney(collected),
                  context.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  context,
                  'Hoàn thành',
                  '${ratio.toStringAsFixed(0)}%',
                  const Color(0xFF2563EB),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiTile(BuildContext context, String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.subtleCardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: context.inkSecondary)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildStallsList(
    BuildContext context,
    AdminFinanceState state,
    TaxOverviewSummaryEntity? summary,
  ) {
    final stalls = summary?.stalls ?? const [];
    if (stalls.isEmpty) {
      return const Center(child: Text('Không có gian hàng nào.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: stalls.length,
      itemBuilder: (context, index) {
        final stall = stalls[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${stall.stallCode} • ${stall.stallName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Chủ sạp: ${stall.ownerName} • ${stall.category}',
                        style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mức thuế: ${_formatMoney(stall.monthlyTax)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (stall.isPaid)
                  Chip(
                    label: const Text('Đã thu'),
                    backgroundColor: context.mintPillBg,
                    labelStyle: TextStyle(
                      color: context.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else
                  ElevatedButton(
                    onPressed: state.isSubmitting
                        ? null
                        : () => _showCollectDialog(context, stall),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandGreen,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Thu thuế'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReceiptsList(
    BuildContext context,
    TaxOverviewSummaryEntity? summary,
  ) {
    final receipts = summary?.receipts ?? const [];
    if (receipts.isEmpty) {
      return const Center(child: Text('Chưa có hóa đơn thu thuế nào trong tháng.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: receipts.length,
      itemBuilder: (context, index) {
        final r = receipts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: context.mintPillBg,
              child: Icon(Icons.receipt_long, color: context.colorScheme.primary),
            ),
            title: Text('${r.receiptId} • ${r.stallName}'),
            subtitle: Text('${r.ownerName} • ${r.paymentMethod}'),
            trailing: Text(
              _formatMoney(r.amount),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.colorScheme.primary,
              ),
            ),
            onTap: () => _showReceiptDetail(context, r),
          ),
        );
      },
    );
  }

  Future<void> _showCollectDialog(
    BuildContext context,
    StallTaxStatusEntity stall,
  ) async {
    String method = 'Tiền mặt';
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: Text('Thu thuế ${stall.stallName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Số tiền: ${_formatMoney(stall.monthlyTax)}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Hình thức thu',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Tiền mặt', child: Text('Tiền mặt')),
                  DropdownMenuItem(value: 'Chuyển khoản', child: Text('Chuyển khoản')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => method = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: _brandGreen),
              child: const Text('Xác nhận thu', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();

    if (confirmed == true && context.mounted) {
      await context.read<AdminFinanceCubit>().collectTax(
            stall: stall,
            paymentMethod: method,
            note: note,
          );
    }
  }

  void _showReceiptDetail(BuildContext context, TaxReceiptEntity r) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hóa đơn ${r.receiptId}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gian hàng: ${r.stallCode} - ${r.stallName}'),
            Text('Tiểu thương: ${r.ownerName}'),
            Text('Kỳ thuế: ${r.month}'),
            Text('Số tiền: ${_formatMoney(r.amount)}'),
            Text('Phương thức: ${r.paymentMethod}'),
            Text('Người thu: ${r.collectorName}'),
            if (r.note.isNotEmpty) Text('Ghi chú: ${r.note}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _showCsvPreviewDialog(BuildContext context, String csvContent) {
    final displayCsv = csvContent.startsWith('\uFEFF')
        ? csvContent.substring(1)
        : csvContent;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Báo cáo CSV thu thuế'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: SelectableText(
              displayCsv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _showTaxAiAnalysisSheet(
    BuildContext context,
    AdminFinanceState state,
    TaxOverviewSummaryEntity summary,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _TaxAiAnalysisSheet(
        month: state.selectedMonth,
        summary: summary,
        adminAiService: adminAiService,
      ),
    );
  }

  List<String> _recentMonths() {
    final now = DateTime.now();
    return List.generate(4, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}';
    });
  }
}

class _TaxAiAnalysisSheet extends StatefulWidget {
  final String month;
  final TaxOverviewSummaryEntity summary;
  final AdminAiService? adminAiService;

  const _TaxAiAnalysisSheet({
    required this.month,
    required this.summary,
    this.adminAiService,
  });

  @override
  State<_TaxAiAnalysisSheet> createState() => _TaxAiAnalysisSheetState();
}

class _TaxAiAnalysisSheetState extends State<_TaxAiAnalysisSheet> {
  bool _isLoading = true;
  AdminExecutiveSummaryResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _runAnalysis();
  }

  Future<void> _runAnalysis() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final service = widget.adminAiService ??
          (isDependencyRegistered<AdminAiService>()
              ? getIt<AdminAiService>()
              : AdminAiService());
      final unpaid = widget.summary.stalls.where((s) => !s.isPaid).toList();
      final res = await service.generateExecutiveSummary(
        marketName: 'Chợ DNGO',
        activeSellers: widget.summary.stalls.length,
        lockedSellers: 0,
        ordersToday: widget.summary.receipts.length,
        pendingApprovals: 0,
        openDisputes: 0,
        taxMonth: widget.month,
        taxExpected: widget.summary.totalExpected,
        taxCollected: widget.summary.totalCollected,
        unpaidStallCount: unpaid.length,
        unpaidStallNames:
            unpaid.map((s) => '${s.stallCode} (${s.stallName})').toList(),
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _result = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const violet = Color(0xFF7C3AED);
    final primary = context.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Phân tích thu thuế AI • Tháng ${widget.month}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cài đặt AI',
                  onPressed: () => showAiSettingsDialog(context),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('Gemini AI đang phân tích công nợ & tiến độ thuế...'),
                  ],
                ),
              )
            else if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      style: TextStyle(color: Colors.red.shade900),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _runAnalysis,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Thử lại'),
                        ),
                        TextButton(
                          onPressed: () => showAiSettingsDialog(context),
                          child: const Text('Cài đặt AI'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else if (_result != null) ...[
              Text(
                '${_result!.sourceLabel} • ${_result!.modelName}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _result!.headline,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              ..._result!.highlights.map(
                (h) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $h', style: TextStyle(color: primary)),
                ),
              ),
              if (_result!.risks.isNotEmpty) ...[
                const SizedBox(height: 6),
                ..._result!.risks.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '⚠ $r',
                      style: const TextStyle(
                        color: AppColors.accentOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              if (_result!.recommendedActions.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Hành động đề xuất:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                ..._result!.recommendedActions.asMap().entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('${e.key + 1}. ${e.value}'),
                      ),
                    ),
              ],
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Đóng'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatMoney(double value) {
  final formatted = value
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
  return '$formatted₫';
}
