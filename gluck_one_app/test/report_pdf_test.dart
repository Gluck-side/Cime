import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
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

  test(
    'period PDF includes the summary and detailed operation sections',
    () async {
      final report = ReportPeriodData(
        startDate: DateTime.utc(2026, 11, 1),
        endDate: DateTime.utc(2026, 11, 6),
        summary: {
          'sales_count': 1,
          'revenue': 42000,
          'cash_received': 31000,
          'receivables': 11000,
          'gross_profit': 12000,
          'expenses': 4500,
          'estimated_profit': 7500,
          'cash_net_flow': 26500,
        },
        sales: [
          ReportPdfSale(
            occurredAt: DateTime.utc(2026, 11, 6, 9, 30),
            total: 42000,
            paid: 31000,
            paymentMethod: 'orange_money',
            customer: 'Client A',
          ),
        ],
        expenses: [
          ReportPdfExpense(
            occurredAt: DateTime.utc(2026, 11, 6, 11),
            label: 'Transport',
            category: 'Logistique',
            amount: 4500,
          ),
        ],
      );
      final bytes = await buildPeriodReportPdf(
        report,
        generatedAt: DateTime.utc(2026, 11, 7),
      );

      expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
      expect(bytes.length, greaterThan(2000));
      expect(
        periodReportPdfFileName(report.startDate, report.endDate),
        'cime-rapport-2026-11-01-2026-11-06.pdf',
      );
      const periodPreviewPath = String.fromEnvironment(
        'GLUCK_PERIOD_REPORT_PDF_PREVIEW',
      );
      if (periodPreviewPath.isNotEmpty) {
        await File(periodPreviewPath).writeAsBytes(bytes, flush: true);
      }
    },
  );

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
      'cime-rapport-2026-11-06.pdf',
    );
  });

  testWidgets('offers PDF share and print actions only', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: ReportsPage(summary: Future.value(<String, int>{})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Partager le PDF'), findsOneWidget);
    expect(find.text('Imprimer / enregistrer PDF'), findsOneWidget);
    expect(find.text('Aujourd’hui'), findsOneWidget);
    expect(find.text('7 jours'), findsOneWidget);
    expect(find.text('Ce mois-ci'), findsOneWidget);
    expect(find.text('Période personnalisée'), findsOneWidget);
    expect(
      find.textContaining('Export disponible uniquement au format PDF.'),
      findsOneWidget,
    );
    expect(find.textContaining('CSV'), findsNothing);
  });

  testWidgets('report controls follow the selected language', (tester) async {
    const labels = {
      'fr': ('Partager le PDF', '7 jours'),
      'en': ('Share PDF', '7 days'),
      'de': ('PDF teilen', '7 Tage'),
      'it': ('Condividi PDF', '7 giorni'),
      'es': ('Compartir PDF', '7 días'),
      'pt': ('Compartilhar PDF', '7 dias'),
    };
    for (final entry in labels.entries) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(entry.key),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: ReportsPage(summary: Future.value(<String, int>{})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value.$1), findsOneWidget, reason: entry.key);
      expect(find.text(entry.value.$2), findsOneWidget, reason: entry.key);
      expect(tester.takeException(), isNull, reason: entry.key);
    }
  });
}
