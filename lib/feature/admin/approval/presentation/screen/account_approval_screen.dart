import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../domain/entities/pending_account_entity.dart';
import '../cubit/account_approval_cubit.dart';

class AccountApprovalScreen extends StatelessWidget {
  const AccountApprovalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<AccountApprovalCubit>()..loadPendingAccounts(),
      child: const _AccountApprovalView(),
    );
  }
}

class _AccountApprovalView extends StatelessWidget {
  const _AccountApprovalView();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: const Text('Duyệt tài khoản'),
        backgroundColor: cs.surfaceContainerLowest,
        foregroundColor: cs.onSurface,
        elevation: 0.5,
      ),
      body: BlocConsumer<AccountApprovalCubit, AccountApprovalState>(
        listener: (context, state) {
          if (state is AccountApprovalLoaded && state.actionMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.actionMessage!),
                backgroundColor:
                    state.actionIsError ? Colors.red : const Color(0xFF00B40F),
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is AccountApprovalLoading || state is AccountApprovalInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is AccountApprovalError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 56, color: Colors.red),
                    const SizedBox(height: 12),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => context
                          .read<AccountApprovalCubit>()
                          .loadPendingAccounts(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (state is AccountApprovalLoaded) {
            return RefreshIndicator(
              onRefresh: () =>
                  context.read<AccountApprovalCubit>().loadPendingAccounts(),
              child: state.accounts.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 140),
                        Icon(
                          Icons.verified_user_outlined,
                          size: 64,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Center(
                          child: Text(
                            'Không có tài khoản chờ duyệt',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.black54,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: state.accounts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final account = state.accounts[index];
                        final isProcessing = state.processingUid == account.uid;
                        return _PendingAccountCard(
                          account: account,
                          isProcessing: isProcessing,
                          onApprove: () => _confirmAction(
                            context,
                            title: 'Xác nhận duyệt tài khoản',
                            content:
                                'Cho phép "${account.fullName}" (${account.roleLabel}) đăng nhập và hoạt động?',
                            confirmLabel: 'Duyệt',
                            confirmColor: const Color(0xFF00B40F),
                            onConfirmed: () => context
                                .read<AccountApprovalCubit>()
                                .approve(account.uid),
                          ),
                          onReject: () => _confirmAction(
                            context,
                            title: 'Xác nhận từ chối',
                            content:
                                'Từ chối yêu cầu ${account.roleLabel} của "${account.fullName}" và chuyển tài khoản về Người mua?',
                            confirmLabel: 'Từ chối',
                            confirmColor: Colors.red,
                            onConfirmed: () => context
                                .read<AccountApprovalCubit>()
                                .reject(account.uid),
                          ),
                        );
                      },
                    ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String content,
    required String confirmLabel,
    required Color confirmColor,
    required VoidCallback onConfirmed,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onConfirmed();
    }
  }
}

class _PendingAccountCard extends StatelessWidget {
  final PendingAccountEntity account;
  final bool isProcessing;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PendingAccountCard({
    required this.account,
    required this.isProcessing,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isSeller = account.role == 'nguoi_ban';
    final badgeColor = isSeller ? const Color(0xFF0272BA) : const Color(0xFFE67E22);

    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    account.fullName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    account.roleLabel,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tài khoản: ${account.username}',
              style: const TextStyle(color: Colors.black54, fontSize: 14),
            ),
            if (account.phone.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'SĐT: ${account.phone}',
                style: const TextStyle(color: Colors.black54, fontSize: 14),
              ),
            ],
            if (isSeller &&
                account.stallName != null &&
                account.stallName!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Gian hàng đề xuất: ${account.stallName}',
                style: const TextStyle(
                  color: Color(0xFF064E3B),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              'Khu vực chợ: ${account.marketName}',
              style: const TextStyle(color: Colors.black54, fontSize: 13.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isProcessing ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    child: const Text('Từ chối'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isProcessing ? null : onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00B40F),
                      foregroundColor: Colors.white,
                    ),
                    child: isProcessing
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Duyệt'),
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
