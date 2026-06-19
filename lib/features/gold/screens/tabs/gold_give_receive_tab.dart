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

class GoldGiveReceiveTab extends ConsumerStatefulWidget {
  const GoldGiveReceiveTab({super.key});

  @override
  ConsumerState<GoldGiveReceiveTab> createState() => _GoldGiveReceiveTabState();
}

class _GoldGiveReceiveTabState extends ConsumerState<GoldGiveReceiveTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeAsync    = ref.watch(goldActiveAssignmentsProvider);
    final completedAsync = ref.watch(goldCompletedAssignmentsProvider);
    final cancelledAsync = ref.watch(goldCancelledAssignmentsProvider);
    final isOwner        = ref.watch(isOwnerProvider);

    return Column(
      children: [
        // Sub-tab bar
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabCtrl,
            labelColor: AppColors.stageGold,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.stageGold,
            labelStyle: AppTextStyles.labelLarge,
            tabs: const [
              Tab(text: 'Active'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              // Active
              _buildList(
                asyncValue: activeAsync,
                emptyTitle: 'No Active Work',
                emptySub: 'Tap "Give Work" to assign gold work.',
                isOwner: isOwner,
                showCancel: true,
              ),
              // Completed
              _buildList(
                asyncValue: completedAsync,
                emptyTitle: 'No Completed Work',
                emptySub: 'Received gold work will appear here.',
                isOwner: isOwner,
                showCancel: false,
              ),
              // Cancelled
              _buildList(
                asyncValue: cancelledAsync,
                emptyTitle: 'No Cancelled Work',
                emptySub: 'Cancelled gold assignments appear here.',
                isOwner: isOwner,
                showCancel: false,
              ),
            ],
          ),
        ),
        // Bottom action bar
        _BottomBar(),
      ],
    );
  }

  Widget _buildList({
    required AsyncValue<List<GoldTransactionModel>> asyncValue,
    required String emptyTitle,
    required String emptySub,
    required bool isOwner,
    required bool showCancel,
  }) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(goldActiveAssignmentsProvider);
        ref.invalidate(goldCompletedAssignmentsProvider);
        ref.invalidate(goldCancelledAssignmentsProvider);
      },
      child: asyncValue.when(
        data: (list) {
          if (list.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 100),
                EmptyStateWidget(
                  icon: Icons.list_alt_rounded,
                  title: emptyTitle,
                  subtitle: emptySub,
                ),
              ],
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _AssignmentCard(
              tx: list[i],
              isOwner: isOwner,
              showCancelOption: showCancel,
            ),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: ShimmerLoading(itemCount: 4),
        ),
        error: (e, _) => Center(child: Text(formatNetworkError(e))),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    context.push('/manufacturing/gold/receive-work'),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Receive Work'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    context.push('/manufacturing/gold/give-work'),
                icon: const Icon(Icons.upload_rounded),
                label: const Text('Give Work'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: AppColors.stageGold,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Assignment Card ───────────────────────────────────────────────────────────

class _AssignmentCard extends ConsumerWidget {
  final GoldTransactionModel tx;
  final bool isOwner;
  final bool showCancelOption;
  const _AssignmentCard({
    required this.tx,
    required this.isOwner,
    required this.showCancelOption,
  });

  Color get _statusColor {
    if (tx.isActive)    return AppColors.stageGold;
    if (tx.isCompleted) return AppColors.success;
    return AppColors.error;
  }

  String get _statusLabel {
    if (tx.isActive)    return 'ACTIVE';
    if (tx.isCompleted) return 'COMPLETED';
    return 'CANCELLED';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr    = DateFormat('dd MMM yyyy').format(tx.assignedDate);
    final givenKg    = (tx.weightGiven / 1000).toStringAsFixed(3);
    final cancelState = ref.watch(goldCancelProvider);
    final profile    = ref.watch(currentProfileProvider);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: batch ID + status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '#GLD-${tx.id.substring(0, 6).toUpperCase()}',
                  style: const TextStyle(
                    fontFamily: 'Courier',
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.stageGold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: _statusColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Karigar + design
            Row(
              children: [
                const Icon(Icons.person_outline,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text(tx.workerName ?? '—',
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
            if (tx.designName != null) ...[
              const SizedBox(height: 2),
              Text('${tx.designNumber ?? ''} — ${tx.designName}',
                  style: AppTextStyles.bodySmall),
            ],
            const SizedBox(height: 10),
            // Stats row
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statCol('Given', '$givenKg kg'),
                  if (tx.isCompleted) ...[
                    _divider(),
                    _statCol('Received',
                        '${((tx.weightReceived ?? 0) / 1000).toStringAsFixed(3)} kg'),
                    _divider(),
                    _statCol('Amount',
                        '₹${(tx.amountPayable ?? 0).toStringAsFixed(0)}',
                        color: AppColors.primary),
                    _divider(),
                    _statCol('Rate',
                        '₹${tx.rate.toStringAsFixed(0)}/kg'),
                  ] else ...[
                    _divider(),
                    _statCol('Jodi', tx.setsGiven.toStringAsFixed(0)),
                    _divider(),
                    _statCol('Rate', '₹${tx.rate.toStringAsFixed(0)}/kg'),
                  ],
                ],
              ),
            ),
            // Per-size breakdown (compact)
            if (tx.sizeWeightsGiven.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: tx.sizeWeightsGiven.entries
                    .map((e) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.stageGold.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${e.key}: ${(e.value / 1000).toStringAsFixed(2)}kg',
                            style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.stageGold,
                                fontWeight: FontWeight.w600),
                          ),
                        ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 8),
            // Footer: date + cancel button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 12, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(dateStr, style: AppTextStyles.bodySmall),
                ]),
                if (showCancelOption && isOwner)
                  GestureDetector(
                    onTap: cancelState.isLoading
                        ? null
                        : () => _confirmCancel(context, ref, profile?.id ?? ''),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.cancel_outlined,
                          size: 14,
                          color: cancelState.isLoading
                              ? Colors.grey
                              : AppColors.error),
                      const SizedBox(width: 4),
                      Text('Cancel',
                          style: AppTextStyles.labelSmall.copyWith(
                              color: cancelState.isLoading
                                  ? Colors.grey
                                  : AppColors.error)),
                    ]),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmCancel(
      BuildContext context, WidgetRef ref, String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Assignment?'),
        content: const Text(
            'This will return the weight to the ungolded stock. No payment will be created.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style:
                  TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Yes, Cancel')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final ok =
          await ref.read(goldCancelProvider.notifier).cancel(tx.id, userId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok
              ? 'Assignment cancelled. Weight returned to stock.'
              : formatNetworkError(ref.read(goldCancelProvider).error)),
          backgroundColor: ok ? AppColors.success : AppColors.error,
        ));
      }
    }
  }

  Widget _statCol(String label, String value, {Color? color}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label,
          style: const TextStyle(fontSize: 9, color: AppColors.textSecondary)),
      const SizedBox(height: 2),
      Text(value,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color ?? AppColors.textPrimary)),
    ]);
  }

  Widget _divider() => Container(height: 28, width: 1, color: AppColors.border);
}
