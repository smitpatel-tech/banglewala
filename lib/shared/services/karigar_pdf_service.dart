import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/business_info.dart';
import '../models/worker_model.dart';

// ─── PDF colour constants ────────────────────────────────────────────────────
const _kPrimary   = PdfColor.fromInt(0xFF1565C0);
const _kHeaderBg  = PdfColor.fromInt(0xFF1565C0);
const _kRowOdd    = PdfColor.fromInt(0xFFF5F7FF);
const _kRowEven   = PdfColors.white;
const _kTotalBg   = PdfColor.fromInt(0xFFE3F2FD);
const _kBorder    = PdfColor.fromInt(0xFFBBD6FF);

// ─── Column definition ────────────────────────────────────────────────────────

/// Describes a single column in the hisab table.
class PdfColumn {
  final String header;
  final pw.TableColumnWidth width;
  final bool alignLeft;

  const PdfColumn({
    required this.header,
    this.width = const pw.FlexColumnWidth(2),
    this.alignLeft = false,
  });
}

// ─── Row builder typedef ─────────────────────────────────────────────────────

/// Signature for building a data row from a transaction.
/// Returns a list of cell strings, one per column.
typedef RowBuilder<T> = List<String> Function(T transaction, int index);

/// Signature for building the totals row cells.
typedef TotalsBuilder = List<String> Function();

/// Signature for building the summary box items.
typedef SummaryBuilder = List<SummaryItem> Function();

class SummaryItem {
  final String label;
  final String value;
  final bool highlight;
  const SummaryItem(this.label, this.value, {this.highlight = false});
}

// ─── Main Unified PDF Service ─────────────────────────────────────────────────

