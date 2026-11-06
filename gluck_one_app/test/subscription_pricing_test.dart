import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/subscription_pricing.dart';

void main() {
  test('monthly plan quotes scale by the number of months', () {
    expect(subscriptionAmount({'monthly_price': 3000}, 3), 9000);
  });

  test('annual plan charges once for twelve months', () {
    expect(
        subscriptionAmount({
          'monthly_price': 24000,
          'period_months': 12,
        }, 12),
        24000);
  });

  test('annual plan rejects partial billing periods', () {
    expect(
        () => subscriptionAmount({
              'monthly_price': 24000,
              'period_months': 12,
            }, 6),
        throwsArgumentError);
  });

  test('active promotion is applied only within its configured window', () {
    final plan = {
      'monthly_price': 3000,
      'promo_price': 2000,
      'promo_starts_at': '2026-11-01T00:00:00Z',
      'promo_ends_at': '2026-12-01T00:00:00Z',
    };
    expect(subscriptionAmount(plan, 2, now: DateTime.utc(2026, 11, 15)), 4000);
    expect(subscriptionAmount(plan, 2, now: DateTime.utc(2026, 12, 1)), 6000);
  });
}
