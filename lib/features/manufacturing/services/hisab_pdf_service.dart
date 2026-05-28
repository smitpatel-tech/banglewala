import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/models/business_info.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../../../shared/services/karigar_pdf_service.dart';

// Re-export BusinessInfo so existing screen imports still work.
export '../../../shared/models/business_info.dart';

/// Raw-bangles karigar hisab PDF — delegates all rendering to [KarigarPdfService].
class HisabPdfService {
  static Future<Uint8List> generateHisabPdf({
    required WorkerModel karigar,
    required List<StageTransactionModel> transactions,
    required int year,
    required int month,
    required BusinessInfo businessInfo,
    required double netMetalBalance,
  }) async {
    final currencyFmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');

    // ── Totals ────────────────────────────────────────────────────────────────
    double totalGiven = 0;
    double totalReceived = 0;
    double totalAmount = 0;
    for (final t in transactions) {
      totalGiven += t.weightGiven ?? 0;
      totalReceived += t.weightReceived ?? 0;
      totalAmount += t.amountPayable ?? 0;
    }
    double toKg(double g) => g / 1000.0;

    // ── Columns: # | Date Given | Date Received | Design | Given(kg) | Rcvd(kg) | Rate | Amount ──
    const columns = [
      PdfColumn(header: '#',           width: pw.FixedColumnWidth(30)),
      PdfColumn(header: 'Date\nGiven', width: pw.FixedColumnWidth(62)),
      PdfColumn(header: 'Date\nRcvd',  width: pw.FixedColumnWidth(62)),
      PdfColumn(header: 'Design',      width: pw.FlexColumnWidth(2), alignLeft: true),
      PdfColumn(header: 'Given\n(kg)', width: pw.FixedColumnWidth(52)),
      PdfColumn(header: 'Rcvd\n(kg)',  width: pw.FixedColumnWidth(52)),
      PdfColumn(header: 'Rate\n(₹/kg)',width: pw.FixedColumnWidth(48)),
      PdfColumn(header: 'Amount\n(₹)', width: pw.FixedColumnWidth(62)),
    ];

    return KarigarPdfService.generate<StageTransactionModel>(
      karigar:      karigar,
      transactions: transactions,
      year:         year,
      month:        month,
      businessInfo: businessInfo,
      stageLabel:   'Raw Bangles Karigar Hisab',
      columns:      columns,
      rowBuilder: (t, i) {
        final design = t.designNumber != null
            ? '${t.designNumber}${t.designName != null ? "\n${t.designName}" : ""}'
            : '—';
        return [
          '${i + 1}',
          dateFmt.format(t.transactionDate),
          t.receiveDate != null ? dateFmt.format(t.receiveDate!) : '—',
          design,
          t.weightGiven    != null ? toKg(t.weightGiven!).toStringAsFixed(3)    : '—',
          t.weightReceived != null ? toKg(t.weightReceived!).toStringAsFixed(3) : '—',
          t.rate           != null ? currencyFmt.format(t.rate!)                : '—',
          t.amountPayable  != null ? '₹ ${currencyFmt.format(t.amountPayable!)}' : '—',
        ];
      },
      totalsBuilder: () => [
        '', '', '', 'TOTAL',
        toKg(totalGiven).toStringAsFixed(3),
        toKg(totalReceived).toStringAsFixed(3),
        '',
        '₹ ${currencyFmt.format(totalAmount)}',
      ],
      summaryBuilder: () => [
        SummaryItem('Total Batches',  '${transactions.length}'),
        SummaryItem('Metal Given',    '${toKg(totalGiven).toStringAsFixed(3)} kg'),
        SummaryItem('Metal Received', '${toKg(totalReceived).toStringAsFixed(3)} kg'),
        SummaryItem('Metal Diff',     '${toKg(totalGiven - totalReceived).toStringAsFixed(3)} kg'),
        SummaryItem('Net Metal Bal.', '${netMetalBalance.toStringAsFixed(3)} kg'),
        SummaryItem('Total Payable',  '₹ ${currencyFmt.format(totalAmount)}', highlight: true),
      ],
    );
  }

  /// Opens the share/print dialog for a PDF.
  static Future<void> printOrShare(Uint8List pdfBytes, String fileName) =>
      KarigarPdfService.printOrShare(pdfBytes, fileName);
}
