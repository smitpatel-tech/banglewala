import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shared/models/business_info.dart';
import '../models/invoice_model.dart';
import '../utils/amount_in_words.dart';

// ── PDF Color constants ───────────────────────────────────────────────────────
const _kHeaderBg  = PdfColor.fromInt(0xFF4F46E5);
const _kRowOdd    = PdfColor.fromInt(0xFFF5F6FA);
const _kTotalBg   = PdfColor.fromInt(0xFFEEF2FF);
const _kBorder    = PdfColor.fromInt(0xFFE5E7EB);

// ── InvoicePdfService ─────────────────────────────────────────────────────────

class InvoicePdfService {
  InvoicePdfService._();

  // ── Generate Invoice PDF Bytes ──────────────────────────────────────────────

  /// Generates a GST-compliant tax invoice PDF and returns the raw bytes.
  static Future<Uint8List> generateInvoicePdf({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final doc = pw.Document();

    // Try to load a font
    pw.Font? font;
    pw.Font? fontBold;
    try {
      font = await PdfGoogleFonts.notoSansRegular();
      fontBold = await PdfGoogleFonts.notoSansBold();
    } catch (_) {
      // Use default font if network unavailable
    }

    final theme = font != null
        ? pw.ThemeData.withFont(
            base: font,
            bold: fontBold ?? font,
          )
        : pw.ThemeData.base();

    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd/MM/yyyy');

    doc.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (ctx) => _buildHeader(invoice, businessInfo, dateFmt),
        footer: (ctx) => _buildFooter(ctx),
        build: (ctx) => [
          pw.SizedBox(height: 16),
          _buildCustomerBox(invoice, dateFmt),
          pw.SizedBox(height: 16),
          _buildItemsTable(invoice, fmt),
          pw.SizedBox(height: 12),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 3,
                child: _buildAmountInWords(invoice),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                flex: 2,
                child: _buildTaxSummary(invoice, fmt),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          _buildBankDetails(businessInfo),
          pw.SizedBox(height: 20),
          _buildSignature(businessInfo),
        ],
      ),
    );

