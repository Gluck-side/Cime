import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/main.dart' show ReportsPage;
import 'package:gluck_one_app/report_pdf.dart';

void main() {
  test('daily summary PDF contains a valid PDF document', () async {
    final bytes = await buildDailySummaryPdf({
      'sales_count': 3,
      'revenue': 42000,
      'cash_received': 31000,
      'receivables': 11000,
      'gross_profit': 12000,
      'expenses': 4500,
      'estimated_profit': 7500,
      'cash_net_flow': 26500,
    }, generatedAt: DateTime.utc(2026, 11, 6));

    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1000));
    const previewPath = String.fromEnvironment('GLUCK_REPORT_PDF_PREVIEW');
    if (previewPath.isNotEmpty) {
      await File(previewPath).writeAsBytes(bytes, flush: true);
    }
  });

  test('daily PDF metrics include locally calculated cost and all totals', () {
    final metrics = dailySummaryPdfMetrics({
      'sales_count': 3,
      'revenue': 42000,
      'cash_received': 31000,
      'receivables': 11000,
      'gross_profit': 12000,
      'expenses': 4500,
      'estimated_profit': 7500,
      'cash_net_flow': 26500,
    });

    expect(metrics.map((metric) => metric.value).toList(), [
      3,
      42000,
      31000,
      11000,
      30000,
      12000,
      4500,
      7500,
      26500,
    ]);
  });

  test('filename uses a stable UTC report date', () {
    expect(
      dailySummaryPdfFileName(DateTime.utc(2026, 11, 6)),
      'gluck-one-rapport-2026-11-06.pdf',
    );
  });

  testWidgets('offers PDF share and print actions only', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReportsPage(summary: Future.value(<String, int>{})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Partager le PDF'), findsOneWidget);
    expect(find.text('Imprimer / enregistrer PDF'), findsOneWidget);
    expect(
      find.text('Export disponible uniquement au format PDF.'),
      findsOneWidget,
    );
    expect(find.textContaining('CSV'), findsNothing);
  });
}
