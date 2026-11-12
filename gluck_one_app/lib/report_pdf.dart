import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportPdfMetric {
  const ReportPdfMetric(this.label, this.value);

  final String label;
  final int value;
}

class ReportPdfSale {
  const ReportPdfSale({
    required this.occurredAt,
    required this.total,
    required this.paid,
    required this.paymentMethod,
    this.customer,
  });

  final DateTime occurredAt;
  final int total;
  final int paid;
  final String paymentMethod;
  final String? customer;
}

class ReportPdfExpense {
  const ReportPdfExpense({
    required this.occurredAt,
    required this.label,
    required this.category,
    required this.amount,
  });

  final DateTime occurredAt;
  final String label;
  final String category;
  final int amount;
}

class ReportPeriodData {
  const ReportPeriodData({
    required this.startDate,
    required this.endDate,
    required this.summary,
    required this.sales,
    required this.expenses,
  });

  final DateTime startDate;
  final DateTime endDate;
  final Map<String, int> summary;
  final List<ReportPdfSale> sales;
  final List<ReportPdfExpense> expenses;
}

List<ReportPdfMetric> dailySummaryPdfMetrics(Map<String, int> data) {
  final revenue = data['revenue'] ?? 0;
  final grossProfit = data['gross_profit'] ?? 0;
  return [
    ReportPdfMetric('Nombre de ventes', data['sales_count'] ?? 0),
    ReportPdfMetric("Chiffre d'affaires", revenue),
    ReportPdfMetric('Argent effectivement reçu', data['cash_received'] ?? 0),
    ReportPdfMetric('Créances à recevoir', data['receivables'] ?? 0),
    ReportPdfMetric('Coût estimé des produits vendus', revenue - grossProfit),
    ReportPdfMetric('Marge brute estimée', grossProfit),
    ReportPdfMetric('Dépenses courantes', data['expenses'] ?? 0),
    ReportPdfMetric('Bénéfice estimé', data['estimated_profit'] ?? 0),
    ReportPdfMetric('Flux net de trésorerie', data['cash_net_flow'] ?? 0),
  ];
}

Future<Uint8List> buildDailySummaryPdf(
  Map<String, int> data, {
  DateTime? generatedAt,
}) async {
  final reportDate = (generatedAt ?? DateTime.now()).toUtc();
  final pdf = pw.Document(
    theme: await _loadPdfTheme(),
    title: 'GLUCK ONE - Rapport journalier',
    author: 'GLUCK ONE',
    subject: 'Résumé journalier de gestion',
  );
  const brand = PdfColor(0.02, 0.30, 0.24);
  const paleGreen = PdfColor(0.93, 0.97, 0.95);
  final metrics = dailySummaryPdfMetrics(data);

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(38, 34, 38, 38),
      header: (_) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: brand, width: 1.2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'GLUCK ONE',
              style: pw.TextStyle(
                color: brand,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'RAPPORT DE GESTION',
              style: pw.TextStyle(
                color: PdfColors.grey700,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
        ),
        child: pw.Text(
          'Page ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 8),
        ),
      ),
      build: (context) => [
        pw.SizedBox(height: 22),
        pw.Text(
          'Résumé journalier',
          style: pw.TextStyle(
            color: brand,
            fontSize: 22,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Journée du ${_formatDate(reportDate)}',
          style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 11),
        ),
        pw.SizedBox(height: 22),
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(2),
            1: pw.FlexColumnWidth(1),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(
              color: PdfColors.grey300,
              width: 0.5,
            ),
          ),
          children: [
            for (var i = 0; i < metrics.length; i++)
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: i.isEven ? paleGreen : null,
                ),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: pw.Text(
                      metrics[i].label,
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        _formatAmount(metrics[i].value, asCurrency: i != 0),
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: brand,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 22),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Text(
            'Les marges et bénéfices sont des estimations calculées à partir des opérations enregistrées sur cet appareil. Ce document est un résumé de gestion et ne remplace pas une comptabilité réglementaire.',
            style: const pw.TextStyle(
              color: PdfColors.grey700,
              fontSize: 9,
              lineSpacing: 3,
            ),
          ),
        ),
      ],
    ),
  );

  return pdf.save();
}

