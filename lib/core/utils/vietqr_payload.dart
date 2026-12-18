import 'dart:convert';

class VietQrConfig {
  static const bankBin = String.fromEnvironment(
    'VIETQR_BANK_BIN',
    defaultValue: '970422',
  ); // MB Bank
  static const accountNo = String.fromEnvironment(
    'VIETQR_ACCOUNT_NO',
    defaultValue: '0901234567',
  );
  static const accountName = String.fromEnvironment(
    'VIETQR_ACCOUNT_NAME',
    defaultValue: 'DNGO MARKET',
  );
}

class VietQrPayload {
  static String _tlv(String id, String value) =>
      '$id${value.length.toString().padLeft(2, '0')}$value';

  static int crc16Ccitt(String data) {
    // CRC-16/CCITT-FALSE: poly 0x1021, init 0xFFFF, trên utf8 bytes
    var crc = 0xFFFF;
    for (final b in utf8.encode(data)) {
      crc ^= b << 8;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) : (crc << 1);
        crc &= 0xFFFF;
      }
    }
    return crc;
  }

  static String build({
    required String bankBin,
    required String accountNo,
    int amount = 0,
    String addInfo = '',
  }) {
    final beneficiary = _tlv('00', bankBin) + _tlv('01', accountNo);
    final merchant = _tlv('00', 'A000000727') +
        _tlv('01', beneficiary) +
        _tlv('02', 'QRIBFTTA');
    final b = StringBuffer()
      ..write(_tlv('00', '01'))
      ..write(_tlv('01', amount > 0 ? '12' : '11'))
      ..write(_tlv('38', merchant))
      ..write(_tlv('53', '704'));
    if (amount > 0) b.write(_tlv('54', amount.toString()));
    b.write(_tlv('58', 'VN'));
    final info = _sanitize(addInfo);
    if (info.isNotEmpty) b.write(_tlv('62', _tlv('08', info)));
    b.write('6304');
    final s = b.toString();
    return s + crc16Ccitt(s).toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  // chỉ giữ A-Z a-z 0-9 và khoảng trắng, tối đa 25 ký tự (nội dung CK an toàn cho mọi ngân hàng)
  static String _sanitize(String v) {
    final c = v.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim();
    return c.length > 25 ? c.substring(0, 25) : c;
  }
}
