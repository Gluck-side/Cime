import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/demo_industry_catalog.dart';
import 'package:gluck_one_app/demo_vigie_page.dart';

Widget _localizedApp(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: home,
);

Future<void> _scrollToTop(WidgetTester tester) async {
  final scrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
}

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
    await tester.pumpWidget(_localizedApp(const DemoIndustryCatalogPage()));

    expect(
      find.text('34 fiches pour les activités du quotidien'),
      findsOneWidget,
    );
    expect(find.text('Budget familial'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Référence de document commercial'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Référence de document commercial'), findsOneWidget);

    await _scrollToTop(tester);
    await tester.tap(find.text('Ouverts'));
    await tester.pumpAndSettle();

    expect(find.text('24 fiches · formule Basique'), findsOneWidget);
    expect(find.text('Budget familial'), findsOneWidget);
    expect(find.text('Référence de document commercial'), findsNothing);

    await _scrollToTop(tester);
    await tester.tap(find.text('Standard'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle();
    expect(find.text('34 fiches · formule Standard'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Référence de document commercial'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Référence de document commercial'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Réservation'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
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
    await tester.pumpWidget(_localizedApp(const DemoIndustryCatalogPage()));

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
    await tester.scrollUntilVisible(
      find.text('Réservation'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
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
    await tester.scrollUntilVisible(
      find.text('Hôtellerie'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Hôtellerie'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Réservation'),
      240,
      scrollable: find.byType(Scrollable).first,
    );

    final reservationCard = find
        .ancestor(of: find.text('Réservation'), matching: find.byType(Card))
        .first;
    final basicChip = find.descendant(
      of: reservationCard,
      matching: find.widgetWithText(FilterChip, 'Basique'),
    );
    await tester.scrollUntilVisible(
      basicChip,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(basicChip);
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
    await tester.pumpWidget(_localizedApp(const DemoSubscriptionCatalogPage()));
    expect(find.text('Abonnement'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('3 000 FCFA'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('3 000 FCFA'), findsOneWidget);

    await _scrollToTop(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuel · 10 mensualités (2 offertes)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('30 000 FCFA · 12 mois'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('30 000 FCFA · 12 mois'), findsOneWidget);
    await _scrollToTop(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(DemoSubscriptionCatalogPage)),
    )!;
    expect(find.text(l10n.annualDiscountInfo), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Standard'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    final standardCard = find
        .ancestor(of: find.text('Standard'), matching: find.byType(Card))
        .first;
    final standardButton = find.descendant(
      of: standardCard,
      matching: find.widgetWithText(
        FilledButton,
        'Choisir pour la démonstration',
      ),
    );
    await tester.scrollUntilVisible(
      standardButton,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(standardButton);
    await tester.pumpAndSettle();
    expect(DemoIndustryAccess.instance.selectedPlan, DemoIndustryPlan.standard);
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Cette démonstration affiche des tarifs et limites'),
      findsOneWidget,
    );
  });

  testWidgets('VIGIE presentation states that it stores nothing', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DemoVigiePage()));

    expect(find.text('VIGIE · assistant de CIME'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('25 000 F CFA'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('25 000 F CFA'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('125 000 F CFA'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('125 000 F CFA'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Enregistrement désactivé dans cette présentation'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    final saveButton = tester.widget<FilledButton>(
      find.widgetWithText(
        FilledButton,
        'Enregistrement désactivé dans cette présentation',
      ),
    );
    expect(saveButton.onPressed, isNull);
  });
}
