import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../core/services/supabase_service.dart';
import '../../manufacturing/services/hisab_pdf_service.dart' show BusinessInfo;
import '../models/polish_models.dart';
import '../providers/polish_providers.dart';
import '../services/polish_hisab_pdf_service.dart';
import '../utils/polish_calculations.dart';

class PolishHisabDetailScreen extends ConsumerStatefulWidget {
  final String workerId;
  final String hisabMonth;
  final String? workerName;

  const PolishHisabDetailScreen({
    super.key,
    required this.workerId,
    required this.hisabMonth,
    this.workerName,
  });

  @override
  ConsumerState<PolishHisabDetailScreen> createState() =>
      _PolishHisabDetailScreenState();
}

class _PolishHisabDetailScreenState
    extends ConsumerState<PolishHisabDetailScreen> {
  bool _showSettleSheet = false;

  // Payment controllers
  final _amountCtrl = TextEditingController();
  String _paymentMode = 'cash';
  final _referenceCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    _referenceCtrl.dispose();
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
          name: response['business_name'] as String? ?? 'Banglewala',
          address: response['address'] as String?,
          phone: response['phone'] as String?,
          gstin: response['gstin'] as String?,
          logoUrl: response['logo_url'] as String?,
        );
      } else {
        businessInfo = const BusinessInfo(name: 'Banglewala');
      }

      final (yr, mo) = parseHisabMonth(widget.hisabMonth);

      final pdfBytes = await PolishHisabPdfService.generateHisabPdf(
        karigar: karigar,
        transactions: transactions,
        year: yr,
        month: mo,
        businessInfo: businessInfo,
      );

      final monthStr = DateFormat('MMM_yyyy').format(DateTime(yr, mo));
      final fileName = '${karigar.name}_PolishHisab_$monthStr.pdf'.replaceAll(' ', '_');

      await PolishHisabPdfService.printOrShare(pdfBytes, fileName);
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
    final key = (workerId: widget.workerId, hisabMonth: widget.hisabMonth);
    final txAsync = ref.watch(polishHisabDetailProvider(key));
    final isOwner = ref.watch(isOwnerProvider);
    final settleState = ref.watch(polishSettleProvider);
    final profile = ref.watch(currentProfileProvider);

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
                  color: AppColors.stagePolish,
                  fontWeight: FontWeight.w600),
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
                  Text('No completed work this month.',
                      style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            );
          }

          // Aggregate totals
          double totalSets   = 0;
          double totalEarned = 0;
          double totalRejWt  = 0;

          for (final t in transactions) {
            totalSets    += t.setsReceived ?? 0;
            totalEarned  += t.amountPayable ?? 0;
            totalRejWt   += t.rejectionWeightGrams;
          }

          final isSettled = transactions.any((t) => t.isSettled);

          return Column(
            children: [
              // Summary header
              _SummaryCard(
                totalSets:   totalSets,
                totalEarned: totalEarned,
                totalRejWt:  totalRejWt,
                isSettled:   isSettled,
                month:       _monthLabel,
              ),

              // Transaction list
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  itemCount: transactions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _TxCard(tx: transactions[i]),
                ),
              ),

              // Footer
              _Footer(
                isSettled: isSettled,
                totalEarned: totalEarned,
                onSettle: () => setState(() => _showSettleSheet = true),
                settleState: settleState,
                isOwner: isOwner,
                workerAsync: ref.watch(polishWorkerProvider(widget.workerId)),
                transactions: transactions,
                onGeneratePdf: _generatePdf,
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),

      // Settle bottom sheet
      bottomSheet: _showSettleSheet
          ? _SettleSheet(
              totalEarned: (txAsync.value ?? []).fold(
                      0.0, (s, t) => s + (t.amountPayable ?? 0)),
              amountCtrl:   _amountCtrl,
              paymentMode:  _paymentMode,
              referenceCtrl: _referenceCtrl,
              settleState:  settleState,
              onModeChanged: (v) => setState(() => _paymentMode = v),
              onSettle: () async {
                final amount =
                    double.tryParse(_amountCtrl.text) ?? 0;
                final messenger = ScaffoldMessenger.of(context);
                final nav = GoRouter.of(context);
                final ok = await ref
                    .read(polishSettleProvider.notifier)
                    .settle(
                      workerId:    widget.workerId,
                      hisabMonth:  widget.hisabMonth,
                      amountPaid:  amount,
                      paymentMode: _paymentMode,
                      reference:   _referenceCtrl.text.trim().isEmpty
                          ? null
                          : _referenceCtrl.text.trim(),
                      userId:      profile?.id ?? '',
                    );
                if (!mounted) return;
                setState(() => _showSettleSheet = false);
                messenger.showSnackBar(SnackBar(
                  content: Text(ok
                      ? '✓ Month settled! ₹${amount.toStringAsFixed(0)} paid.'
                      : 'Error: ${ref.read(polishSettleProvider).error}'),
                  backgroundColor:
                      ok ? AppColors.success : AppColors.error,
                ));
                if (ok) nav.pop();
              },
              onClose: () => setState(() => _showSettleSheet = false),
            )
          : null,
    );
  }
}

