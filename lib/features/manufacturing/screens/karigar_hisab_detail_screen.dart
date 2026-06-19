import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/supabase_service.dart';
import '../providers/stage_transaction_provider.dart';
import '../providers/workers_provider.dart';
import '../services/hisab_pdf_service.dart';

class KarigarHisabDetailScreen extends ConsumerStatefulWidget {
  final String workerId;

  const KarigarHisabDetailScreen({super.key, required this.workerId});

  @override
  ConsumerState<KarigarHisabDetailScreen> createState() =>
      _KarigarHisabDetailScreenState();
}

class _KarigarHisabDetailScreenState
    extends ConsumerState<KarigarHisabDetailScreen> {
  late int _selectedYear;
  late int _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
  }

  void _previousMonth() {
    setState(() {
      if (_selectedMonth == 1) {
        _selectedMonth = 12;
        _selectedYear--;
      } else {
        _selectedMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      if (_selectedMonth == 12) {
        _selectedMonth = 1;
        _selectedYear++;
      } else {
        _selectedMonth++;
      }
    });
  }

  Future<void> _generatePdf(
      BuildContext context, dynamic karigar, dynamic transactions) async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Generating PDF statement...')),
      );

      // Fetch business settings directly for the PDF header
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

      final balanceResponse = await SupabaseService.client
          .rpc('get_karigar_metal_balance', params: {'p_worker_id': karigar.id});
      final double netMetalBalance = double.tryParse(balanceResponse.toString()) ?? 0.0;

      final pdfBytes = await HisabPdfService.generateHisabPdf(
        karigar: karigar,
        transactions: transactions,
        year: _selectedYear,
        month: _selectedMonth,
        businessInfo: businessInfo,
        netMetalBalance: netMetalBalance,
      );

      final monthStr = DateFormat('MMM_yyyy').format(DateTime(_selectedYear, _selectedMonth));
      final fileName = '${karigar.name}_$monthStr.pdf'.replaceAll(' ', '_');

      await HisabPdfService.printOrShare(pdfBytes, fileName);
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
    final workerAsync = ref.watch(workerProvider(widget.workerId));
    final hisabKey = (workerId: widget.workerId, year: _selectedYear, month: _selectedMonth);
    final transactionsAsync = ref.watch(hisabProvider(hisabKey));

    final monthLabel = DateFormat('MMMM yyyy').format(DateTime(_selectedYear, _selectedMonth));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: workerAsync.when(
          data: (w) => Text(w?.name ?? 'Karigar Hisab', style: AppTextStyles.headlineSmall),
          loading: () => Text('Loading...', style: AppTextStyles.headlineSmall),
          error: (_, __) => Text('Error', style: AppTextStyles.headlineSmall),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: Column(
        children: [
          // Month Selector
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: AppColors.primary),
                  onPressed: _previousMonth,
                ),
                Text(
                  monthLabel,
                  style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, color: AppColors.primary),
                  onPressed: _nextMonth,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          // Ledger View
          Expanded(
            child: transactionsAsync.when(
              data: (transactions) {
                if (transactions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 48, color: AppColors.textSecondary.withOpacity(0.5)),
                        const SizedBox(height: 16),
                        Text(
                          'No transactions found for $monthLabel',
                          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  );
                }

                double totalAmount = 0;
                for (var t in transactions) {
                  totalAmount += t.amountPayable ?? 0;
                }

                return Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: transactions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final t = transactions[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                // Date Column
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Give: ${DateFormat('dd MMM').format(t.transactionDate)}',
                                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Recv: ${t.receiveDate != null ? DateFormat('dd MMM').format(t.receiveDate!) : '-'}',
                                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.success),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 16),
                                // Design Column
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.designName ?? t.designNumber ?? 'Unknown Design',
                                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Rcvd: ${(t.weightReceived != null ? t.weightReceived! / 1000 : 0).toStringAsFixed(2)} kg',
                                        style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                // Amount Column
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '₹${t.amountPayable?.toStringAsFixed(2) ?? '0.00'}',
                                      style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Rate: ₹${t.rate?.toStringAsFixed(2) ?? '0.00'}',
                                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    // Summary Footer
                    Container(
                      padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: AppColors.border)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Payable', style: AppTextStyles.titleMedium),
                                Text(
                                  '₹${totalAmount.toStringAsFixed(2)}',
                                  style: AppTextStyles.titleLarge.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            ElevatedButton.icon(
                              onPressed: () => _generatePdf(context, workerAsync.value!, transactions),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.picture_as_pdf),
                              label: const Text('Generate PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(formatNetworkError(e))),
            ),
          ),
        ],
      ),
    );
  }
}
