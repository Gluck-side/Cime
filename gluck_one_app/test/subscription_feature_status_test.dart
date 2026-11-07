import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/subscription_feature_status.dart';

void main() {
  test('labels entitled available features as available', () {
    expect(
      subscriptionFeatureStatusLabel(
        entitled: true,
        technicalStatus: 'available',
      ),
      'Disponible · incluse',
    );
  });

  test('does not promise entitled features that are not implemented', () {
    expect(
      subscriptionFeatureStatusLabel(
        entitled: true,
        technicalStatus: 'not_implemented',
      ),
      'Prévue au forfait · pas encore disponible',
    );
  });

  test('labels partial availability without overstating readiness', () {
    expect(
      subscriptionFeatureStatusLabel(
        entitled: true,
        technicalStatus: 'partial',
      ),
      'Partiellement disponible',
    );
  });

  test('labels unentitled features as not included', () {
    expect(
      subscriptionFeatureStatusLabel(
        entitled: false,
        technicalStatus: 'available',
      ),
      'Non incluse',
    );
  });
}