/// A single, reusable PDF statement generator for all karigar sections.
///
/// Each section (raw bangles, polish, gold, mena) provides:
///  - [columns]        — column definitions (header text + width)
///  - [rowBuilder]     — converts one transaction into a list of cell strings
///  - [totalsBuilder]  — builds the totals footer row cells
///  - [summaryBuilder] — builds the summary box below the table
class KarigarPdfService {
  /// Generate a karigar hisab PDF.
  static Future<Uint8List> generate<T>({
    required WorkerModel karigar,
    required List<T> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
    required String stageLabel,
    required List<PdfColumn> columns,
    required RowBuilder<T> rowBuilder,
    required TotalsBuilder totalsBuilder,
    required SummaryBuilder summaryBuilder,
    String? emptyMessage,
  }) async {
    // ── Fonts ────────────────────────────────────────────────────────────────
    pw.ThemeData? theme;
    try {
      final font     = await PdfGoogleFonts.robotoRegular();
      final boldFont = await PdfGoogleFonts.robotoBold();
      theme = pw.ThemeData.withFont(base: font, bold: boldFont);
    } catch (_) {
      // Fallback to Helvetica if offline
    }

    final pdf          = pw.Document(theme: theme);
    final monthLabel   = DateFormat('MMMM yyyy').format(DateTime(year, month));

    // ── Logo ─────────────────────────────────────────────────────────────────
    pw.MemoryImage? logoImage;
    if (businessInfo.logoUrl != null && businessInfo.logoUrl!.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(businessInfo.logoUrl!));
        if (response.statusCode == 200) {
          logoImage = pw.MemoryImage(response.bodyBytes);
        }
      } catch (_) {
        // Logo unavailable — skip gracefully
      }
    }

    // ── Column widths map ─────────────────────────────────────────────────────
    final columnWidths = <int, pw.TableColumnWidth>{
      for (int i = 0; i < columns.length; i++) i: columns[i].width,
    };

    // ── Build PDF ─────────────────────────────────────────────────────────────
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (ctx) => _buildHeader(
          logoImage:    logoImage,
          businessInfo: businessInfo,
          karigarName:  karigar.name,
          stageLabel:   stageLabel,
          monthLabel:   monthLabel,
          primaryColor: _kPrimary,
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
          if (transactions.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 40),
                child: pw.Text(
                  emptyMessage ?? 'No completed transactions for this month.',
                  style: pw.TextStyle(color: PdfColors.grey600, fontSize: 11),
                ),
              ),
            )
          else ...[
            // ── Data table ─────────────────────────────────────────────────
            pw.Table(
              border:       pw.TableBorder.all(color: _kBorder, width: 0.5),
              columnWidths: columnWidths,
              children: [
                // Header row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _kHeaderBg),
                  children: [
                    for (final col in columns)
                      _th(col.header, alignLeft: col.alignLeft),
                  ],
                ),
                // Data rows
                for (int i = 0; i < transactions.length; i++)
                  _buildDataRow(
                    cells: rowBuilder(transactions[i], i),
                    columns: columns,
                    bg: i.isOdd ? _kRowOdd : _kRowEven,
                  ),
                // Totals row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _kTotalBg),
                  children: [
                    for (int c = 0; c < columns.length; c++)
                      _td(
                        totalsBuilder()[c],
                        bold:      true,
                        alignLeft: columns[c].alignLeft,
                      ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            // ── Summary box ───────────────────────────────────────────────
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color:        _kTotalBg,
                border:       pw.Border.all(color: _kBorder),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  for (final item in summaryBuilder())
                    _summaryItem(item.label, item.value, highlight: item.highlight),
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

  // ── Header ──────────────────────────────────────────────────────────────────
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
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Logo / fallback avatar
              if (logoImage != null)
                pw.Container(
                  width: 60, height: 60,
                  margin: const pw.EdgeInsets.only(right: 14),
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  width: 60, height: 60,
                  margin: const pw.EdgeInsets.only(right: 14),
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFE3F2FD),
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      'B',
                      style: pw.TextStyle(
                        fontSize: 28,
                        fontWeight: pw.FontWeight.bold,
                        color: _kPrimary,
                      ),
                    ),
                  ),
                ),
              // Business details
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessInfo.name.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    if (businessInfo.address != null &&
                        businessInfo.address!.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        businessInfo.address!,
                        style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey800,
                        ),
                      ),
                    ],
                    pw.SizedBox(height: 4),
                    pw.Row(children: [
                      if (businessInfo.phone != null &&
                          businessInfo.phone!.isNotEmpty)
                        pw.Text(
                          'Ph: ${businessInfo.phone}',
                          style: const pw.TextStyle(
                            fontSize: 9, color: PdfColors.grey700,
                          ),
                        ),
                      if (businessInfo.phone != null &&
                          businessInfo.gstin != null)
                        pw.SizedBox(width: 10),
                      if (businessInfo.gstin != null &&
                          businessInfo.gstin!.isNotEmpty)
                        pw.Text(
                          'GSTIN: ${businessInfo.gstin}',
                          style: const pw.TextStyle(
                            fontSize: 9, color: PdfColors.grey700,
                          ),
                        ),
                    ]),
                  ],
                ),
              ),
              // Statement title block
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'STATEMENT',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey400,
                      letterSpacing: 1.5,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    stageLabel,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Divider(color: primaryColor, thickness: 1.5),
          pw.SizedBox(height: 12),
          // Karigar name + billing month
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
                  pw.Text(
                    karigarName.toUpperCase(),
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('BILLING MONTH',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey600)),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    monthLabel,
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
        ],
      ),
    );
  }

  // ── Table helpers ────────────────────────────────────────────────────────────

  static pw.Widget _th(String text, {bool alignLeft = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: pw.Text(
        text,
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
          fontSize: 10,
        ),
      ),
    );
  }

  static pw.TableRow _buildDataRow({
    required List<String> cells,
    required List<PdfColumn> columns,
    required PdfColor bg,
  }) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        for (int c = 0; c < cells.length; c++)
          _td(cells[c], alignLeft: columns[c].alignLeft),
      ],
    );
  }

  static pw.Widget _td(
    String text, {
    bool alignLeft = false,
    bool bold = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: pw.Text(
        text,
        textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.grey900,
        ),
      ),
    );
  }

  static pw.Widget _summaryItem(
    String label,
    String value, {
    bool highlight = false,
  }) {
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
            color: highlight ? _kPrimary : PdfColors.black,
          ),
        ),
      ],
    );
  }

  // ── Print / Share ────────────────────────────────────────────────────────────

  /// Opens the share/print dialog for a PDF.
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) async {
    await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
  }
}
