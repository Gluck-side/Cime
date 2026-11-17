import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/main.dart';

void main() {
  group('calculateLineTotal', () {
    test('calculates whole unit quantities in FCFA', () {
      expect(calculateLineTotal(2000, 350), 700);
    });

    test('uses backend integer truncation for fractional quantities', () {
      expect(calculateLineTotal(1500, 350), 525);
      expect(calculateLineTotal(1, 100), 0);
    });
  });

  group('sale total and balance preview', () {
    test('shows the total and remaining debt for a partial payment', () {
      const total = 6 * 25000;
      expect(calculateLineTotal(6000, 25000), total);
      expect(calculateRemainingSaleBalance(total, 80000), 70000);
    });

    test('shows no remaining balance when the sale is fully paid', () {
      const total = 6 * 25000;
      expect(calculateRemainingSaleBalance(total, total), 0);
    });
  });
}