Future<Uint8List> buildPeriodReportPdf(
  ReportPeriodData report, {
  DateTime? generatedAt,
}) async {
  final generated = (generatedAt ?? DateTime.now()).toUtc();
  final pdf = pw.Document(
    theme: await _loadPdfTheme(),
    title: 'GLUCK ONE - Rapport de gestion détaillé',
    author: 'GLUCK ONE',
    subject: 'Rapport de gestion par période',
  );
  const brand = PdfColor(0.02, 0.30, 0.24);
  const paleGreen = PdfColor(0.93, 0.97, 0.95);
  final metrics = dailySummaryPdfMetrics(report.summary);

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 36),
      header: (_) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 9),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: brand, width: 1.2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'GLUCK ONE',
              style: pw.TextStyle(
                color: brand,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'RAPPORT DE GESTION',
              style: pw.TextStyle(
                color: PdfColors.grey700,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
        ),
        child: pw.Text(
          'Généré le ${_formatDate(generated)} · Page ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 8),
        ),
      ),
      build: (_) => [
        pw.SizedBox(height: 20),
        pw.Text(
          'Rapport de gestion détaillé',
          style: pw.TextStyle(
            color: brand,
            fontSize: 21,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Période du ${_formatDate(report.startDate.toUtc())} au ${_formatDate(report.endDate.toUtc())} (UTC)',
          style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
        ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Synthèse',
          style: pw.TextStyle(
            color: brand,
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(2),
            1: pw.FlexColumnWidth(1),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(
              color: PdfColors.grey300,
              width: 0.5,
            ),
          ),
          children: [
            for (var i = 0; i < metrics.length; i++)
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: i.isEven ? paleGreen : null,
                ),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    child: pw.Text(
                      metrics[i].label,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    child: pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        _formatAmount(metrics[i].value, asCurrency: i != 0),
                        style: pw.TextStyle(
                          fontSize: 9,
                          color: brand,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 18),
        pw.Text(
          'Détail des ventes (${report.sales.length})',
          style: pw.TextStyle(
            color: brand,
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 6),
        if (report.sales.isEmpty)
          pw.Text(
            'Aucune vente sur cette période.',
            style: const pw.TextStyle(fontSize: 9),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.35),
              1: pw.FlexColumnWidth(1.3),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(1),
              5: pw.FlexColumnWidth(1),
            },
            children: [
              _reportTableHeader([
                'Date UTC',
                'Client',
                'Paiement',
                'Total',
                'Reçu',
                'Dû',
              ], brand),
              for (final sale in report.sales)
                pw.TableRow(
                  children: [
                    _reportCell(_formatDateTime(sale.occurredAt)),
                    _reportCell(
                      sale.customer?.trim().isNotEmpty == true
                          ? sale.customer!.trim()
                          : '—',
                    ),
                    _reportCell(_paymentMethodLabel(sale.paymentMethod)),
                    _reportCell(
                      _formatAmount(sale.total, asCurrency: true),
                      alignRight: true,
                    ),
                    _reportCell(
                      _formatAmount(sale.paid, asCurrency: true),
                      alignRight: true,
                    ),
                    _reportCell(
                      _formatAmount(sale.total - sale.paid, asCurrency: true),
                      alignRight: true,
                    ),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 18),
        pw.Text(
          'Détail des dépenses (${report.expenses.length})',
          style: pw.TextStyle(
            color: brand,
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 6),
        if (report.expenses.isEmpty)
          pw.Text(
            'Aucune dépense sur cette période.',
            style: const pw.TextStyle(fontSize: 9),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.3),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1.5),
              3: pw.FlexColumnWidth(1),
            },
            children: [
              _reportTableHeader([
                'Date UTC',
                'Libellé',
                'Catégorie',
                'Montant',
              ], brand),
              for (final expense in report.expenses)
                pw.TableRow(
                  children: [
                    _reportCell(_formatDateTime(expense.occurredAt)),
                    _reportCell(expense.label),
                    _reportCell(expense.category),
                    _reportCell(
                      _formatAmount(expense.amount, asCurrency: true),
                      alignRight: true,
                    ),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Les marges et bénéfices sont des estimations calculées à partir des opérations enregistrées sur cet appareil. Ce document est un résumé de gestion et ne remplace pas une comptabilité réglementaire.',
          style: const pw.TextStyle(
            color: PdfColors.grey700,
            fontSize: 8,
            lineSpacing: 2,
          ),
        ),
      ],
    ),
  );

  return pdf.save();
}

Future<pw.ThemeData> _loadPdfTheme() async {
  final regular = await rootBundle.load('assets/fonts/roboto-regular.ttf');
  final bold = await rootBundle.load('assets/fonts/roboto-bold.ttf');
  return pw.ThemeData.withFont(
    base: pw.Font.ttf(regular),
    bold: pw.Font.ttf(bold),
  );
}

String dailySummaryPdfFileName(DateTime date) {
  final value = date.toUtc();
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return 'gluck-one-rapport-${value.year}-$month-$day.pdf';
}

String periodReportPdfFileName(DateTime startDate, DateTime endDate) =>
    'gluck-one-rapport-${_dateStamp(startDate)}-${_dateStamp(endDate)}.pdf';

String _dateStamp(DateTime date) {
  final value = date.toUtc();
  return '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

pw.TableRow _reportTableHeader(List<String> labels, PdfColor brand) =>
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
      children: [
        for (final label in labels)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            child: pw.Text(
              label,
              style: pw.TextStyle(
                color: brand,
                fontSize: 7,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
      ],
    );

pw.Widget _reportCell(String value, {bool alignRight = false}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
  child: pw.Align(
    alignment: alignRight ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
    child: pw.Text(value, style: const pw.TextStyle(fontSize: 7)),
  ),
);

String _formatDateTime(DateTime value) {
  final utc = value.toUtc();
  return '${_formatDate(utc)} ${utc.hour.toString().padLeft(2, '0')}:'
      '${utc.minute.toString().padLeft(2, '0')}';
}

String _paymentMethodLabel(String method) => switch (method) {
  'cash' => 'Espèces',
  'orange_money' => 'Orange Money',
  'mobile_money' => 'Mobile money',
  'transfer' => 'Virement',
  'credit' => 'Crédit',
  _ => method,
};

String _formatDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}/${value.year}';

String _formatAmount(int amount, {required bool asCurrency}) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  final value = '${negative ? '-' : ''}$grouped';
  return asCurrency ? '$value FCFA' : value;
}
