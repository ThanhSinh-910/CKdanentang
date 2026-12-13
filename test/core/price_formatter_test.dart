import 'package:dngo/core/utils/price_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PriceFormatter', () {
    test('parsePrice parses Vietnamese dot thousand-grouped strings correctly', () {
      expect(PriceFormatter.parsePrice('34.000đ'), 34000);
      expect(PriceFormatter.parsePrice('220.000đ'), 220000);
      expect(PriceFormatter.parsePrice('1.250.000đ'), 1250000);
      expect(PriceFormatter.parsePrice('10,000đ'), 10000);
      expect(PriceFormatter.parsePrice('34000.00'), 34000);
      expect(PriceFormatter.parsePrice('34000.0'), 34000);
      expect(PriceFormatter.parsePrice(''), isNull);
      expect(PriceFormatter.parsePrice(null), isNull);
    });

    test('formatPrice formats both string and numeric prices properly', () {
      expect(PriceFormatter.formatPrice('220.000đ'), '220.000đ');
      expect(PriceFormatter.formatPrice('34.000đ'), '34.000đ');
      expect(PriceFormatter.formatPrice(34000), '34.000đ');
      expect(PriceFormatter.formatPrice('34000.0'), '34.000đ');
      expect(PriceFormatter.formatPrice(0), '0đ');
    });
  });
}
