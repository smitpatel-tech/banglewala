import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/supabase_service.dart';
import '../../../shared/models/business_info.dart';
import '../models/gold_models.dart';
import '../providers/gold_providers.dart';
import '../services/gold_hisab_pdf_service.dart';
import '../utils/gold_calculations.dart';

class GoldHisabDetailScreen extends ConsumerStatefulWidget {
  final String workerId;
  final String hisabMonth;
  final String? workerName;

  const GoldHisabDetailScreen({
    super.key,
    required this.workerId,
    required this.hisabMonth,
    this.workerName,
  });

  @override
  ConsumerState<GoldHisabDetailScreen> createState() =>
      _GoldHisabDetailScreenState();
}

class _GoldHisabDetailScreenState
    extends ConsumerState<GoldHisabDetailScreen> {

  @override
  void dispose() {
    super.dispose();
  }

  String get _monthLabel {
    final (yr, mo) = parseHisabMonth(widget.hisabMonth);
    return DateFormat('MMMM yyyy').format(DateTime(yr, mo));
  }

  Future<void> _generatePdf(
      BuildContext context, dynamic karigar, dynamic transactions) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Generating PDF statement...')),
      );

      final response = await SupabaseService.client
          .from('business_settings')
          .select()
          .limit(1)
          .maybeSingle();

      BusinessInfo businessInfo;
      if (response != null) {
        businessInfo = BusinessInfo(
          name:    response['business_name'] as String? ?? 'Banglewala',
          address: response['address'] as String?,
          phone:   response['phone'] as String?,
          gstin:   response['gstin'] as String?,
          logoUrl: response['logo_url'] as String?,
        );
      } else {
        businessInfo = const BusinessInfo(name: 'Banglewala');
      }

      final (yr, mo) = parseHisabMonth(widget.hisabMonth);

      final pdfBytes = await GoldHisabPdfService.generateHisabPdf(
        karigar:      karigar,
        transactions: transactions,
        year:         yr,
        month:        mo,
        businessInfo: businessInfo,
      );

      final monthStr = DateFormat('MMM_yyyy').format(DateTime(yr, mo));
      final fileName = '${karigar.name}_$monthStr.pdf'
          .replaceAll(' ', '_');

      await GoldHisabPdfService.printOrShare(pdfBytes, fileName);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate PDF: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final key     = (workerId: widget.workerId, hisabMonth: widget.hisabMonth);
    final txAsync = ref.watch(goldHisabDetailProvider(key));
    final workerAsync = ref.watch(goldWorkerProvider(widget.workerId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.workerName ?? 'Karigar Hisab',
              style: const TextStyle(
                  color: Colors.black87,
                  fontWeight: FontWeight.w700,
                  fontSize: 18),
            ),
            Text(
              _monthLabel,
              style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.stageGold, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      body: txAsync.when(
        data: (transactions) {
          if (transactions.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long_outlined,
                      size: 56, color: AppColors.textSecondary),
                  SizedBox(height: 16),
                  Text('No completed gold work this month.',
                      style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            );
          }

          double totalWeightG = 0;
          double totalEarned  = 0;
          double totalRejWt   = 0;

          for (final t in transactions) {
            totalWeightG += t.weightReceived ?? 0;
            totalEarned  += t.amountPayable ?? 0;
            totalRejWt   += t.rejectionWeightGrams;
          }

          final isSettled = transactions.any((t) => t.isSettled);

          return Column(
            children: [
              _SummaryCard(
                totalWeightKg: totalWeightG / 1000,
                totalEarned:   totalEarned,
                totalRejWt:    totalRejWt,
                isSettled:     isSettled,
                month:         _monthLabel,
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  itemCount: transactions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _TxCard(tx: transactions[i]),
                ),
              ),
              _Footer(
                totalEarned:  totalEarned,
                workerAsync:  workerAsync,
                transactions: transactions,
                onGeneratePdf: _generatePdf,
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(formatNetworkError(e))),
      ),
    );
  }
}

