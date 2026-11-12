import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/main.dart';

void main() {
  testWidgets('dashboard metric cards use full width on a narrow phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardPage(
            summaryFuture: Future.value({}),
            pendingCountFuture: Future.value(0),
            productsFuture: Future.value([]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final revenueCard = find
        .ancestor(
          of: find.text('Chiffre d’affaires'),
          matching: find.byType(Card),
        )
        .first;
    expect(tester.getSize(revenueCard).width, closeTo(320, 1));
  });

  testWidgets('dashboard metric cards use two columns on a small tablet', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardPage(
            summaryFuture: Future.value({}),
            pendingCountFuture: Future.value(0),
            productsFuture: Future.value([]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final revenueCard = find
        .ancestor(
          of: find.text('Chiffre d’affaires'),
          matching: find.byType(Card),
        )
        .first;
    final cashCard = find
        .ancestor(of: find.text('Argent reçu'), matching: find.byType(Card))
        .first;
    expect(tester.getSize(revenueCard).width, closeTo(294, 1));
    expect(
      tester.getTopLeft(cashCard).dy,
      closeTo(tester.getTopLeft(revenueCard).dy, 1),
    );
  });
}
