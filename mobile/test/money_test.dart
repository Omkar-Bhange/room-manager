import 'package:flutter_test/flutter_test.dart';
import 'package:room_manager/core/utils/money.dart';

void main() {
  group('Money helpers', () {
    test('formats paise into Indian rupee notation', () {
      expect(Money.formatPaise(150000), '₹1,500.00');
      expect(Money.formatPaise(900000), '₹9,000.00');
      expect(Money.formatPaise(0), '₹0.00');
      expect(Money.formatPaise(150000, showPlusSign: true), '+₹1,500.00');
      expect(Money.formatPaise(-50000), '-₹500.00');
    });

    test('parses rupee inputs cleanly into integer paise', () {
      expect(Money.parseRupeesToPaise('1500'), 150000);
      expect(Money.parseRupeesToPaise('1,500.50'), 150050);
      expect(Money.parseRupeesToPaise('₹90.5'), 9050);
      expect(Money.parseRupeesToPaise('-250', allowNegative: true), -25000);
      expect(Money.parseRupeesToPaise('-250'), isNull);
      expect(Money.parseRupeesToPaise('12.345'), isNull);
      expect(Money.parseRupeesToPaise('abc'), isNull);
    });
  });
}