// ─── Summary Card ─────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final double totalWeightKg;
  final double totalEarned;
  final double totalRejWt;
  final bool isSettled;
  final String month;
  const _SummaryCard({
    required this.totalWeightKg,
    required this.totalEarned,
    required this.totalRejWt,
    required this.isSettled,
    required this.month,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.stageGold,
            AppColors.stageGold.withRed(210),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.stageGold.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Monthly Summary',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500),
              ),
              if (isSettled)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Settled',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _sumStat('Weight', '${totalWeightKg.toStringAsFixed(2)} kg'),
              _vd(),
              _sumStat(
                  'Rej Wt', '${(totalRejWt / 1000).toStringAsFixed(2)} kg'),
              _vd(),
              _sumStat('Earned', '₹${totalEarned.toStringAsFixed(2)}',
                  big: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sumStat(String label, String value, {bool big = false}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label,
          style: const TextStyle(color: Colors.white70, fontSize: 10)),
      const SizedBox(height: 4),
      Text(value,
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: big ? 20 : 14)),
    ]);
  }

  Widget _vd() => Container(
      height: 30, width: 1, color: Colors.white.withValues(alpha: 0.25));
}

// ─── Transaction Card ─────────────────────────────────────────────────────────

class _TxCard extends StatelessWidget {
  final GoldTransactionModel tx;
  const _TxCard({required this.tx});

  @override
  Widget build(BuildContext context) {
    final assignDate = DateFormat('dd MMM').format(tx.assignedDate);
    final rcvDate = tx.receivedDate != null
        ? DateFormat('dd MMM').format(tx.receivedDate!)
        : '—';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '#GLD-${tx.id.substring(0, 6).toUpperCase()}',
                style: const TextStyle(
                    fontFamily: 'Courier',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: AppColors.stageGold),
              ),
              Text('₹${(tx.amountPayable ?? 0).toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.primary)),
            ],
          ),
          if (tx.designName != null) ...[
            const SizedBox(height: 4),
            Text('${tx.designNumber ?? ''} — ${tx.designName}',
                style: AppTextStyles.bodySmall),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              _dateChip('Given', assignDate),
              const SizedBox(width: 8),
              _dateChip('Rcvd', rcvDate, color: AppColors.success),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _tag('${((tx.weightReceived ?? 0) / 1000).toStringAsFixed(2)} kg'),
              if (tx.rejectionBanglesCount > 0) ...[
                const SizedBox(width: 6),
                _tag('${tx.rejectionBanglesCount} rej',
                    color: AppColors.error),
              ],
              const Spacer(),
              Text('@ ₹${tx.rate.toStringAsFixed(2)}/kg',
                  style: AppTextStyles.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dateChip(String label, String value, {Color? color}) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text('$label: ',
          style: const TextStyle(
              fontSize: 11, color: AppColors.textSecondary)),
      Text(value,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.textPrimary)),
    ]);
  }

  Widget _tag(String label, {Color? color}) {
    final c = color ?? AppColors.stageGold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w600, color: c)),
    );
  }
}

// ─── Footer ───────────────────────────────────────────────────────────────────

class _Footer extends StatelessWidget {
  final double totalEarned;
  final AsyncValue<dynamic> workerAsync;
  final List<GoldTransactionModel> transactions;
  final Future<void> Function(BuildContext, dynamic, dynamic) onGeneratePdf;

  const _Footer({
    required this.totalEarned,
    required this.workerAsync,
    required this.transactions,
    required this.onGeneratePdf,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Total Payable',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              Text('₹${totalEarned.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary)),
            ]),
            if (workerAsync.value != null)
              ElevatedButton.icon(
                onPressed: () =>
                    onGeneratePdf(context, workerAsync.value!, transactions),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.picture_as_pdf, size: 20),
                label: const Text('PDF',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      ),
    );
  }
}
