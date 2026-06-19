import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shared/models/business_info.dart';
import '../models/invoice_model.dart';
import '../models/invoice_item_model.dart';
import '../utils/amount_in_words.dart';

const _kHeaderBg = PdfColor.fromInt(0xFF1E3A5F);
const _kAccent   = PdfColor.fromInt(0xFF3B82F6);
const _kRowOdd   = PdfColor.fromInt(0xFFF8FAFC);
const _kTotalBg  = PdfColor.fromInt(0xFFF8FAFC);
const _kBorder   = PdfColor.fromInt(0xFFE5E7EB);
const _kSizes    = ['2/2', '2/4', '2/6', '2/8', '2/10'];

class InvoicePdfService {
  InvoicePdfService._();

  static Future<Uint8List> generateInvoicePdf({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final doc = pw.Document();

    pw.Font? font;
    pw.Font? fontBold;
    try {
      font     = await PdfGoogleFonts.notoSansRegular();
      fontBold = await PdfGoogleFonts.notoSansBold();
    } catch (_) {}

    pw.ImageProvider? logoImage;
    if (businessInfo.logoUrl != null && businessInfo.logoUrl!.isNotEmpty) {
      try { logoImage = await networkImage(businessInfo.logoUrl!); } catch (_) {}
    }

    final theme   = font != null
        ? pw.ThemeData.withFont(base: font, bold: fontBold ?? font)
        : pw.ThemeData.base();
    final fmt     = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd/MM/yyyy');
    final grouped = _groupItems(invoice.items);

    doc.addPage(pw.MultiPage(
      theme:      theme,
      pageFormat: PdfPageFormat.a4,
      margin:     const pw.EdgeInsets.fromLTRB(28, 28, 28, 28),
      footer:     (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 4),
        child: pw.Text(
          'Page ${ctx.pageNumber} of ${ctx.pagesCount} - Computer generated invoice',
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
        ),
      ),
      build: (ctx) => [
        _buildHeader(invoice, businessInfo, dateFmt, logoImage),
        pw.SizedBox(height: 10),
        _buildCustomerBox(invoice, dateFmt),
        pw.SizedBox(height: 10),
        _buildItemsTable(grouped, fmt),
        pw.SizedBox(height: 8),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 3,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _buildBankDetails(businessInfo),
                  pw.SizedBox(height: 8),
                  _buildAmountInWords(invoice),
                ],
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(flex: 2, child: _buildTaxSummary(invoice, fmt)),
          ],
        ),
        pw.SizedBox(height: 8),
        _buildSignature(businessInfo),
      ],
    ));

    return doc.save();
  }

  static Future<void> previewInvoice({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final bytes = await generateInvoicePdf(invoice: invoice, businessInfo: businessInfo);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: '${invoice.invoiceNumber}.pdf',
    );
  }

  static Future<void> shareInvoice({
    required InvoiceModel invoice,
    required BusinessInfo businessInfo,
  }) async {
    final bytes = await generateInvoicePdf(invoice: invoice, businessInfo: businessInfo);
    await Printing.sharePdf(bytes: bytes, filename: '${invoice.invoiceNumber}.pdf');
  }

  static List<_DesignRow> _groupItems(List<InvoiceItemModel> items) {
    final map = <String, _DesignRow>{};
    for (final item in items) {
      final key = (item.designName?.isNotEmpty == true) ? item.designName! : item.description;
      map.putIfAbsent(key, () => _DesignRow(name: key, rate: item.rate));
      final s = item.size;
      if (s != null && _kSizes.contains(s)) {
        map[key]!.sizes[s] = (map[key]!.sizes[s] ?? 0) + item.quantity;
      } else {
        map[key]!.other += item.quantity;
      }
      map[key]!.taxable += item.taxableAmount;
    }
    return map.values.toList();
  }

  static pw.Widget _buildHeader(
    InvoiceModel invoice,
    BusinessInfo info,
    DateFormat dateFmt,
    pw.ImageProvider? logoImage,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          decoration: const pw.BoxDecoration(color: _kHeaderBg),
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null) ...[
                    pw.ClipOval(
                      child: pw.Image(logoImage, width: 36, height: 36, fit: pw.BoxFit.cover),
                    ),
                    pw.SizedBox(width: 10),
                  ],
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(info.businessName,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 14, fontWeight: pw.FontWeight.bold)),
                      if (info.gstin != null)
                        pw.Text('GSTIN: ${info.gstin}',
                            style: const pw.TextStyle(color: PdfColors.white, fontSize: 8)),
                      if (info.phone != null && info.phone!.isNotEmpty)
                        pw.Text('Phone: ${info.phone}',
                            style: const pw.TextStyle(color: PdfColors.white, fontSize: 8)),
                    ],
                  ),
                ],
              ),
              pw.Text('TAX INVOICE',
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 16,
                      fontWeight: pw.FontWeight.bold, letterSpacing: 1.2)),
            ],
          ),
        ),
        pw.Container(
          color: _kRowOdd,
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(_formatAddress(info),
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              pw.Text('Date: ${dateFmt.format(invoice.date)}',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
            ],
          ),
        ),
        pw.Divider(color: _kBorder, height: 1),
      ],
    );
  }

  static pw.Widget _buildCustomerBox(InvoiceModel invoice, DateFormat dateFmt) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _kBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _lbl('BILL TO'),
                pw.SizedBox(height: 3),
                pw.Text(invoice.customerName ?? 'XXX',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                if (invoice.customerGstin != null)
                  pw.Text('GSTIN: ${invoice.customerGstin}',
                      style: const pw.TextStyle(fontSize: 8)),
                if (invoice.customerAddress != null)
                  pw.Text(invoice.customerAddress!,
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                if (invoice.customerState != null)
                  pw.Text(invoice.customerState!,
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              ],
            ),
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _kRowOdd,
              border: pw.Border.all(color: _kBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _lbl('INVOICE DETAILS'),
                pw.SizedBox(height: 3),
                _dRow('Invoice No', invoice.invoiceNumber),
                _dRow('Date', dateFmt.format(invoice.date)),
                _dRow('HSN Code', '7117'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildItemsTable(List<_DesignRow> rows, NumberFormat fmt) {
    final hStyle = pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 8);
    final cStyle = const pw.TextStyle(fontSize: 8);
    const minRows = 10;
    final rowCount = rows.length > minRows ? rows.length : minRows;

    pw.Widget c(String t, {pw.TextAlign? a}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: pw.Text(t, style: cStyle, textAlign: a ?? pw.TextAlign.left),
        );

    return pw.Table(
      border: pw.TableBorder.all(color: _kBorder, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(18),
        1: pw.FlexColumnWidth(3),
        2: pw.FixedColumnWidth(30),
        3: pw.FixedColumnWidth(30),
        4: pw.FixedColumnWidth(30),
        5: pw.FixedColumnWidth(30),
        6: pw.FixedColumnWidth(32),
        7: pw.FixedColumnWidth(44),
        8: pw.FixedColumnWidth(34),
        9: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _kHeaderBg),
          children: ['Sr.', 'Design Name', '2/2', '2/4', '2/6', '2/8', '2/10', 'Rate/Jodi', 'Total Qty', 'Amount']
              .map((h) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: pw.Text(h, style: hStyle,
                        textAlign: (h == 'Sr.' || h == 'Design Name') ? pw.TextAlign.left : pw.TextAlign.center),
                  ))
              .toList(),
        ),
        ...List.generate(rowCount, (i) {
          final bg = i.isOdd ? const pw.BoxDecoration(color: _kRowOdd) : null;
          if (i < rows.length) {
            final r = rows[i];
            return pw.TableRow(
              decoration: bg,
              children: [
                c('${i + 1}', a: pw.TextAlign.center),
                c(r.name),
                ..._kSizes.map((s) => c(r.sizes[s] != null ? _fq(r.sizes[s]!) : '', a: pw.TextAlign.center)),
                c('Rs.${fmt.format(r.rate)}', a: pw.TextAlign.center),
                c(_fq(r.totalQty), a: pw.TextAlign.center),
                c('Rs.${fmt.format(r.taxable)}', a: pw.TextAlign.center),
              ],
            );
          } else {
            return pw.TableRow(
              decoration: bg,
              children: List.generate(10,
                  (_) => pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                      child: pw.Text('', style: cStyle))),
            );
          }
        }),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _kTotalBg),
          children: [
            pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text('')),
            pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: pw.Text('TOTAL', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
            ..._kSizes.map((s) {
              final t = rows.fold<double>(0, (sum, r) => sum + (r.sizes[s] ?? 0));
              return pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: pw.Text(t > 0 ? _fq(t) : '',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                      textAlign: pw.TextAlign.center));
            }),
            pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text('')),
            pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: pw.Text(_fq(rows.fold<double>(0, (s, r) => s + r.totalQty)),
                    style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    textAlign: pw.TextAlign.center)),
            pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: pw.Text('Rs.${NumberFormat('#,##,##0.00', 'en_IN').format(rows.fold<double>(0, (s, r) => s + r.taxable))}',
                    style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    textAlign: pw.TextAlign.center)),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildBankDetails(BusinessInfo info) {
    final hasAny = info.bankName != null ||
        info.bankBranch != null ||
        info.accountNumber != null ||
        info.ifscCode != null;
    if (!hasAny) {
      return pw.SizedBox.shrink();
    }

    // One label+value row, matching the reference image style
    pw.Widget bankRow(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(
            children: [
              pw.SizedBox(
                width: 80,
                child: pw.Text(
                  '$label :',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey800,
                  ),
                ),
              ),
              pw.Text(
                value,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800),
              ),
            ],
          ),
        );

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Title header
          pw.Text(
            'Our Bank Detail :',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey900,
            ),
          ),
          pw.Divider(color: _kBorder, height: 6),
          if (info.bankName != null) bankRow('Bank Name', info.bankName!),
          if (info.bankBranch != null) bankRow('Branch', info.bankBranch!),
          if (info.accountNumber != null) bankRow('Bank Ac No.', info.accountNumber!),
          if (info.ifscCode != null) bankRow('IFSC Code', info.ifscCode!),
        ],
      ),
    );
  }


  static pw.Widget _buildAmountInWords(InvoiceModel invoice) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _kTotalBg, border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _lbl('AMOUNT IN WORDS'),
          pw.SizedBox(height: 3),
          pw.Text(AmountInWords.convert(invoice.total),
              style: pw.TextStyle(fontStyle: pw.FontStyle.italic, fontSize: 8)),
        ],
      ),
    );
  }

  static pw.Widget _buildTaxSummary(InvoiceModel invoice, NumberFormat fmt) {
    final half = (invoice.cgstAmount + invoice.sgstAmount + invoice.igstAmount) / 2;
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _kBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      ),
      child: pw.Column(children: [
        _sRow('Subtotal', 'Rs.${fmt.format(invoice.subtotal)}'),
        if (half > 0) ...[
          _sRow('CGST @ 1.5%', 'Rs.${fmt.format(half)}'),
          _sRow('SGST @ 1.5%', 'Rs.${fmt.format(half)}'),
        ],
        pw.Container(height: 0.5, color: _kBorder),
        _sRow('GRAND TOTAL', 'Rs.${fmt.format(invoice.total)}', bold: true, bg: _kTotalBg),
      ]),
    );
  }

  static pw.Widget _buildSignature(BusinessInfo info) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          _lbl('TERMS & CONDITIONS'),
          pw.SizedBox(height: 3),
          pw.Text('Goods once sold will not be taken back.',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
          pw.Text('Subject to local jurisdiction.',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
        ]),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.SizedBox(height: 20),
          pw.Container(width: 100, height: 0.5, color: PdfColors.grey700),
          pw.SizedBox(height: 3),
          pw.Text('For ${info.businessName}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8)),
          pw.Text('Authorised Signatory',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
        ]),
      ],
    );
  }

  static pw.Widget _lbl(String t) => pw.Text(t,
      style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold,
          color: _kAccent, letterSpacing: 0.4));

  static pw.Widget _dRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('$label:', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            pw.Text(value, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  static pw.Widget _sRow(String label, String value, {bool bold = false, PdfColor? bg}) =>
      pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label,
                style: pw.TextStyle(fontSize: 8,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                    color: PdfColors.grey700)),
            pw.Text(value,
                style: pw.TextStyle(fontSize: 8,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ],
        ),
      );

  static String _fq(double q) => q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(1);

  static String _formatAddress(BusinessInfo info) {
    final parts = <String>[];
    if (info.address?.isNotEmpty == true) parts.add(info.address!);
    if (info.city?.isNotEmpty    == true) parts.add(info.city!);
    if (info.state?.isNotEmpty   == true) parts.add(info.state!);
    return parts.join(', ');
  }
}

class _DesignRow {
  final String name;
  final double rate;
  final Map<String, double> sizes = {};
  double other  = 0;
  double taxable = 0;
  _DesignRow({required this.name, required this.rate});
  double get totalQty => _kSizes.fold<double>(0, (s, k) => s + (sizes[k] ?? 0)) + other;
}