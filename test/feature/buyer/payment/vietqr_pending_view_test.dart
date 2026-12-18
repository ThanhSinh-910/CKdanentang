import 'package:dngo/feature/buyer/payment/presentation/cubit/payment_cubit.dart';
import 'package:dngo/feature/buyer/payment/presentation/widgets/vietqr_pending_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'VietQrPendingView hiển thị đầy đủ thông tin và gọi đủ 3 nút hành động',
      (tester) async {
    var reopened = false;
    var confirmed = false;
    var viewedOrder = false;

    const pendingState = PaymentPendingVietQR(
      orderId: 'ORD_PENDING_01',
      amount: 150000,
      qrUrl: '',
      qrPayload: '000201010212',
      transferContent: 'DNGO PENDING01',
      bankLabel: 'MB Bank (VietQR)',
      accountNumber: '0901234567',
      accountName: 'DNGO MARKET',
      orderSummary: OrderSummary(
        customerName: 'Nguyễn Văn Mua',
        phoneNumber: '0912345678',
        deliveryAddress: '123 Hai Bà Trưng',
        estimatedDelivery: '2 giờ tới',
        items: [],
        subtotal: 138000,
        deliveryFee: 12000,
        total: 150000,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: VietQrPendingView(
            state: pendingState,
            onReopenQr: () => reopened = true,
            onConfirmTransferred: () => confirmed = true,
            onViewOrder: () => viewedOrder = true,
          ),
        ),
      ),
    );

    expect(find.text('Đơn hàng chờ chuyển khoản'), findsOneWidget);
    expect(find.text('Mở lại mã QR'), findsOneWidget);
    expect(find.text('Tôi đã chuyển khoản'), findsOneWidget);
    expect(find.text('Xem chi tiết đơn hàng'), findsOneWidget);

    await tester.tap(find.text('Mở lại mã QR'));
    await tester.pump();
    expect(reopened, isTrue);

    await tester.tap(find.text('Tôi đã chuyển khoản'));
    await tester.pump();
    expect(confirmed, isTrue);

    await tester.ensureVisible(find.text('Xem chi tiết đơn hàng'));
    await tester.tap(find.text('Xem chi tiết đơn hàng'));
    await tester.pump();
    expect(viewedOrder, isTrue);
  });
}
