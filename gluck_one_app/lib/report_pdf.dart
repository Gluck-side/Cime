import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportPdfMetric {
  const ReportPdfMetric(this.label, this.value);

  final String label;
  final int value;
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

String dailySummaryPdfFileName(DateTime date) {
  final value = date.toUtc();
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return 'gluck-one-rapport-${value.year}-$month-$day.pdf';
}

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
