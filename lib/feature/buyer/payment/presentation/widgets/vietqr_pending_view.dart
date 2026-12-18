import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../cubit/payment_cubit.dart';

/// Màn hình chờ khi người dùng tạm đóng dialog VietQR ("Để sau").
class VietQrPendingView extends StatelessWidget {
  final PaymentPendingVietQR state;
  final VoidCallback onReopenQr;
  final VoidCallback onConfirmTransferred;
  final VoidCallback onViewOrder;

  const VietQrPendingView({
    super.key,
    required this.state,
    required this.onReopenQr,
    required this.onConfirmTransferred,
    required this.onViewOrder,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: context.mintPillBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: AppColors.primaryLight,
              size: 46,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Đơn hàng chờ chuyển khoản',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.inkPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Đơn đã được tạo. Hãy quét mã QR hoặc chuyển khoản theo thông tin dưới đây, sau đó bấm "Tôi đã chuyển khoản".',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: context.inkSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.subtleBorder),
            ),
            child: Column(
              children: [
                Text(
                  'Mã đơn hàng: ${state.orderId}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  PriceFormatter.formatPrice(state.amount),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentOrange,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Nội dung CK: ${state.transferContent}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'STK: ${state.accountNumber} • ${state.bankLabel}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: onReopenQr,
              icon: const Icon(Icons.qr_code_2_rounded),
              label: const Text('Mở lại mã QR'),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: onConfirmTransferred,
              icon: const Icon(Icons.check_circle, color: Colors.white),
              label: const Text(
                'Tôi đã chuyển khoản',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: onViewOrder,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Xem chi tiết đơn hàng'),
            ),
          ),
        ],
      ),
    );
  }
}
