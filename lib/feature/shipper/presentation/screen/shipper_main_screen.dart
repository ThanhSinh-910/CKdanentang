import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/config/route_name.dart';
import '../../../../core/dependency/injection.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/auth/auth_service.dart';
import '../../../../core/services/cloud_image_upload_service.dart';
import '../../../../core/services/geocoding_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/status_formatter.dart';
import '../../../../core/widgets/order_timeline_widget.dart';
import '../../../../core/widgets/smart_image.dart';
import '../../../../core/widgets/theme_mode_selector.dart';
import '../../../auth/domain/usecases/logout_usecase.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/shipper_entities.dart';
import '../cubit/shipper_cubit.dart';
import '../cubit/shipper_state.dart';

class ShipperMainScreen extends StatelessWidget {
  final ShipperCubit? cubit;
  final int initialTab;

  const ShipperMainScreen({
    super.key,
    this.cubit,
    this.initialTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ShipperCubit>(
      create: (_) {
        final instance = cubit ?? getIt<ShipperCubit>();
        if (initialTab > 0) instance.selectTab(initialTab);
        return instance..loadDashboard();
      },
      child: const _ShipperMainView(),
    );
  }
}

class _ShipperMainView extends StatelessWidget {
  const _ShipperMainView();

  static const Color _brandGreen = AppColors.primaryLight;
  static const List<({String id, String name})> _markets = [
    (id: 'ALL', name: 'Tất cả chợ'),
    (id: 'C01', name: 'Chợ Bến Thành'),
    (id: 'DN01', name: 'Chợ Hàn'),
    (id: 'DN02', name: 'Chợ Bắc Mỹ An'),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ShipperCubit, ShipperState>(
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
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: cs.surface,
          appBar: AppBar(
            backgroundColor: state.isOnline
                ? AppColors.forestDeep
                : const Color(0xFF334155),
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white),
            actionsIconTheme: const IconThemeData(color: Colors.white),
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Shipper / Đối tác giao hàng',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  switch (state.selectedTab) {
                    0 => 'Đơn chờ nhận',
                    1 => 'Đơn đang giao (${state.activeOrders.length})',
                    _ => 'Ví & Đối soát COD',
                  },
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: InkWell(
                  onTap: () =>
                      context.read<ShipperCubit>().toggleOnlineStatus(),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: state.isOnline
                          ? Colors.white.withValues(alpha: 0.2)
                          : Colors.amber.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: state.isOnline
                                ? const Color(0xFF86EFAC)
                                : Colors.amberAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          state.isOnline ? 'Trực tuyến' : 'Nghỉ ca',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Làm mới',
                onPressed: () => context.read<ShipperCubit>().loadDashboard(),
                icon: const Icon(Icons.refresh),
              ),
              const ThemeModeActionButton(iconColor: Colors.white),
              IconButton(
                tooltip: 'Đăng xuất',
                onPressed: () => _handleLogout(context),
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : IndexedStack(
                  index: state.selectedTab,
                  children: [
                    _buildAvailableTab(context, state),
                    _buildActiveTab(context, state),
                    _buildWalletTab(context, state),
                  ],
                ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: state.selectedTab,
            selectedItemColor: _brandGreen,
            onTap: (index) => context.read<ShipperCubit>().selectTab(index),
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.assignment_outlined),
                label: 'Nhận đơn',
              ),
              BottomNavigationBarItem(
                icon: Badge(
                  isLabelVisible: state.activeOrders.isNotEmpty,
                  label: Text('${state.activeOrders.length}'),
                  child: const Icon(Icons.delivery_dining),
                ),
                label: 'Đang giao',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.account_balance_wallet_outlined),
                label: 'Ví & COD',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvailableTab(BuildContext context, ShipperState state) {
    final wallet = state.walletSummary;
    return Column(
      children: [
        // Figma 061 • Shipper Header Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: state.isOnline
                  ? const [AppColors.forestDeep, AppColors.primaryLight]
                  : const [Color(0xFF334155), Color(0xFF475569)],
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(24),
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: context.mintPillBg,
                      child: Icon(
                        Icons.location_on_outlined,
                        color: context.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _markets
                                .firstWhere(
                                  (m) => m.id == state.selectedMarketId,
                                  orElse: () => _markets.first,
                                )
                                .name,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: context.inkPrimary,
                            ),
                          ),
                          Text(
                            'Hải Châu, Đà Nẵng',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: state.isOnline
                            ? context.mintPillBg
                            : context.amberPillBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        state.isOnline ? 'Đang nhận đơn' : 'Đang nghỉ ca',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: state.isOnline
                              ? context.colorScheme.primary
                              : context.amberPillInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _driverBannerStat(
                      'Thu nhập ship',
                      _currency(wallet?.totalEarnings ?? 0),
                      Icons.payments_outlined,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _driverBannerStat(
                      'Đơn đã giao',
                      '${wallet?.deliveredCount ?? 0} đơn',
                      Icons.check_circle_outline,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _driverBannerStat(
                      'Đánh giá',
                      '4.9 / 5',
                      Icons.star_outline_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: _markets.map((m) {
              final selected = state.selectedMarketId == m.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(m.name),
                  selected: selected,
                  selectedColor: context.mintPillBg,
                  backgroundColor: context.cardBg,
                  checkmarkColor: context.colorScheme.primary,
                  labelStyle: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? context.colorScheme.primary : context.inkPrimary,
                  ),
                  side: BorderSide(
                    color: selected ? context.colorScheme.primary : context.subtleBorder,
                  ),
                  onSelected: (_) =>
                      context.read<ShipperCubit>().selectMarket(m.id),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: !state.isOnline
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: context.subtleCardBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.bedtime_outlined,
                            size: 34,
                            color: context.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Bạn đang ở chế độ Nghỉ ca',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: context.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bật Trực tuyến để tiếp tục nhận đơn giao quanh chợ gần nhất.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.inkSecondary),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () =>
                              context.read<ShipperCubit>().toggleOnlineStatus(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _brandGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.power_settings_new_rounded),
                          label: const Text('Bật Trực tuyến ngay'),
                        ),
                      ],
                    ),
                  ),
                )
              : state.availableOrders.isEmpty
                  ? const Center(
                      child: Text(
                        'Hiện chưa có đơn hàng mới tại khu vực này.',
                        style: TextStyle(color: Color(0xFF6B7280)),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          context.read<ShipperCubit>().loadDashboard(),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: state.availableOrders.length,
                        itemBuilder: (context, index) {
                          final order = state.availableOrders[index];
                          return _AvailableOrderCard(
                            order: order,
                            isSubmitting: state.isSubmitting,
                            onAccept: () => context
                                .read<ShipperCubit>()
                                .acceptOrder(order.orderId),
                            onCallBuyer: () => _callPhone(order.buyerPhone),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _driverBannerStat(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: const Color(0xFFD1FAE5)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFFD1FAE5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab(BuildContext context, ShipperState state) {
    if (state.activeOrders.isEmpty) {
      return const Center(
        child: Text(
          'Bạn chưa nhận đơn giao nào. Hãy chuyển sang tab Nhận đơn.',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: state.activeOrders.length,
      itemBuilder: (context, index) {
        final order = state.activeOrders[index];
        final isTrackingThis =
            state.isLiveGpsEnabled && state.trackingOrderId == order.orderId;
        return _ActiveOrderCard(
          order: order,
          isSubmitting: state.isSubmitting,
          isLiveGpsTracking: isTrackingThis,
          onToggleStall: (stallId) => context
              .read<ShipperCubit>()
              .markStallPickedUp(order.orderId, stallId),
          onStartShipping: () =>
              context.read<ShipperCubit>().startShipping(order.orderId),
          onComplete: () => _showCompleteDialog(context, order),
          onReportIssue: () => _showIssueDialog(context, order),
          onShowTimeline: () => _showTimelineModal(context, order),
          onOpenMaps: () => _openDirections(order),
          onCallBuyer: () => _callPhone(order.buyerPhone),
          onUpdateGps: () =>
              context.read<ShipperCubit>().updateShipperGpsFromDevice(order),
          onToggleLiveGps: () =>
              context.read<ShipperCubit>().toggleLiveGpsTracking(order),
        );
      },
    );
  }

  Widget _buildWalletTab(BuildContext context, ShipperState state) {
    final wallet = state.walletSummary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _kpiBox(
                context,
                'Đơn đã giao',
                '${wallet?.deliveredCount ?? 0}',
                Icons.check_circle_outline,
                _brandGreen,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _kpiBox(
                context,
                'Thu nhập phí ship',
                _currency(wallet?.totalEarnings ?? 0),
                Icons.payments_outlined,
                const Color(0xFF2563EB),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tiền thu hộ (COD)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('COD đang giữ chờ đối soát:'),
                    Text(
                      _currency(wallet?.pendingCodAmount ?? 0),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('COD đã đối soát:'),
                    Text(
                      _currency(wallet?.settledCodAmount ?? 0),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _brandGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: (wallet?.pendingCodAmount ?? 0) > 0 &&
                            !state.isSubmitting
                        ? () => _showSettleCodDialog(
                              context,
                              wallet!.pendingCodAmount,
                            )
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandGreen,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Xác nhận đối soát COD'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Lịch sử đối soát COD',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if ((wallet?.settlements ?? const []).isEmpty)
          const Text(
            'Chưa có phiếu đối soát COD nào.',
            style: TextStyle(color: Color(0xFF6B7280)),
          )
        else
          ...wallet!.settlements.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const Icon(Icons.verified, color: _brandGreen),
                title: Text(
                  '${_currency(s.amount)} • ${s.orderIds.length} đơn',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${s.note.isNotEmpty ? '${s.note} • ' : ''}${s.createdAt.day.toString().padLeft(2, '0')}/${s.createdAt.month.toString().padLeft(2, '0')}/${s.createdAt.year}',
                ),
                trailing: Chip(
                  label: Text(
                    StatusFormatter.formatOrderStatus(s.status),
                    style: TextStyle(
                      fontSize: 11,
                      color: context.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: context.mintPillBg,
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Lịch sử giao hàng gần đây',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (state.historyOrders.isEmpty)
          const Text(
            'Chưa có đơn hàng hoàn tất.',
            style: TextStyle(color: Color(0xFF6B7280)),
          )
        else
          ...state.historyOrders.map(
            (o) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${o.orderId} • ${o.buyerName}'),
                subtitle: Text(
                  '${StatusFormatter.formatOrderStatus(o.status)} • Phí ship: ${_currency(o.deliveryFee)}',
                ),
                trailing: Text(
                  _currency(o.totalAmount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () => _showTimelineModal(context, o),
              ),
            ),
          ),
      ],
    );
  }

  Widget _kpiBox(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: context.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: context.inkSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _showCompleteDialog(
    BuildContext context,
    ShipperOrderEntity order,
  ) async {
    bool codCollected = order.isCod;
    String? proofUrl;
    bool isUploadingProof = false;
    final noteController = TextEditingController();
    final picker = ImagePicker();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: const Text('Hoàn tất giao hàng'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đơn hàng: ${order.orderId}'),
                if (order.isCod) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: codCollected,
                    onChanged: (v) => setState(() => codCollected = v ?? true),
                    title: Text('Đã thu tiền mặt COD ${_currency(order.totalAmount)}'),
                  ),
                ],
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: isUploadingProof
                      ? null
                      : () async {
                          final picked = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 70,
                            maxWidth: 960,
                          );
                          if (picked == null) return;
                          setState(() => isUploadingProof = true);
                          try {
                            final uploader =
                                isDependencyRegistered<CloudImageUploadService>()
                                    ? getIt<CloudImageUploadService>()
                                    : CloudImageUploadService();
                            final uploaded = await uploader.uploadSingleImage(
                              picked,
                              folder: 'dngo_proof',
                            );
                            setState(() {
                              proofUrl = uploaded;
                              isUploadingProof = false;
                            });
                          } catch (_) {
                            setState(() => isUploadingProof = false);
                          }
                        },
                  icon: isUploadingProof
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.camera_alt_outlined, size: 18),
                  label: Text(
                    proofUrl == null
                        ? 'Đính kèm ảnh bằng chứng giao hàng'
                        : 'Đã đính kèm ảnh (Đổi ảnh)',
                  ),
                ),
                if (proofUrl != null && proofUrl!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SmartImage(
                    source: proofUrl,
                    height: 100,
                    width: double.infinity,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú giao hàng (tuỳ chọn)',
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
              onPressed: isUploadingProof
                  ? null
                  : () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: _brandGreen),
              child: const Text('Xác nhận', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<ShipperCubit>().completeDelivery(
            orderId: order.orderId,
            codCollected: codCollected,
            note: noteController.text.trim(),
            proofImageUrl: proofUrl,
          );
    }
    noteController.dispose();
  }

  Future<void> _showIssueDialog(
    BuildContext context,
    ShipperOrderEntity order,
  ) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Báo cáo sự cố giao hàng'),
        content: TextField(
          controller: reasonController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Ví dụ: Khách không nghe máy, sai địa chỉ...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Đóng'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Gửi báo cáo', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed == true && reason.isNotEmpty && context.mounted) {
      await context.read<ShipperCubit>().reportIssue(
            orderId: order.orderId,
            reason: reason,
          );
    }
  }

  void _showTimelineModal(BuildContext context, ShipperOrderEntity order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Hành trình đơn ${order.orderId}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 6),
            OrderTimelineWidget(
              events: order.timeline,
              title: 'Chi tiết mốc thời gian',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSettleCodDialog(BuildContext context, double amount) async {
    final noteController = TextEditingController(text: 'Đối soát cuối ca');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Xác nhận đối soát COD'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Số tiền đối soát: ${_currency(amount)}'),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đối soát',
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
            style: ElevatedButton.styleFrom(
              backgroundColor: _brandGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed == true && context.mounted) {
      await context.read<ShipperCubit>().submitCodSettlement(
            note: note.isNotEmpty ? note : 'Đối soát cuối ca',
          );
    }
  }

  Future<void> _openDirections(ShipperOrderEntity order) async {
    final url = GeocodingService.buildGoogleMapsDirUrl(
      lat: order.deliveryLat,
      lng: order.deliveryLng,
      fallbackAddress: order.deliveryAddress,
    );
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d\+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (isDependencyRegistered<LogoutUseCase>()) {
      await getIt<LogoutUseCase>()(const NoParams());
    } else if (isDependencyRegistered<AuthService>()) {
      await getIt<AuthService>().logout();
    }
    if (context.mounted) {
      AppRouter.navigateAndRemoveUntil(context, RouteName.login);
    }
  }
}

class _AvailableOrderCard extends StatelessWidget {
  final ShipperOrderEntity order;
  final bool isSubmitting;
  final VoidCallback onAccept;
  final VoidCallback onCallBuyer;

  const _AvailableOrderCard({
    required this.order,
    required this.isSubmitting,
    required this.onAccept,
    required this.onCallBuyer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.subtleBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDarkMode ? 0.22 : 0.04),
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
              Expanded(
                child: Text(
                  order.orderId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: context.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: context.amberPillBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Phí ship ${_currency(order.deliveryFee)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: context.amberPillInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Tuyến lấy hàng -> giao hàng kiểu GrabDriver
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  const Icon(
                    Icons.circle,
                    size: 12,
                    color: AppColors.accentOrange,
                  ),
                  Container(
                    width: 2,
                    height: 22,
                    color: context.subtleBorder,
                  ),
                  const Icon(
                    Icons.location_on,
                    size: 16,
                    color: Color(0xFFDC2626),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lấy hàng: ${order.marketName} (${order.stallIds.length} sạp)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: context.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Giao tới: ${order.deliveryAddress}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Khách: ${order.buyerName}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: context.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: order.isCod
                      ? context.amberPillBg
                      : context.mintPillBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  order.isCod
                      ? 'Thu COD ${_currency(order.totalAmount)}'
                      : 'Đã trả online',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: order.isCod
                        ? context.amberPillInk
                        : context.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: onCallBuyer,
                tooltip: 'Gọi khách',
                icon: const Icon(
                  Icons.phone_in_talk_rounded,
                  size: 19,
                  color: AppColors.primaryLight,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isSubmitting ? null : onAccept,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text(
                'Nhận đơn giao',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveOrderCard extends StatelessWidget {
  final ShipperOrderEntity order;
  final bool isSubmitting;
  final bool isLiveGpsTracking;
  final ValueChanged<String> onToggleStall;
  final VoidCallback onStartShipping;
  final VoidCallback onComplete;
  final VoidCallback onReportIssue;
  final VoidCallback onShowTimeline;
  final VoidCallback onOpenMaps;
  final VoidCallback onCallBuyer;
  final VoidCallback onUpdateGps;
  final VoidCallback onToggleLiveGps;

  const _ActiveOrderCard({
    required this.order,
    required this.isSubmitting,
    this.isLiveGpsTracking = false,
    required this.onToggleStall,
    required this.onStartShipping,
    required this.onComplete,
    required this.onReportIssue,
    required this.onShowTimeline,
    required this.onOpenMaps,
    required this.onCallBuyer,
    required this.onUpdateGps,
    required this.onToggleLiveGps,
  });

  @override
  Widget build(BuildContext context) {
    final totalStalls = order.stallIds.length;
    final pickedCount = order.pickedUpStallIds.length;
    final progress = totalStalls > 0 ? pickedCount / totalStalls : 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  order.orderId,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: context.inkPrimary,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: context.amberPillBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    StatusFormatter.formatOrderStatus(order.status),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: context.amberPillInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Khách: ${order.buyerName} (${order.buyerPhone})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: onCallBuyer,
                  tooltip: 'Gọi khách',
                  icon: const Icon(
                    Icons.phone_in_talk_rounded,
                    color: AppColors.primaryLight,
                    size: 20,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text('Địa chỉ: ${order.deliveryAddress}'),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tiến độ gom hàng tại sạp:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Text(
                  '$pickedCount/$totalStalls sạp',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: AppColors.primaryLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: context.mintPillBg,
                valueColor: AlwaysStoppedAnimation<Color>(context.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 4),
            ...order.stallIds.map((stallId) {
              final picked = order.pickedUpStallIds.contains(stallId);
              final stallName = order.items
                  .where((i) => i.stallId == stallId)
                  .map((i) => i.stallName)
                  .firstOrNull;
              return CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: picked,
                onChanged: isSubmitting || picked
                    ? null
                    : (_) => onToggleStall(stallId),
                title: Text(stallName ?? 'Gian hàng $stallId'),
              );
            }),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onOpenMaps,
                  icon: const Icon(Icons.directions_outlined, size: 18),
                  label: Text(
                    order.deliveryLat != null && order.deliveryLng != null
                        ? 'Google Maps (GPS)'
                        : 'Chỉ đường',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onShowTimeline,
                  icon: const Icon(Icons.timeline_rounded, size: 18),
                  label: const Text('Hành trình'),
                ),
                OutlinedButton.icon(
                  onPressed: isSubmitting ? null : onUpdateGps,
                  icon: const Icon(Icons.my_location_outlined, size: 18),
                  label: const Text('Cập nhật GPS'),
                ),
                if (order.status == 'dang_giao')
                  ActionChip(
                    avatar: Icon(
                      isLiveGpsTracking
                          ? Icons.sensors_rounded
                          : Icons.gps_fixed_rounded,
                      size: 16,
                      color: isLiveGpsTracking
                          ? Colors.white
                          : const Color(0xFF2F8000),
                    ),
                    label: Text(
                      isLiveGpsTracking
                          ? 'Đang phát GPS'
                          : 'Phát GPS trực tiếp',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isLiveGpsTracking
                            ? Colors.white
                            : const Color(0xFF2F8000),
                      ),
                    ),
                    backgroundColor: isLiveGpsTracking
                        ? const Color(0xFF2F8000)
                        : const Color(0xFFDCFCE7),
                    onPressed: isSubmitting ? null : onToggleLiveGps,
                  ),
                if (order.status != 'dang_giao')
                  ElevatedButton(
                    onPressed:
                        isSubmitting || !order.allStallsPickedUp ? null : onStartShipping,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Bắt đầu giao'),
                  ),
                if (order.status == 'dang_giao' || order.allStallsPickedUp)
                  ElevatedButton(
                    onPressed: isSubmitting ? null : onComplete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2F8000),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Hoàn tất giao hàng'),
                  ),
                TextButton(
                  onPressed: isSubmitting ? null : onReportIssue,
                  child: const Text(
                    'Báo sự cố',
                    style: TextStyle(color: Colors.red),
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

String _currency(double value) {
  final formatted = value
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
  return '$formatted₫';
}
