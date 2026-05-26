import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shared/models/stage_transaction_model.dart';
import '../../../shared/models/worker_model.dart';

class BusinessInfo {
  final String name;
  final String? address;
  final String? phone;
  final String? gstin;
  final String? logoUrl;

  const BusinessInfo({
    required this.name,
    this.address,
    this.phone,
    this.gstin,
    this.logoUrl,
  });
}

class HisabPdfService {
  /// Generates the A4 PDF bytes for a karigar's monthly statement.
  static Future<Uint8List> generateHisabPdf({
    required WorkerModel karigar,
    required List<StageTransactionModel> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
    required double netMetalBalance,
  }) async {
    pw.ThemeData? theme;
    try {
      final font = await PdfGoogleFonts.robotoRegular();
      final boldFont = await PdfGoogleFonts.robotoBold();
      theme = pw.ThemeData.withFont(
        base: font,
        bold: boldFont,
      );
    } catch (_) {
      // Fallback to default Helvetica if offline/failed
    }

    final pdf = pw.Document(theme: theme);
    final currencyFmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime(year, month));

    final bool hasCustomFont = theme != null;
    final String currencySymbol = hasCustomFont ? '₹ ' : 'Rs. ';
    final String currencySymbolHeader = hasCustomFont ? '₹' : 'Rs';

