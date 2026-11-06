/// Calculates the amount quoted by the backend for a plan and duration.
/// `monthly_price` is the price for one configured billing period; legacy
/// monthly plans retain a one-month period.
int subscriptionAmount(Map<String, dynamic> plan, int months, {DateTime? now}) {
  final periodMonths = (plan['period_months'] as num?)?.toInt() ?? 1;
  if (periodMonths < 1 || months < 1 || months % periodMonths != 0) {
    throw ArgumentError('La durée doit correspondre à une période complète.');
  }
  final instant = now ?? DateTime.now().toUtc();
  final basePrice = (plan['monthly_price'] as num).toInt();
  final promotion = plan['promo_price'];
  final startsAt = DateTime.tryParse(plan['promo_starts_at']?.toString() ?? '');
  final endsAt = DateTime.tryParse(plan['promo_ends_at']?.toString() ?? '');
  final promotionActive = promotion != null &&
      (startsAt == null || !instant.isBefore(startsAt)) &&
      (endsAt == null || instant.isBefore(endsAt));
  final periodPrice = promotionActive ? (promotion as num).toInt() : basePrice;
  if (periodMonths == 1) {
    final annualPeriods = months ~/ 12;
    final remainingMonths = months % 12;
    return periodPrice * (annualPeriods * 10 + remainingMonths);
  }
  return periodPrice * (months ~/ periodMonths);
}

String subscriptionPeriodLabel(Map<String, dynamic> plan) =>
    (plan['period_months'] as num?)?.toInt() == 12 ? '12 mois' : 'mois';

List<int> subscriptionBillingOptions(Map<String, dynamic> plan) =>
    (plan['period_months'] as num?)?.toInt() == 12 ? const [12] : const [1, 12];

String subscriptionBillingOptionLabel(Map<String, dynamic> plan, int months) {
  if (months != 12) return 'Mensuel · 1 mensualité';
  return (plan['period_months'] as num?)?.toInt() == 12
      ? 'Annuel · tarif configuré'
      : 'Annuel · 10 mensualités (2 offertes)';
}
