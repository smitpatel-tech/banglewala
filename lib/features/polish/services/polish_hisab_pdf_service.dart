import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/polish_models.dart';
import '../../../shared/models/worker_model.dart';
import '../../manufacturing/services/hisab_pdf_service.dart' show BusinessInfo;

class PolishHisabPdfService {
  /// Generates the A4 PDF bytes for a polish karigar's monthly statement.
  static Future<Uint8List> generateHisabPdf({
    required WorkerModel karigar,
    required List<PolishTransactionModel> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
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
    double totalSetsGiven = 0;
    double totalSetsReceived = 0;
    double totalRejection = 0;
    double totalAmount = 0;

    for (final t in transactions) {
      totalSetsGiven += t.setsGiven;
      totalSetsReceived += (t.setsReceived ?? 0);
      totalRejection += t.rejectionWeightGrams;
      totalAmount += (t.amountPayable ?? 0);
    }

    // ── Build PDF ─────────────────────────────────────────────────────────────
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (ctx) => _buildHeader(
          logoImage: logoImage,
          businessInfo: businessInfo,
          karigarName: karigar.name,
          stageLabel: 'Polish Karigar Hisab',
          monthLabel: monthLabel,
          primaryColor: primaryColor,
        ),
        build: (ctx) => [
          if (transactions.isEmpty) ...[
            pw.SizedBox(height: 40),
            pw.Center(
              child: pw.Text('No transactions found for $monthLabel',
                  style: const pw.TextStyle(color: PdfColors.grey700)),
            )
          ] else ...[
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              columnWidths: const {
                0: pw.FixedColumnWidth(28), // #
                1: pw.FlexColumnWidth(2), // Date Given
                2: pw.FlexColumnWidth(2), // Date Received
                3: pw.FlexColumnWidth(3), // Design
                4: pw.FlexColumnWidth(2), // Sets Given
                5: pw.FlexColumnWidth(2), // Sets Rcvd
                6: pw.FlexColumnWidth(2), // Rate
                7: pw.FlexColumnWidth(2), // Amount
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
                    _th('Sets\nGiven'),
                    _th('Sets\nRcvd'),
                    _th('Rate\n($currencySymbolHeader/jodi)'),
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
                    _td(totalSetsGiven.toStringAsFixed(1), bold: true),
                    _td(totalSetsReceived.toStringAsFixed(1), bold: true),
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
                  _summaryItem('Sets Given', totalSetsGiven.toStringAsFixed(1)),
                  _summaryItem('Sets Received', totalSetsReceived.toStringAsFixed(1)),
                  _summaryItem('Rejection (g)', '${totalRejection.toStringAsFixed(3)} g'),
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
                ),
              // Business Details
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessInfo.name.toUpperCase(),
                      style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryColor),
                    ),
                    if (businessInfo.address != null &&
                        businessInfo.address!.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(businessInfo.address!,
                          style: const pw.TextStyle(
                              fontSize: 10, color: PdfColors.grey800)),
                    ],
                    pw.SizedBox(height: 4),
                    pw.Row(
                      children: [
                        if (businessInfo.phone != null &&
                            businessInfo.phone!.isNotEmpty)
                          pw.Text('Ph: ${businessInfo.phone}',
                              style: const pw.TextStyle(
                                  fontSize: 9, color: PdfColors.grey700)),
                        if (businessInfo.phone != null &&
                            businessInfo.gstin != null)
                          pw.SizedBox(width: 10),
                        if (businessInfo.gstin != null &&
                            businessInfo.gstin!.isNotEmpty)
                          pw.Text('GSTIN: ${businessInfo.gstin}',
                              style: const pw.TextStyle(
                                  fontSize: 9, color: PdfColors.grey700)),
                      ],
                    ),
                  ],
                ),
              ),
              // Statement Title
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('STATEMENT',
                      style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey400,
                          letterSpacing: 1.5)),
                  pw.SizedBox(height: 4),
                  pw.Text(stageLabel,
                      style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryColor)),
                  pw.SizedBox(height: 8),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          // Divider
          pw.Divider(color: primaryColor, thickness: 1.5),
          pw.SizedBox(height: 12),
          // Bill To & Period
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('KARIGAR',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey600)),
                  pw.SizedBox(height: 2),
                  pw.Text(karigarName.toUpperCase(),
                      style: pw.TextStyle(
                          fontSize: 14, fontWeight: pw.FontWeight.bold)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('BILLING MONTH',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey600)),
                  pw.SizedBox(height: 2),
                  pw.Text(monthLabel,
                      style: pw.TextStyle(
                          fontSize: 14, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
        ],
      ),
    );
  }

  // ── Table Builders ─────────────────────────────────────────────────────────
  static pw.Widget _th(String text, {bool alignLeft = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: pw.Text(
        text,
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
        style: pw.TextStyle(
            color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
      ),
    );
  }

  static pw.TableRow _buildDataRow({
    required PolishTransactionModel transaction,
    required int index,
    required PdfColor bg,
    required DateFormat dateFmt,
    required NumberFormat currencyFmt,
    required String currencySymbol,
    required bool hasCustomFont,
  }) {
    final t = transaction;
    final rcvdSetsStr = t.setsReceived?.toStringAsFixed(1) ?? '-';
    final amountStr = t.amountPayable != null
        ? (hasCustomFont
            ? '$currencySymbol${currencyFmt.format(t.amountPayable)}'
            : '$currencySymbol${t.amountPayable!.toStringAsFixed(2)}')
        : '-';

    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        _td('${index + 1}'),
        _td(dateFmt.format(t.assignedDate)),
        _td(t.receivedDate != null ? dateFmt.format(t.receivedDate!) : '-'),
        _td(t.designName ?? t.designNumber ?? 'Unknown', alignLeft: true),
        _td(t.setsGiven.toStringAsFixed(1)),
        _td(rcvdSetsStr),
        _td(t.rate.toStringAsFixed(0)),
        _td(amountStr),
      ],
    );
  }

  static pw.Widget _td(String text,
      {bool alignLeft = false, bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: pw.Text(
        text,
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
        style: pw.TextStyle(
            fontSize: 9,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: PdfColors.grey900),
      ),
    );
  }

  static pw.Widget _summaryItem(String label, String value,
      {bool highlight = false}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.SizedBox(height: 4),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: highlight ? 14 : 12,
            fontWeight: pw.FontWeight.bold,
            color: highlight
                ? PdfColor.fromInt(0xFF1565C0)
                : PdfColors.black,
          ),
        ),
      ],
    );
  }

  /// Print or share logic
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) async {
    await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
  }
}
