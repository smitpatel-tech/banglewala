import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../features/auth/providers/auth_provider.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../models/gold_models.dart';
import '../../providers/gold_providers.dart';
import '../../utils/gold_calculations.dart';

class GoldHisabTab extends ConsumerStatefulWidget {
  const GoldHisabTab({super.key});

  @override
  ConsumerState<GoldHisabTab> createState() => _GoldHisabTabState();
}

class _GoldHisabTabState extends ConsumerState<GoldHisabTab> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year  = now.year;
    _month = now.month;
  }

  void _prev() => setState(() {
        if (_month == 1) { _month = 12; _year--; }
        else _month--;
      });

  void _next() => setState(() {
        if (_month == 12) { _month = 1; _year++; }
        else _month++;
      });

  String get _hisabMonth => toHisabMonth(DateTime(_year, _month));

  @override
  Widget build(BuildContext context) {
    final hisabAsync = ref.watch(goldHisabSummariesProvider(_hisabMonth));
    final isOwner    = ref.watch(isOwnerProvider);
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime(_year, _month));

    return Column(
      children: [
        // Month selector
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                  onPressed: _prev,
                  icon: const Icon(Icons.chevron_left, color: AppColors.stageGold)),
              Text(monthLabel,
                  style: AppTextStyles.titleMedium
                      .copyWith(fontWeight: FontWeight.bold)),
              IconButton(
                  onPressed: _next,
                  icon: const Icon(Icons.chevron_right,
                      color: AppColors.stageGold)),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        // List
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(goldHisabSummariesProvider(_hisabMonth)),
            child: hisabAsync.when(
              data: (summaries) {
                if (summaries.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 100),
                      EmptyStateWidget(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No Hisab Data',
                        subtitle:
                            'Receive gold work to see monthly hisab here.',
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: summaries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _HisabCard(
                    summary: summaries[i],
                    isOwner: isOwner,
                    hisabMonth: _hisabMonth,
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: ShimmerLoading(itemCount: 4),
              ),
              error: (e, _) => Center(child: Text(formatNetworkError(e))),
            ),
          ),
        ),
      ],
    );
  }
}

class _HisabCard extends StatelessWidget {
  final GoldHisabSummary summary;
  final bool isOwner;
  final String hisabMonth;
  const _HisabCard(
      {required this.summary, required this.isOwner, required this.hisabMonth});

  @override
  Widget build(BuildContext context) {
    final remaining = summary.remainingBalance;

    return GestureDetector(
      onTap: () => context.push(
        '/manufacturing/gold/hisab/${summary.workerId}',
        extra: {'hisabMonth': hisabMonth, 'workerName': summary.workerName},
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: summary.isSettled
                  ? AppColors.success.withValues(alpha: 0.4)
                  : AppColors.border),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Avatar
                  CircleAvatar(
                    radius: 22,
                    backgroundColor:
                        AppColors.stageGold.withValues(alpha: 0.12),
                    child: Text(
                      summary.workerName.isNotEmpty
                          ? summary.workerName[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                          color: AppColors.stageGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(summary.workerName,
                            style: AppTextStyles.titleMedium),
                        if (summary.contact != null)
                          Text(summary.contact!,
                              style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                  if (summary.isSettled)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.check_circle,
                            size: 12, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text('Settled',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.success)),
                      ]),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              // Stats grid
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _stat('Weight',
                        '${summary.totalWeightKg.toStringAsFixed(3)} kg'),
                    _vd(),
                    _stat('Rate',
                        '₹${summary.defaultRate.toStringAsFixed(0)}/kg'),
                    _vd(),
                    _stat('Earned',
                        '₹${summary.totalEarned.toStringAsFixed(0)}',
                        color: AppColors.primary),
                    _vd(),
                    _stat('Due',
                        '₹${remaining.toStringAsFixed(0)}',
                        color: remaining > 0
                            ? AppColors.warning
                            : AppColors.success),
                  ],
                ),
              ),
              if (isOwner && !summary.isSettled) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => context.push(
                      '/manufacturing/gold/hisab/${summary.workerId}',
                      extra: {
                        'hisabMonth': hisabMonth,
                        'workerName': summary.workerName
                      },
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 16),
                    label: const Text('Pay / Settle'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.stageGold,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, {Color? color}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 9, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color ?? AppColors.textPrimary)),
        ],
      );

  Widget _vd() =>
      Container(height: 28, width: 1, color: AppColors.border);
}
