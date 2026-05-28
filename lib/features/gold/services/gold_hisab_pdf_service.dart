import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/models/business_info.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/services/karigar_pdf_service.dart';
import '../models/gold_models.dart';

export '../../../shared/models/business_info.dart';

/// Gold karigar hisab PDF — delegates all rendering to [KarigarPdfService].
///
/// Columns: # | Date Given | Date Received | Design | Weight Given(kg) | Weight Rcvd(kg) | Rejection(g) | Rate(₹/kg) | Amount
class GoldHisabPdfService {
  static Future<Uint8List> generateHisabPdf({
    required WorkerModel karigar,
    required List<GoldTransactionModel> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
  }) async {
    final currencyFmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');

    // ── Totals ────────────────────────────────────────────────────────────────
    double totalWeightGiven    = 0;
    double totalWeightReceived = 0;
    double totalRejectionWt    = 0;
    double totalAmount         = 0;
    for (final t in transactions) {
      totalWeightGiven    += t.weightGiven;
      totalWeightReceived += t.weightReceived ?? 0;
      totalRejectionWt    += t.rejectionWeightGrams;
      totalAmount         += t.amountPayable ?? 0;
    }
    double toKg(double g) => g / 1000.0;

    // ── Columns: # | Date Given | Date Received | Design | Given(kg) | Rcvd(kg) | Rej(g) | Rate | Amount ──
    const columns = [
      PdfColumn(header: '#',             width: pw.FixedColumnWidth(28)),
      PdfColumn(header: 'Date\nGiven',   width: pw.FixedColumnWidth(62)),
      PdfColumn(header: 'Date\nRcvd',    width: pw.FixedColumnWidth(62)),
      PdfColumn(header: 'Design',        width: pw.FlexColumnWidth(2), alignLeft: true),
      PdfColumn(header: 'Given\n(kg)',   width: pw.FixedColumnWidth(52)),
      PdfColumn(header: 'Rcvd\n(kg)',    width: pw.FixedColumnWidth(52)),
      PdfColumn(header: 'Rej\n(g)',      width: pw.FixedColumnWidth(40)),
      PdfColumn(header: 'Rate\n(₹/kg)', width: pw.FixedColumnWidth(52)),
      PdfColumn(header: 'Amount\n(₹)',   width: pw.FixedColumnWidth(62)),
    ];

    return KarigarPdfService.generate<GoldTransactionModel>(
      karigar:      karigar,
      transactions: transactions,
      year:         year,
      month:        month,
      businessInfo: businessInfo,
      stageLabel:   'Gold Karigar Hisab',
      columns:      columns,
      rowBuilder: (t, i) => [
        '${i + 1}',
        dateFmt.format(t.assignedDate),
        t.receivedDate != null ? dateFmt.format(t.receivedDate!) : '—',
        t.designName ?? t.designNumber ?? 'Unknown',
        toKg(t.weightGiven).toStringAsFixed(3),
        t.weightReceived != null ? toKg(t.weightReceived!).toStringAsFixed(3) : '—',
        t.rejectionWeightGrams > 0 ? t.rejectionWeightGrams.toStringAsFixed(2) : '—',
        currencyFmt.format(t.rate),
        t.amountPayable != null ? '₹ ${currencyFmt.format(t.amountPayable!)}' : '—',
      ],
      totalsBuilder: () => [
        '', '', '', 'TOTAL',
        toKg(totalWeightGiven).toStringAsFixed(3),
        toKg(totalWeightReceived).toStringAsFixed(3),
        totalRejectionWt > 0 ? totalRejectionWt.toStringAsFixed(2) : '—',
        '',
        '₹ ${currencyFmt.format(totalAmount)}',
      ],
      summaryBuilder: () => [
        SummaryItem('Total Batches',   '${transactions.length}'),
        SummaryItem('Wt. Given',       '${toKg(totalWeightGiven).toStringAsFixed(3)} kg'),
        SummaryItem('Wt. Received',    '${toKg(totalWeightReceived).toStringAsFixed(3)} kg'),
        SummaryItem('Rejection',       '${totalRejectionWt.toStringAsFixed(2)} g'),
        SummaryItem('Total Payable',   '₹ ${currencyFmt.format(totalAmount)}', highlight: true),
      ],
    );
  }

  /// Opens the share/print dialog for a PDF.
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) =>
      KarigarPdfService.printOrShare(pdfBytes, fileName);
}