    // Load logo if available
    pw.MemoryImage? logoImage;
    if (businessInfo.logoUrl != null && businessInfo.logoUrl!.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(businessInfo.logoUrl!));
        if (response.statusCode == 200) {
          logoImage = pw.MemoryImage(response.bodyBytes);
        }
      } catch (_) {
        // logo unavailable — skip gracefully
      }
    }

    // ── Colours ───────────────────────────────────────────────────────────────
    const primaryColor = PdfColor.fromInt(0xFF1565C0); // deep blue
    const headerBg = PdfColor.fromInt(0xFF1565C0);
    const rowOdd = PdfColor.fromInt(0xFFF5F7FF);
    const rowEven = PdfColors.white;
    const totalRowBg = PdfColor.fromInt(0xFFE3F2FD);
    const borderColor = PdfColor.fromInt(0xFFBBD6FF);

    // ── Calculate totals ──────────────────────────────────────────────────────
    double totalWeightGiven = 0;
    double totalWeightReceived = 0;
    double totalAmount = 0;

    for (final t in transactions) {
      totalWeightGiven += (t.weightGiven ?? 0);
      totalWeightReceived += (t.weightReceived ?? 0);
      totalAmount += (t.amountPayable ?? 0);
    }

    // Convert grams to kg for weight columns
    double toKg(double grams) => grams / 1000.0;

    // ── Build PDF ─────────────────────────────────────────────────────────────
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (ctx) => _buildHeader(
          logoImage: logoImage,
          businessInfo: businessInfo,
          karigarName: karigar.name,
          stageLabel: karigar.stageLabel,
          monthLabel: monthLabel,
          primaryColor: primaryColor,
        ),
        footer: (ctx) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated on ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          pw.SizedBox(height: 12),
          // ── Table ─────────────────────────────────────────────────────────
          if (transactions.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 40),
                child: pw.Text(
                  'No completed transactions for this month.',
                  style: pw.TextStyle(color: PdfColors.grey600, fontSize: 11),
                ),
              ),
            )
          else ...[
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(30),  // #
                1: const pw.FixedColumnWidth(62),  // Given Date
                2: const pw.FixedColumnWidth(62),  // Received Date
                3: const pw.FlexColumnWidth(2),    // Design
                4: const pw.FixedColumnWidth(52),  // Given (kg)
                5: const pw.FixedColumnWidth(52),  // Received (kg)
                6: const pw.FixedColumnWidth(48),  // Rate
                7: const pw.FixedColumnWidth(62),  // Amount (₹)
              },
              children: [
                // Header row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: headerBg),
                  children: [
                    _th('#'),
                    _th('Date\nGiven'),
                    _th('Date\nReceived'),
                    _th('Design', alignLeft: true),
                    _th('Given\n(kg)'),
                    _th('Recvd\n(kg)'),
                    _th('Rate\n($currencySymbolHeader/kg)'),
                    _th('Amount\n($currencySymbolHeader)'),
                  ],
                ),
                // Data rows
                for (int i = 0; i < transactions.length; i++) ...[
                  _buildDataRow(
                    transaction: transactions[i],
                    index: i,
                    bg: i.isOdd ? rowOdd : rowEven,
                    dateFmt: dateFmt,
                    currencyFmt: currencyFmt,
                    toKg: toKg,
                    currencySymbol: currencySymbol,
                    hasCustomFont: hasCustomFont,
                  ),
                ],
                // Totals row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: totalRowBg),
                  children: [
                    _td('', bold: true),
                    _td('', bold: true),
                    _td('', bold: true),
                    _td('TOTAL', bold: true, alignLeft: true),
                    _td(toKg(totalWeightGiven).toStringAsFixed(3), bold: true),
                    _td(toKg(totalWeightReceived).toStringAsFixed(3), bold: true),
                    _td('', bold: true),
                    _td('$currencySymbol${currencyFmt.format(totalAmount)}', bold: true),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            // ── Summary box ─────────────────────────────────────────────────
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: totalRowBg,
                border: pw.Border.all(color: borderColor),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _summaryItem('Total Batches', '${transactions.length}'),
                  _summaryItem('Metal Given', '${toKg(totalWeightGiven).toStringAsFixed(3)} kg'),
                  _summaryItem('Metal Received', '${toKg(totalWeightReceived).toStringAsFixed(3)} kg'),
                  _summaryItem('Metal Difference',
                      '${toKg(totalWeightGiven - totalWeightReceived).toStringAsFixed(3)} kg'),
                  _summaryItem('Net Metal Bal.', '${netMetalBalance.toStringAsFixed(3)} kg'),
                  _summaryItem('Total Payable', '$currencySymbol${currencyFmt.format(totalAmount)}',
                      highlight: true),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
          ],
        ],
      ),
    );

    return pdf.save();
  }

  // ── Header Widget ──────────────────────────────────────────────────────────
  static pw.Widget _buildHeader({
    required pw.MemoryImage? logoImage,
    required BusinessInfo businessInfo,
    required String karigarName,
    required String stageLabel,
    required String monthLabel,
    required PdfColor primaryColor,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Top: Logo + Business info + Statement title
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Logo
              if (logoImage != null)
                pw.Container(
                  width: 60,
                  height: 60,
                  margin: const pw.EdgeInsets.only(right: 14),
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  width: 60,
                  height: 60,
                  margin: const pw.EdgeInsets.only(right: 14),
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFE3F2FD),
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Center(
                    child: pw.Text('B',
                        style: pw.TextStyle(
                          fontSize: 28,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(0xFF1565C0),
                        )),
                  ),
                ),
              // Business details
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessInfo.name,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF1565C0),
                      ),
                    ),
                    if (businessInfo.address != null && businessInfo.address!.isNotEmpty)
                      pw.Text(businessInfo.address!,
                          style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                      pw.Text('Ph: ${businessInfo.phone}',
                          style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    if (businessInfo.gstin != null && businessInfo.gstin!.isNotEmpty)
                      pw.Text('GSTIN: ${businessInfo.gstin}',
                          style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  ],
                ),
              ),
              // Statement title + month on the right
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('KARIGAR HISAB',
                      style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(0xFF1565C0))),
                  pw.Text(monthLabel,
                      style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFF1565C0),
                      borderRadius:
                          const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(karigarName,
                            style: pw.TextStyle(
                                color: PdfColors.white,
                                fontWeight: pw.FontWeight.bold,
                                fontSize: 10)),
                        pw.Text(stageLabel,
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 8)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Divider(color: PdfColor.fromInt(0xFF1565C0), thickness: 1.5),
        ],
      ),
    );
  }

  // ── Table Header Cell ──────────────────────────────────────────────────────
  static pw.Widget _th(String text, {bool alignLeft = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
        ),
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
      ),
    );
  }

  // ── Table Data Cell ────────────────────────────────────────────────────────
  static pw.Widget _td(String text,
      {bool bold = false, bool alignLeft = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.black,
        ),
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
      ),
    );
  }

  // ── Data Row ───────────────────────────────────────────────────────────────
  static pw.TableRow _buildDataRow({
    required StageTransactionModel transaction,
    required int index,
    required PdfColor bg,
    required DateFormat dateFmt,
    required NumberFormat currencyFmt,
    required double Function(double) toKg,
    required String currencySymbol,
    required bool hasCustomFont,
  }) {
    final designLabel = transaction.designNumber != null
        ? '${transaction.designNumber}${transaction.designName != null ? "\n${transaction.designName}" : ""}'
        : '—';
    final giveDate = dateFmt.format(transaction.transactionDate);
    final rcvDate = transaction.receiveDate != null
        ? dateFmt.format(transaction.receiveDate!)
        : '—';
    final weightGivenKg = transaction.weightGiven != null
        ? toKg(transaction.weightGiven!).toStringAsFixed(3)
        : '—';
    final weightRcvKg = transaction.weightReceived != null
        ? toKg(transaction.weightReceived!).toStringAsFixed(3)
        : '—';
    final rate = transaction.rate != null
        ? currencyFmt.format(transaction.rate!)
        : '—';
    final amount = transaction.amountPayable != null
        ? '$currencySymbol${currencyFmt.format(transaction.amountPayable!)}'
        : '—';

    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        _td('${index + 1}'),
        _td(giveDate),
        _td(rcvDate),
        _buildDesignCell(transaction, designLabel, hasCustomFont),
        _td(weightGivenKg),
        _td(weightRcvKg),
        _td(rate),
        _td(amount, bold: true),
      ],
    );
  }

  // ── Design Cell with per-size breakdown ───────────────────────────────────
  static pw.Widget _buildDesignCell(
    StageTransactionModel transaction,
    String designLabel,
    bool hasCustomFont,
  ) {
    // Build per-size breakdown string from sizeWeightsGiven
    // e.g. "2/2→450g  |  2/4→620g  |  2/6→800g"
    String? breakdownLine;
    final weights = transaction.sizeWeightsGiven;
    final arrow = hasCustomFont ? ' - ' : ': ';
    if (weights.isNotEmpty) {
      final sortedEntries = weights.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      breakdownLine = sortedEntries
          .map((e) {
            final grams = e.value;
            final display = grams >= 1000
                ? '${(grams / 1000).toStringAsFixed(3)}kg'
                : '${grams.toStringAsFixed(0)}g';
            return '${e.key}$arrow$display';
          })
          .join('  |  ');
    }

    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            designLabel,
            style: pw.TextStyle(fontSize: 8),
          ),
          if (breakdownLine != null) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              breakdownLine,
              style: pw.TextStyle(
                fontSize: 6.5,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Summary item ──────────────────────────────────────────────────────────
  static pw.Widget _summaryItem(String label, String value,
      {bool highlight = false}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(label,
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: highlight ? 11 : 9,
            fontWeight: pw.FontWeight.bold,
            color: highlight
                ? PdfColor.fromInt(0xFF1565C0)
                : PdfColors.black,
          ),
        ),
      ],
    );
  }

  /// Opens the print/share dialog for the PDF.
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) async {
    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name: fileName,
    );
  }
}
