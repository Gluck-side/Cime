import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gluck_one_app/demo_industry_catalog.dart';
import 'package:gluck_one_app/demo_vigie_page.dart';

void main() {
  setUp(() => DemoIndustryAccess.instance.reset());

  test('the prototype catalog exposes all fiches at their minimum plan', () {
    expect(demoIndustrySheets, hasLength(34));
    expect(
      demoIndustrySheets.where(
        (sheet) => sheet.minimumPlan == DemoIndustryPlan.basic,
      ),
      hasLength(24),
    );
    expect(
      demoIndustrySheets.where(
        (sheet) => sheet.minimumPlan == DemoIndustryPlan.standard,
      ),
      hasLength(10),
    );
  });

  testWidgets('the catalog simulates Basic, Standard, and Complete access', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DemoIndustryCatalogPage()));

    expect(
      find.text('34 fiches pour les activités du quotidien'),
      findsOneWidget,
    );
    expect(find.text('Budget familial'), findsOneWidget);
    expect(find.text('Référence de document commercial'), findsOneWidget);

    await tester.tap(find.text('Ouverts'));
    await tester.pumpAndSettle();

    expect(find.text('24 fiches · formule Basique'), findsOneWidget);
    expect(find.text('Budget familial'), findsOneWidget);
    expect(find.text('Référence de document commercial'), findsNothing);

    await tester.tap(find.text('Standard'));
    await tester.pumpAndSettle();
    expect(find.text('34 fiches · formule Standard'), findsOneWidget);
    expect(find.text('Référence de document commercial'), findsOneWidget);

    await tester.tap(find.text('Réservation'));
    await tester.pumpAndSettle();
    expect(find.text('Ouverte avec la formule Standard'), findsOneWidget);
    expect(
      find.text('Formules autorisées : Standard, Complet'),
      findsOneWidget,
    );
  });

  testWidgets('the demo control room changes the catalog immediately', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DemoIndustryCatalogPage()));

    await tester.tap(find.text('Ouverts'));
    await tester.pumpAndSettle();
    expect(find.text('Réservation'), findsNothing);

    DemoIndustryAccess.instance.setAvailable(
      demoIndustrySheets.singleWhere((sheet) => sheet.title == 'Réservation'),
      DemoIndustryPlan.basic,
      true,
    );
    await tester.pumpAndSettle();

    expect(find.text('25 fiches · formule Basique'), findsOneWidget);
    expect(find.text('Réservation'), findsOneWidget);
  });

  testWidgets('the Super Admin demo toggles access per plan', (tester) async {
    final reservation = demoIndustrySheets.singleWhere(
      (sheet) => sheet.title == 'Réservation',
    );
    expect(
      DemoIndustryAccess.instance.isAvailable(
        reservation,
        DemoIndustryPlan.basic,
      ),
      isFalse,
    );

    await tester.pumpWidget(const MaterialApp(home: DemoPlanControlPage()));
    await tester.tap(find.text('Hôtellerie'));
    await tester.pumpAndSettle();

    final reservationCard = find
        .ancestor(of: find.text('Réservation'), matching: find.byType(Card))
        .first;
    await tester.tap(
      find.descendant(
        of: reservationCard,
        matching: find.widgetWithText(FilterChip, 'Basique'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      DemoIndustryAccess.instance.isAvailable(
        reservation,
        DemoIndustryPlan.basic,
      ),
      isTrue,
    );
  });

  testWidgets('the local subscription demo uses ten monthly payments yearly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: DemoSubscriptionCatalogPage()),
    );
    expect(find.text('Formules CIME'), findsOneWidget);
    expect(find.textContaining('3 000 FCFA · mois'), findsOneWidget);

    await tester.tap(find.text('Annuel · 2 mois offerts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('30 000 FCFA · 12 mois'), findsOneWidget);
    expect(
      find.text('Paiement annuel : 10 mensualités pour 12 mois d’accès.'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(FilledButton, 'Choisir pour la démonstration').at(1),
    );
    await tester.pumpAndSettle();
    expect(DemoIndustryAccess.instance.selectedPlan, DemoIndustryPlan.standard);
    expect(
      find.textContaining('aucun abonnement ni paiement n’est créé'),
      findsOneWidget,
    );
  });

  testWidgets('VIGIE presentation states that it stores nothing', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DemoVigiePage()));

    expect(find.text('VIGIE · assistant de CIME'), findsOneWidget);
    expect(find.text('25 000 F CFA'), findsOneWidget);
    expect(find.text('125 000 F CFA'), findsOneWidget);
    final saveButton = tester.widget<FilledButton>(
      find.widgetWithText(
        FilledButton,
        'Enregistrement désactivé dans cette présentation',
      ),
    );
    expect(saveButton.onPressed, isNull);
  });
}
