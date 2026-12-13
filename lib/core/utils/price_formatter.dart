import 'package:intl/intl.dart';

/// Utility class để format giá tiền
class PriceFormatter {
  /// Format số thành chuỗi với dấu phẩy ngăn cách hàng nghìn
  /// VD: 10000 -> "10,000"
  static String formatNumber(num number) {
    final formatter = NumberFormat('#,###', 'vi_VN');
    return formatter.format(number);
  }

  /// Format giá từ string hoặc number
  /// VD: "10000" -> "10.000đ"
  /// VD: "34.000đ" -> "34.000đ"
  /// VD: 10000 -> "10.000đ"
  static String formatPrice(dynamic price) {
    if (price == null) return '0đ';

    if (price is String) {
      final number = parsePrice(price);
      if (number == null || number <= 0) return '0đ';
      return '${formatNumber(number)}đ';
    }

    if (price is num) {
      if (price <= 0) return '0đ';
      return '${formatNumber(price)}đ';
    }

    return '0đ';
  }

  /// Format giá với đơn vị
  /// VD: 10000, "kg" -> "10.000đ/kg"
  static String formatPriceWithUnit(dynamic price, String? unit) {
    final formattedPrice = formatPrice(price);
    if (formattedPrice == '0đ') return formattedPrice;
    if (unit == null || unit.isEmpty) return formattedPrice;
    return '$formattedPrice/$unit';
  }

  /// Parse giá từ string về number, hỗ trợ dấu ngăn cách hàng nghìn '.' (vi_VN)
  /// hoặc ',' (en_US) và số thập phân từ server (VD: "34000.00", "34.000đ", "1,250,000đ").
  static double? parsePrice(String? priceString) {
    if (priceString == null || priceString.isEmpty) return null;

    var cleaned = priceString.replaceAll(RegExp(r'[^\d.,]'), '');
    if (cleaned.isEmpty) return null;

    final hasDot = cleaned.contains('.');
    final hasComma = cleaned.contains(',');

    if (hasDot && hasComma) {
      final lastDot = cleaned.lastIndexOf('.');
      final lastComma = cleaned.lastIndexOf(',');
      final sepIdx = lastDot > lastComma ? lastDot : lastComma;
      final tail = cleaned.substring(sepIdx + 1);
      if (tail.length <= 2 && tail.isNotEmpty) {
        final intPart = cleaned.substring(0, sepIdx).replaceAll(RegExp(r'[.,]'), '');
        cleaned = '$intPart.$tail';
      } else {
        cleaned = cleaned.replaceAll(RegExp(r'[.,]'), '');
      }
    } else if (hasDot) {
      final dotCount = '.'.allMatches(cleaned).length;
      final isThousandGrouped = RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(cleaned);
      if (dotCount > 1 || isThousandGrouped) {
        cleaned = cleaned.replaceAll('.', '');
      }
    } else if (hasComma) {
      final commaCount = ','.allMatches(cleaned).length;
      final isThousandGrouped = RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(cleaned);
      if (commaCount > 1 || isThousandGrouped) {
        cleaned = cleaned.replaceAll(',', '');
      } else {
        cleaned = cleaned.replaceAll(',', '.');
      }
    }

    return double.tryParse(cleaned);
  }
}
