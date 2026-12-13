import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../cubit/admin_finance_cubit.dart';
import '../cubit/admin_finance_state.dart';

class AdminLedgerScreen extends StatelessWidget {
  final AdminFinanceCubit? cubit;

  const AdminLedgerScreen({super.key, this.cubit});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminFinanceCubit>(
      create: (_) => (cubit ?? getIt<AdminFinanceCubit>())..loadLedger(),
      child: const _AdminLedgerView(),
    );
  }
}

class _AdminLedgerView extends StatelessWidget {
  const _AdminLedgerView();

  static const Color _brandGreen = Color(0xFF2F8000);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminFinanceCubit, AdminFinanceState>(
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
        final entries = state.filteredLedger;
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: AppBar(
            backgroundColor: _brandGreen,
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white),
            actionsIconTheme: const IconThemeData(color: Colors.white),
            title: const Text(
              'Sổ Chợ & Thu Chi',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: state.isSubmitting
                ? null
                : () => _showAddEntryDialog(context),
            backgroundColor: _brandGreen,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Thêm bút toán'),
          ),
          body: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    _buildSummaryBar(state),
                    _buildFilterChips(context, state),
                    Expanded(
                      child: entries.isEmpty
                          ? const Center(
                              child: Text('Chưa có bút toán nào trong sổ chợ.'),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                              itemCount: entries.length,
                              itemBuilder: (context, index) {
                                final e = entries[index];
                                final color =
                                    e.isIncome ? _brandGreen : Colors.red;
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: color.withValues(alpha: 0.12),
                                      child: Icon(
                                        e.isIncome
                                            ? Icons.south_west
                                            : Icons.north_east,
                                        color: color,
                                      ),
                                    ),
                                    title: Text(
                                      e.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${e.category}${e.note.isNotEmpty ? ' • ${e.note}' : ''}',
                                    ),
                                    trailing: Text(
                                      '${e.isIncome ? '+' : '-'}${_formatMoney(e.amount)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildSummaryBar(AdminFinanceState state) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _box('Tổng thu', _formatMoney(state.totalIncome), _brandGreen),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _box('Tổng chi', _formatMoney(state.totalExpense), Colors.red),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _box(
              'Số dư ròng',
              _formatMoney(state.netBalance),
              const Color(0xFF2563EB),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context, AdminFinanceState state) {
    const filters = [
      (key: 'all', label: 'Tất cả'),
      (key: 'income', label: 'Khoản thu'),
      (key: 'expense', label: 'Khoản chi'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: filters.map((f) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f.label),
              selected: state.ledgerFilter == f.key,
              onSelected: (_) =>
                  context.read<AdminFinanceCubit>().setLedgerFilter(f.key),
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _showAddEntryDialog(BuildContext context) async {
    final titleController = TextEditingController();
    final categoryController = TextEditingController(text: 'Vận hành chợ');
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    bool isIncome = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: const Text('Thêm bút toán sổ chợ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Khoản thu')),
                    ButtonSegment(value: false, label: Text('Khoản chi')),
                  ],
                  selected: {isIncome},
                  onSelectionChanged: (s) => setState(() => isIncome = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung bút toán',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(
                    labelText: 'Phân loại',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số tiền (VNĐ)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: _brandGreen),
              child: const Text('Lưu', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    final title = titleController.text.trim();
    final category = categoryController.text.trim();
    final amount = double.tryParse(amountController.text.trim()) ?? 0;
    final note = noteController.text.trim();
    titleController.dispose();
    categoryController.dispose();
    amountController.dispose();
    noteController.dispose();

    if (confirmed == true && title.isNotEmpty && amount > 0 && context.mounted) {
      await context.read<AdminFinanceCubit>().addLedgerEntry(
            title: title,
            category: category.isEmpty ? 'Khác' : category,
            amount: amount,
            isIncome: isIncome,
            note: note,
          );
    }
  }
}

String _formatMoney(double value) {
  final formatted = value
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
  return '$formatted₫';
}
