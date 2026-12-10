import 'package:fairtrail/domain/services/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseAmountMinor', () {
    test('whole and decimal amounts', () {
      expect(parseAmountMinor('12'), 1200);
      expect(parseAmountMinor('12.5'), 1250);
      expect(parseAmountMinor('12.50'), 1250);
      expect(parseAmountMinor('0.07'), 7);
      expect(parseAmountMinor('1,200.50'), 120050);
      expect(parseAmountMinor('  8 '), 800);
    });

    test('exactly representable where floating point is not', () {
      expect(parseAmountMinor('19.99'), 1999);
      expect(parseAmountMinor('0.29'), 29);
    });

    test('rejects invalid input', () {
      for (final bad in [
        '',
        'abc',
        '0',
        '0.00',
        '-5',
        '1.234',
        '1.2.3',
        '.5',
        r'$5',
      ]) {
        expect(parseAmountMinor(bad), isNull, reason: bad);
      }
    });
  });

  group('formatMinor', () {
    test('symbol, grouping and two decimals', () {
      expect(formatMinor(5000, 'USD'), r'$50.00');
      expect(formatMinor(120050, 'GBP'), '£1,200.50');
      expect(formatMinor(7, 'INR'), '₹0.07');
      expect(formatMinor(123456789, 'EUR'), '€1,234,567.89');
    });

    test('unknown currency falls back to its code', () {
      expect(formatMinor(100, 'CHF'), 'CHF 1.00');
    });
  });
}
