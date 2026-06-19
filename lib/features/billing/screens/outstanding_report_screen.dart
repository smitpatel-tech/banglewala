import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/error_formatter.dart';
import '../repositories/invoices_repository.dart';

// ── Outstanding Report Screen ────────────────────────────────────────────────

class OutstandingReportScreen extends ConsumerStatefulWidget {
  const OutstandingReportScreen({super.key});

  @override
  ConsumerState<OutstandingReportScreen> createState() =>
      _OutstandingReportScreenState();
}

class _OutstandingReportScreenState
    extends ConsumerState<OutstandingReportScreen> {
  String? _ageFilter;
  final String _sort = 'date_asc';

  @override
  Widget build(BuildContext context) {
    final params = (
      customerId: null,
      ageFilter: _ageFilter,
      sort: _sort,
    );
    final dataAsync = ref.watch(outstandingInvoicesProvider(params));
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yy');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Outstanding Dues', style: AppTextStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          // Filter pills
          _buildFilterRow(),

          Expanded(
            child: dataAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(formatNetworkError(e),
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.error)),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 64, color: AppColors.success),
                        const SizedBox(height: 12),
                        Text('No outstanding invoices!',
                            style: AppTextStyles.headlineSmall),
                        Text('All invoices are fully paid.',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                  );
                }

                // Total outstanding
                final totalOut = rows.fold<double>(
                  0,
                  (sum, r) =>
                      sum +
                      (double.tryParse(
                              r['balance_due']?.toString() ?? '0') ??
                          0),
                );

                return Column(
                  children: [
                    // Summary strip
                    Container(
                      width: double.infinity,
                      color: AppColors.errorLight,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Text('${rows.length} invoices outstanding',
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.error)),
                          const Spacer(),
                          Text('Total: ₹${fmt.format(totalOut)}',
                              style: AppTextStyles.bodyMediumMedium
                                  .copyWith(color: AppColors.error)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: rows.length,
                        separatorBuilder: (ctx, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final row = rows[i];
                          final days = row['days_outstanding'] as int? ?? 0;
                          final balance = double.tryParse(
                                  row['balance_due']?.toString() ?? '0') ??
                              0;
                          final status = row['payment_status'] as String?;
                          final dateStr = row['date'] as String?;
                          final date = dateStr != null
                              ? DateTime.tryParse(dateStr)
                              : null;

                          final urgencyColor = days > 60
                              ? AppColors.error
                              : days > 30
                                  ? AppColors.warning
                                  : AppColors.textSecondary;

                          return GestureDetector(
                            onTap: () => context
                                .push('/billing/invoices/${row['id']}'),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          row['invoice_number'] as String? ??
                                              '—',
                                          style: AppTextStyles
                                              .bodyMediumMedium
                                              .copyWith(
                                                  color: AppColors.primary),
                                        ),
                                        Text(
                                          row['business_name'] as String? ??
                                              '—',
                                          style: AppTextStyles.bodySmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            if (date != null)
                                              Text(
                                                dateFmt.format(date),
                                                style: AppTextStyles.caption
                                                    .copyWith(
                                                        color: AppColors
                                                            .textSecondary),
                                              ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: urgencyColor
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                '$days days',
                                                style: AppTextStyles.caption
                                                    .copyWith(
                                                        color: urgencyColor),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '₹${fmt.format(balance)}',
                                        style: AppTextStyles.bodyMediumMedium
                                            .copyWith(
                                                color: AppColors.error),
                                      ),
                                      if (status != null)
                                        Container(
                                          margin: const EdgeInsets.only(top: 4),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: status == 'partial'
                                                ? AppColors.warningLight
                                                : AppColors.errorLight,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            status.toUpperCase(),
                                            style: AppTextStyles.caption
                                                .copyWith(
                                              color: status == 'partial'
                                                  ? AppColors.warning
                                                  : AppColors.error,
                                            ),
                                          ),
                                        ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: AppColors.textHint,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    final filters = [
      (null, 'All'),
      ('this_month', 'This Month'),
      ('1_30', '1–30 days'),
      ('31_60', '31–60 days'),
      ('60_plus', '60+ days'),
    ];

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final isSelected = _ageFilter == f.$1;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _ageFilter = f.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    f.$2,
                    style: AppTextStyles.caption.copyWith(
                      color: isSelected
                          ? Colors.white
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