    return doc.save();
  }

  // ── Preview ─────────────────────────────────────────────────────────────────

  /// Opens the system print/preview dialog.
  static Future<void> previewInvoice({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final bytes = await generateInvoicePdf(
        invoice: invoice, businessInfo: businessInfo);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: '${invoice.invoiceNumber}.pdf',
    );
  }

  /// Shares the invoice PDF via the system share/print sheet.
  static Future<void> shareInvoice({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final bytes = await generateInvoicePdf(
        invoice: invoice, businessInfo: businessInfo);
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${invoice.invoiceNumber}.pdf',
    );
  }

  // ── Header (printed on every page) ─────────────────────────────────────────

  static pw.Widget _buildHeader(
      InvoiceModel invoice, BusinessInfo info, DateFormat dateFmt) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Top bar with business name + invoice title
        pw.Container(
          decoration: const pw.BoxDecoration(color: _kHeaderBg),
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    info.businessName,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (info.gstin != null)
                    pw.Text(
                      'GSTIN: ${info.gstin}',
                      style: const pw.TextStyle(
                          color: PdfColors.white, fontSize: 10),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'TAX INVOICE',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                  pw.Text(
                    invoice.invoiceNumber,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Business address row
        pw.Container(
          color: _kRowOdd,
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _formatBusinessAddress(info),
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
              pw.Text(
                'Date: ${dateFmt.format(invoice.date)}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          ),
        ),
        pw.Divider(color: _kBorder),
      ],
    );
  }

  // ── Customer info box ───────────────────────────────────────────────────────

  static pw.Widget _buildCustomerBox(InvoiceModel invoice, DateFormat dateFmt) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _kBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _label('BILL TO'),
                pw.SizedBox(height: 4),
                pw.Text(invoice.customerName ?? '—',
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11)),
                if (invoice.customerGstin != null)
                  pw.Text('GSTIN: ${invoice.customerGstin}',
                      style: const pw.TextStyle(fontSize: 9)),
                if (invoice.customerAddress != null)
                  pw.Text(invoice.customerAddress!,
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                if (invoice.customerState != null)
                  pw.Text(invoice.customerState!,
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
              ],
            ),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _kRowOdd,
              border: pw.Border.all(color: _kBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _label('INVOICE DETAILS'),
                pw.SizedBox(height: 4),
                _detailRow('Invoice No', invoice.invoiceNumber),
                _detailRow('Date', dateFmt.format(invoice.date)),
                _detailRow('GST Type',
                    invoice.isInterstate ? 'IGST (Interstate)' : 'CGST+SGST (Intrastate)'),
                _detailRow('HSN Code', '7117'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Items table ─────────────────────────────────────────────────────────────

  static pw.Widget _buildItemsTable(InvoiceModel invoice, NumberFormat fmt) {
    final headerStyle = pw.TextStyle(
        color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9);
    final cellStyle = pw.TextStyle(fontSize: 9);
    final subStyle = const pw.TextStyle(fontSize: 7, color: PdfColors.grey600);

    return pw.Table(
      border: pw.TableBorder.all(color: _kBorder, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(20),   // #
        1: pw.FlexColumnWidth(3.5),   // Design Name
        2: pw.FixedColumnWidth(32),   // Size
        3: pw.FixedColumnWidth(30),   // Qty
        4: pw.FlexColumnWidth(2),     // Rate/Jodi
        5: pw.FlexColumnWidth(2),     // Taxable Amt
        6: pw.FlexColumnWidth(1.5),   // GST
        7: pw.FlexColumnWidth(2),     // Total
      },
      children: [
        // Header row
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _kHeaderBg),
          children: [
            '#', 'Design Name', 'Size', 'Qty', 'Rate/Jodi',
            'Taxable Amt', 'GST (3%)', 'Total',
          ].map((h) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                child: pw.Text(h, style: headerStyle),
              )).toList(),
        ),
        // Data rows
        ...invoice.items.asMap().entries.map((e) {
          final i = e.key;
          final item = e.value;
          final designName = (item.designName != null && item.designName!.isNotEmpty)
              ? item.designName!
              : item.description;
          final subText = (item.designName != null && item.designName!.isNotEmpty &&
                  item.description.isNotEmpty &&
                  item.description != item.designName)
              ? item.description
              : null;

          return pw.TableRow(
            decoration: i.isOdd
                ? const pw.BoxDecoration(color: _kRowOdd)
                : null,
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text('${i + 1}', style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(designName, style: cellStyle),
                    if (subText != null) pw.Text(subText, style: subStyle),
                  ],
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text(item.size ?? '—', style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text(_fmtQty(item.quantity), style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text('₹${fmt.format(item.rate)}', style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text('₹${fmt.format(item.taxableAmount)}', style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text('₹${fmt.format(item.gstAmount)}', style: cellStyle),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Text('₹${fmt.format(item.total)}', style: cellStyle),
              ),
            ],
          );
        }),
      ],
    );
  }

  // ── Amount in words ─────────────────────────────────────────────────────────

  static pw.Widget _buildAmountInWords(InvoiceModel invoice) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _kTotalBg,
        border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _label('AMOUNT IN WORDS'),
          pw.SizedBox(height: 4),
          pw.Text(
            AmountInWords.convert(invoice.total),
            style: pw.TextStyle(
                fontStyle: pw.FontStyle.italic, fontSize: 9),
          ),
        ],
      ),
    );
  }

  // ── Tax summary box ─────────────────────────────────────────────────────────

  static pw.Widget _buildTaxSummary(InvoiceModel invoice, NumberFormat fmt) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          _summaryRow('Subtotal', '₹${fmt.format(invoice.subtotal)}', header: true),
          if (!invoice.isInterstate) ...[
            _summaryRow('CGST @ 1.5%', '₹${fmt.format(invoice.cgstAmount)}'),
            _summaryRow('SGST @ 1.5%', '₹${fmt.format(invoice.sgstAmount)}'),
          ] else
            _summaryRow('IGST @ 3%', '₹${fmt.format(invoice.igstAmount)}'),
          pw.Container(height: 0.5, color: _kBorder),
          _summaryRow(
            'GRAND TOTAL',
            '₹${fmt.format(invoice.total)}',
            isBold: true,
            bgColor: _kTotalBg,
          ),
        ],
      ),
    );
  }

  // ── Bank details ────────────────────────────────────────────────────────────

  static pw.Widget _buildBankDetails(BusinessInfo info) {
    if (info.bankName == null && info.accountNumber == null) {
      return pw.SizedBox.shrink();
    }
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _kRowOdd,
        border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _label('PAYMENT DETAILS'),
          pw.SizedBox(height: 4),
          if (info.bankName != null)
            _detailRow('Bank', info.bankName!),
          if (info.accountNumber != null)
            _detailRow('Account No', info.accountNumber!),
          if (info.ifscCode != null)
            _detailRow('IFSC', info.ifscCode!),
        ],
      ),
    );
  }

  // ── Signature block ─────────────────────────────────────────────────────────

  static pw.Widget _buildSignature(BusinessInfo info) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _label('TERMS & CONDITIONS'),
            pw.SizedBox(height: 4),
            pw.Text('Goods once sold will not be taken back.',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            pw.Text('Subject to local jurisdiction.',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.SizedBox(height: 30),
            pw.Container(
              width: 120,
              height: 0.5,
              color: PdfColors.grey700,
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'For ${info.businessName}',
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, fontSize: 9),
            ),
            pw.Text('Authorised Signatory',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          ],
        ),
      ],
    );
  }

  // ── Page footer ─────────────────────────────────────────────────────────────

  static pw.Widget _buildFooter(pw.Context ctx) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 4),
      child: pw.Text(
        'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  static pw.Widget _label(String text) => pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.grey600,
          letterSpacing: 0.5,
        ),
      );

  static pw.Widget _detailRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('$label:',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
            pw.Text(value,
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  static pw.Widget _summaryRow(
    String label,
    String value, {
    bool header = false,
    bool isBold = false,
    PdfColor? bgColor,
  }) {
    return pw.Container(
      color: bgColor,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight:
                      isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: PdfColors.grey700)),
          pw.Text(value,
              style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight:
                      isBold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }

  static String _fmtQty(double qty) {
    if (qty == qty.roundToDouble()) return qty.toInt().toString();
    return qty.toStringAsFixed(2);
  }

  static String _formatBusinessAddress(BusinessInfo info) {
    final parts = <String>[];
    if (info.address != null && info.address!.isNotEmpty) parts.add(info.address!);
    if (info.city != null && info.city!.isNotEmpty) parts.add(info.city!);
    if (info.state != null && info.state!.isNotEmpty) parts.add(info.state!);
    return parts.join(', ');
  }
}
