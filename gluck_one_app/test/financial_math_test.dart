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
}
