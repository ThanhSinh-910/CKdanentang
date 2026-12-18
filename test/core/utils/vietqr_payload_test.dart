import 'package:dngo/core/utils/vietqr_payload.dart';
import 'package:dngo/feature/buyer/payment/presentation/widgets/vietqr_payment_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  group('VietQrPayload', () {
    test('crc16Ccitt tính đúng vector chuẩn 123456789 -> 0x29B1', () {
      expect(VietQrPayload.crc16Ccitt('123456789'), 0x29B1);
    });

    test('build tạo chuỗi EMVCo/NAPAS VietQR hợp lệ có số tiền và nội dung', () {
      final payload = VietQrPayload.build(
        bankBin: '970422',
        accountNo: '0901234567',
        amount: 150000,
        addInfo: 'DNGO DYWFGKGH',
      );

      expect(payload, startsWith('000201010212'));
      expect(payload, contains('0010A000000727'));
      expect(payload, contains('0006970422'));
      expect(payload, contains('01100901234567'));
      expect(payload, contains('0208QRIBFTTA'));
      expect(payload, contains('5303704'));
      expect(payload, contains('5406150000'));
      expect(payload, contains('5802VN'));
      expect(payload, contains('0813DNGO DYWFGKGH'));

      expect(payload.length, greaterThan(8));
      expect(
        payload.substring(payload.length - 8, payload.length - 4),
        '6304',
      );
      final bodyBeforeCrc = payload.substring(0, payload.length - 4);
      final expectedCrc = VietQrPayload.crc16Ccitt(bodyBeforeCrc)
          .toRadixString(16)
          .toUpperCase()
          .padLeft(4, '0');
      expect(payload.substring(payload.length - 4), expectedCrc);
    });

    test('build với amount = 0 dùng QR tĩnh 010211 và bỏ tag 54', () {
      final payload = VietQrPayload.build(
        bankBin: '970422',
        accountNo: '0901234567',
        amount: 0,
        addInfo: 'DNGO TEST',
      );

      expect(payload, contains('010211'));
      expect(payload.contains('530370454'), isFalse);
    });
  });

  group('showVietQrPaymentDialog widget', () {
    testWidgets('hiển thị QrImageView trong Dark Mode mà không lỗi',
        (tester) async {
      final payload = VietQrPayload.build(
        bankBin: '970422',
        accountNo: '0901234567',
        amount: 150000,
        addInfo: 'DNGO DYWFGKGH',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showVietQrPaymentDialog(
                      context,
                      orderId: 'ORD_TEST_01',
                      amount: 150000,
                      qrUrl: '',
                      qrPayload: payload,
                      transferContent: 'DNGO DYWFGKGH',
                      bankLabel: 'MB Bank (VietQR)',
                      accountNumber: '0901234567',
                      accountName: 'DNGO MARKET',
                      onConfirmTransferred: () {},
                    );
                  },
                  child: const Text('Mở QR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở QR'));
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Tôi đã chuyển khoản'), findsOneWidget);
    });
  });
}
