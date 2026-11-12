import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/legal_documents.dart';

void main() {
  testWidgets(
    'privacy draft identifies the individual and processing regions',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LegalDocumentPage(kind: LegalDocumentKind.privacy),
        ),
      );

      expect(find.text('Politique de confidentialité'), findsNWidgets(2));
      expect(
        find.textContaining('Emmanuel Bénaja Yempabou TINDANO'),
        findsOneWidget,
      );
      expect(find.textContaining('Francfort, Allemagne'), findsOneWidget);
      expect(find.textContaining('Oregon (États-Unis)'), findsOneWidget);
      expect(find.textContaining('Projet de document'), findsOneWidget);
    },
  );

  testWidgets('terms state the individual publisher and annual price rule', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: LegalDocumentPage(kind: LegalDocumentKind.terms)),
    );

    expect(find.text('Conditions d’utilisation'), findsNWidgets(2));
    expect(find.textContaining('personne physique'), findsOneWidget);
    expect(find.textContaining('dix mensualités'), findsOneWidget);
    expect(find.textContaining('mode Sandbox'), findsOneWidget);
  });

  testWidgets('legal pages keep the local draft available without an API', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LegalDocumentsPage()));

    await tester.tap(find.widgetWithText(ListTile, 'Conditions d’utilisation'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Projet de document : les coordonnées de contact, les durées de conservation et les formalités applicables doivent être complétées et validées par un juriste au Burkina Faso avant toute commercialisation.',
      ),
      findsOneWidget,
    );
    expect(find.text('1. Éditeur'), findsOneWidget);
    expect(
      find.textContaining('Emmanuel Bénaja Yempabou TINDANO'),
      findsOneWidget,
    );
  });
}
