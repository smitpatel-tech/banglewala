import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/models/business_info.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/services/karigar_pdf_service.dart';
import '../models/polish_models.dart';

export '../../../shared/models/business_info.dart';

/// Polish karigar hisab PDF — delegates all rendering to [KarigarPdfService].
///
/// Columns: # | Date Given | Date Received | Design | Sets Given | Sets Rcvd | Rate(₹/set) | Amount
class PolishHisabPdfService {
  static Future<Uint8List> generateHisabPdf({
    required WorkerModel karigar,
    required List<PolishTransactionModel> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
  }) async {
    final currencyFmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');

    // ── Totals ────────────────────────────────────────────────────────────────
    double totalSetsGiven    = 0;
    double totalSetsReceived = 0;
    double totalRejection    = 0;
    double totalAmount       = 0;
    for (final t in transactions) {
      totalSetsGiven    += t.setsGiven;
      totalSetsReceived += t.setsReceived ?? 0;
      totalRejection    += t.rejectionWeightGrams;
      totalAmount       += t.amountPayable ?? 0;
    }

    // ── Columns: # | Date Given | Date Received | Design | Sets Given | Sets Rcvd | Rate | Amount ──
    const columns = [
      PdfColumn(header: '#',                width: pw.FixedColumnWidth(28)),
      PdfColumn(header: 'Date\nGiven',      width: pw.FlexColumnWidth(2)),
      PdfColumn(header: 'Date\nRcvd',       width: pw.FlexColumnWidth(2)),
      PdfColumn(header: 'Design',           width: pw.FlexColumnWidth(3), alignLeft: true),
      PdfColumn(header: 'Sets\nGiven',      width: pw.FlexColumnWidth(2)),
      PdfColumn(header: 'Sets\nRcvd',       width: pw.FlexColumnWidth(2)),
      PdfColumn(header: 'Rate\n(₹/set)',    width: pw.FlexColumnWidth(2)),
      PdfColumn(header: 'Amount\n(₹)',      width: pw.FlexColumnWidth(2)),
    ];

    return KarigarPdfService.generate<PolishTransactionModel>(
      karigar:      karigar,
      transactions: transactions,
      year:         year,
      month:        month,
      businessInfo: businessInfo,
      stageLabel:   'Polish Karigar Hisab',
      columns:      columns,
      rowBuilder: (t, i) => [
        '${i + 1}',
        dateFmt.format(t.assignedDate),
        t.receivedDate != null ? dateFmt.format(t.receivedDate!) : '—',
        t.designName ?? t.designNumber ?? 'Unknown',
        t.setsGiven.toStringAsFixed(1),
        t.setsReceived?.toStringAsFixed(1) ?? '—',
        t.rate.toStringAsFixed(2),
        t.amountPayable != null ? '₹ ${currencyFmt.format(t.amountPayable!)}' : '—',
      ],
      totalsBuilder: () => [
        '', '', '', 'TOTAL',
        totalSetsGiven.toStringAsFixed(1),
        totalSetsReceived.toStringAsFixed(1),
        '',
        '₹ ${currencyFmt.format(totalAmount)}',
      ],
      summaryBuilder: () => [
        SummaryItem('Total Batches',  '${transactions.length}'),
        SummaryItem('Sets Given',     totalSetsGiven.toStringAsFixed(1)),
        SummaryItem('Sets Received',  totalSetsReceived.toStringAsFixed(1)),
        SummaryItem('Rejection',      '${totalRejection.toStringAsFixed(2)} g'),
        SummaryItem('Total Payable',  '₹ ${currencyFmt.format(totalAmount)}', highlight: true),
      ],
    );
  }

  /// Opens the share/print dialog for a PDF.
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) =>
      KarigarPdfService.printOrShare(pdfBytes, fileName);
}