// ─── Summary Card ─────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final double totalSets;
  final double totalEarned;
  final double totalRejWt;
  final bool isSettled;
  final String month;
  const _SummaryCard({
    required this.totalSets,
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
            AppColors.stagePolish,
            AppColors.stagePolish.withBlue(200),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.stagePolish.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Monthly Summary',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500),
              ),
              if (isSettled)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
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
              _sumStat('Sets', totalSets.toStringAsFixed(2)),
              _vd(),
              _sumStat('Rej Wt',
                  '${(totalRejWt / 1000).toStringAsFixed(3)}kg'),
              _vd(),
              _sumStat('Earned', '₹${totalEarned.toStringAsFixed(0)}',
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
      height: 30,
      width: 1,
      color: Colors.white.withValues(alpha: 0.25));
}

// ─── Transaction Card ─────────────────────────────────────────────────────────

class _TxCard extends StatelessWidget {
  final PolishTransactionModel tx;
  const _TxCard({required this.tx});

  @override
  Widget build(BuildContext context) {
    final assignDate =
        DateFormat('dd MMM').format(tx.assignedDate);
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
                '#PLH-${tx.id.substring(0, 6).toUpperCase()}',
                style: const TextStyle(
                    fontFamily: 'Courier',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: AppColors.stagePolish),
              ),
              Text('₹${(tx.amountPayable ?? 0).toStringAsFixed(0)}',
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
          // Stats
          Row(
            children: [
              _tag('${(tx.setsReceived ?? 0).toStringAsFixed(2)} sets'),
              if (tx.rejectionBanglesCount > 0) ...[
                const SizedBox(width: 6),
                _tag('${tx.rejectionBanglesCount} rej',
                    color: AppColors.error),
              ],
              const Spacer(),
              Text('@ ₹${tx.rate.toString()}/set',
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
    final c = color ?? AppColors.stagePolish;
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
  final bool isSettled;
  final double totalEarned;
  final VoidCallback onSettle;
  final PolishActionState settleState;
  final bool isOwner;
  final AsyncValue<dynamic> workerAsync;
  final List<PolishTransactionModel> transactions;
  final Future<void> Function(BuildContext, dynamic, dynamic) onGeneratePdf;

  const _Footer({
    required this.isSettled,
    required this.totalEarned,
    required this.onSettle,
    required this.settleState,
    required this.isOwner,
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
            Row(
              children: [
                if (workerAsync.value != null)
                  ElevatedButton.icon(
                    onPressed: () => onGeneratePdf(context, workerAsync.value!, transactions),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.picture_as_pdf, size: 20),
                    label: const Text('PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                if (isOwner) ...[
                  const SizedBox(width: 8),
                  if (isSettled)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.check_circle,
                            color: AppColors.success, size: 16),
                        SizedBox(width: 6),
                        Text('Settled',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.success)),
                      ]),
                    )
                  else
                    FilledButton(
                      onPressed:
                          settleState.isLoading ? null : onSettle,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.stagePolish,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Settle'),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Settle Bottom Sheet ──────────────────────────────────────────────────────

class _SettleSheet extends StatelessWidget {
  final double totalEarned;
  final TextEditingController amountCtrl;
  final String paymentMode;
  final TextEditingController referenceCtrl;
  final PolishActionState settleState;
  final ValueChanged<String> onModeChanged;
  final VoidCallback onSettle;
  final VoidCallback onClose;

  const _SettleSheet({
    required this.totalEarned,
    required this.amountCtrl,
    required this.paymentMode,
    required this.referenceCtrl,
    required this.settleState,
    required this.onModeChanged,
    required this.onSettle,
    required this.onClose,
  });

  static const _modes = ['cash', 'upi', 'bank_transfer', 'cheque'];

  @override
  Widget build(BuildContext context) {
    // Pre-fill with total if empty
    if (amountCtrl.text.isEmpty) {
      amountCtrl.text = totalEarned.toStringAsFixed(0);
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(blurRadius: 20, color: Colors.black12)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Settle Month',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close)),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          Text('Amount Payable: ₹${totalEarned.toStringAsFixed(0)}',
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 14),
          // Amount field
          TextFormField(
            controller: amountCtrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                  RegExp(r'^\d+\.?\d{0,2}'))
            ],
            decoration: InputDecoration(
              labelText: 'Amount Paid (₹)',
              prefixIcon: const Icon(Icons.currency_rupee_rounded),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 14),
            ),
          ),
          const SizedBox(height: 14),
          // Payment mode selector
          const Text('Payment Mode',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.8)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _modes
                .map((m) => ChoiceChip(
                      label: Text(_modeLabel(m)),
                      selected: paymentMode == m,
                      onSelected: (_) => onModeChanged(m),
                      selectedColor: AppColors.stagePolish
                          .withValues(alpha: 0.15),
                      labelStyle: TextStyle(
                          color: paymentMode == m
                              ? AppColors.stagePolish
                              : AppColors.textPrimary,
                          fontWeight: paymentMode == m
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 12),
                    ))
                .toList(),
          ),
          const SizedBox(height: 14),
          // Reference
          TextFormField(
            controller: referenceCtrl,
            decoration: InputDecoration(
              labelText: 'Reference / UTR (Optional)',
              prefixIcon: const Icon(Icons.receipt_outlined),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 14),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: settleState.isLoading ? null : onSettle,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: settleState.isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : const Text('Confirm Payment',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  String _modeLabel(String m) {
    switch (m) {
      case 'cash':          return 'Cash';
      case 'upi':           return 'UPI';
      case 'bank_transfer': return 'Bank';
      case 'cheque':        return 'Cheque';
      default:              return m;
    }
  }
}
