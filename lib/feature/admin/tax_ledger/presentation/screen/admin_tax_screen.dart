import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../domain/entities/market_finance_entities.dart';
import '../cubit/admin_finance_cubit.dart';
import '../cubit/admin_finance_state.dart';

class AdminTaxScreen extends StatelessWidget {
  final AdminFinanceCubit? cubit;

  const AdminTaxScreen({super.key, this.cubit});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminFinanceCubit>(
      create: (_) => (cubit ?? getIt<AdminFinanceCubit>())..loadTaxOverview(),
      child: const _AdminTaxView(),
    );
  }
}

class _AdminTaxView extends StatelessWidget {
  const _AdminTaxView();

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

  List<String> _recentMonths() {
    final now = DateTime.now();
    return List.generate(4, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}';
    });
  }
}

String _formatMoney(double value) {
  final formatted = value
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
  return '$formatted₫';
}
