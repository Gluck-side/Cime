import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/subscription_pricing.dart';

void main() {
  test('monthly plan quotes scale by the number of months', () {
    expect(subscriptionAmount({'monthly_price': 3000}, 3), 9000);
  });

  test('monthly plans offer a discounted annual total at ten months', () {
    const plan = {'monthly_price': 3000};
    expect(subscriptionBillingOptions(plan), [1, 12]);
    expect(subscriptionBillingOptionLabel(plan, 1), 'Mensuel · 1 mensualité');
    expect(subscriptionBillingOptionLabel(plan, 12),
        'Annuel · 10 mensualités (2 offertes)');
    expect(subscriptionAmount(plan, 12), 30000);
    expect(subscriptionAmount(plan, 24), 60000);
  });

  test('annual pricing keeps XOF totals exact for non-divisible monthly prices',
      () {
    expect(subscriptionAmount({'monthly_price': 3001}, 12), 30010);
  });

  test('annual plan charges once for twelve months', () {
    const plan = {
      'monthly_price': 24000,
      'period_months': 12,
    };
    expect(subscriptionBillingOptions(plan), [12]);
    expect(
        subscriptionBillingOptionLabel(plan, 12), 'Annuel · tarif configuré');
    expect(subscriptionAmount(plan, 12), 24000);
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
    expect(
        subscriptionAmount(plan, 12, now: DateTime.utc(2026, 11, 15)), 20000);
  });
}
