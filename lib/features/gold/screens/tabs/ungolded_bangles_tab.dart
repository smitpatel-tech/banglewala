import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../models/gold_models.dart';
import '../../providers/gold_providers.dart';

class UngoldedBanglesTab extends ConsumerWidget {
  const UngoldedBanglesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batchesAsync = ref.watch(goldBatchSummariesProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(goldBatchSummariesProvider),
      child: batchesAsync.when(
        data: (allBatches) {
          final batches = allBatches
              .where((b) => b.batchStatus != GoldBatchStatus.completed && b.totalRemainingGrams > 0)
              .toList();

          if (batches.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120),
                EmptyStateWidget(
                  icon: Icons.workspace_premium_outlined,
                  title: 'No Ungolded Batches',
                  subtitle:
                      'Complete a polish batch and it will appear here automatically.',
                ),
              ],
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: batches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _BatchCard(batch: batches[i]),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: ShimmerLoading(itemCount: 4),
        ),
        error: (e, _) => Center(
          child: Text(formatNetworkError(e), style: AppTextStyles.bodyMedium),
        ),
      ),
    );
  }
}

class _BatchCard extends StatelessWidget {
  final GoldBatchSummary batch;
  const _BatchCard({required this.batch});

  void _showDetail(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BatchDetailSheet(batch: batch),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status     = batch.batchStatus;
    final dateStr    = DateFormat('dd MMM yyyy').format(batch.receivedIntoGoldAt);
    final totalKg    = (batch.totalWeightGrams / 1000).toStringAsFixed(3);
    final remainKg   = (batch.totalRemainingGrams / 1000).toStringAsFixed(3);
    final assignKg   = (batch.totalAssignedGrams / 1000).toStringAsFixed(3);
    final receivedKg = (batch.totalReceivedGrams / 1000).toStringAsFixed(3);

    return GestureDetector(
      onTap: () => _showDetail(context),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DesignThumb(url: batch.designImage),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              batch.batchLabel,
                              style: const TextStyle(
                                fontFamily: 'Courier',
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.stageGold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            _StatusBadge(status: status),
                          ],
                        ),
                        if (batch.designName != null || batch.designNumber != null)
                          Text(
                            '${batch.designNumber ?? ''} — ${batch.designName ?? ''}',
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                size: 12, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text(dateStr,
                                style: AppTextStyles.bodySmall
                                    .copyWith(color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Weight stats row
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatCol('Total', '$totalKg kg', AppColors.textPrimary),
                  _Divider(),
                  _StatCol('Assigned', '$assignKg kg', AppColors.warning),
                  _Divider(),
                  _StatCol('Received', '$receivedKg kg', AppColors.success),
                  _Divider(),
                  _StatCol('Remaining', '$remainKg kg',
                      batch.totalRemainingGrams > 0
                          ? AppColors.error
                          : AppColors.success),
                ],
              ),
            ),
            // Sizes chips
            if (batch.sourceSizeWeights.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Wrap(
                  spacing: 6,
                  children: batch.sourceSizeWeights.keys
                      .map((s) => _SizeChip(
                            size: s,
                            remaining: batch.remainingSizeWeights[s] ?? 0,
                          ))
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BatchDetailSheet extends StatelessWidget {
  final GoldBatchSummary batch;
  const _BatchDetailSheet({required this.batch});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      builder: (_, ctrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            if (batch.designImage != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: batch.designImage!,
                  height: 140,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 140,
                    color: Colors.grey[200],
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => const SizedBox.shrink(),
                ),
              ),
            const SizedBox(height: 16),
            Text(batch.batchLabel,
                style: const TextStyle(
                    fontFamily: 'Courier',
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: AppColors.stageGold)),
            if (batch.designName != null)
              Text(
                '${batch.designNumber ?? ''} — ${batch.designName}',
                style: AppTextStyles.titleMedium,
              ),
            const SizedBox(height: 8),
            // Gold weight info banner
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.stageGold.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.stageGold.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 14, color: AppColors.stageGold),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'These are polished weights (4% less than raw). After gold, expect +90g per kg.',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.stageGold),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text('Per-Size Breakdown',
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            // Table header
            _tableRow('Size', 'Total', 'Assigned', 'Remaining',
                isHeader: true),
            const Divider(height: 1),
            ...batch.allSizeKeys.map((size) {
              final src  = batch.sourceSizeWeights[size] ?? 0;
              final asgn = batch.assignedSizeWeights[size] ?? 0;
              final rem  = batch.remainingSizeWeights[size] ?? 0;
              return Column(children: [
                _tableRow(
                  size,
                  '${(src / 1000).toStringAsFixed(3)}kg',
                  '${(asgn / 1000).toStringAsFixed(3)}kg',
                  '${(rem / 1000).toStringAsFixed(3)}kg',
                ),
                const Divider(height: 1),
              ]);
            }),

            // ── Jodi Breakdown ─────────────────────────────────────────────
            if (batch.assignedSizeJodis.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Jodi Given (per Size)',
                  style: AppTextStyles.titleMedium
                      .copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _tableRow2('Size', 'Jodi Given', isHeader: true),
              const Divider(height: 1),
              ...batch.assignedSizeJodis.entries.map((e) {
                return Column(children: [
                  _tableRow2(e.key, e.value.toStringAsFixed(2)),
                  const Divider(height: 1),
                ]);
              }),
              _tableRow2(
                'Total',
                batch.assignedSizeJodis.values
                    .fold<double>(0, (a, b) => a + b)
                    .toStringAsFixed(2),
                isHeader: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tableRow(String c1, String c2, String c3, String c4,
      {bool isHeader = false}) {
    final style = isHeader
        ? AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold)
        : AppTextStyles.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(c1, style: style)),
          Expanded(child: Text(c2, style: style, textAlign: TextAlign.center)),
          Expanded(child: Text(c3, style: style, textAlign: TextAlign.center)),
          Expanded(child: Text(c4, style: style, textAlign: TextAlign.center)),
        ],
      ),
    );
  }

  Widget _tableRow2(String c1, String c2, {bool isHeader = false}) {
    final style = isHeader
        ? AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold)
        : AppTextStyles.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(c1, style: style)),
          Expanded(
              child: Text(c2,
                  style: style.copyWith(
                      color: isHeader ? null : AppColors.stageGold),
                  textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

// ── Small helpers ─────────────────────────────────────────────────────────────

class _DesignThumb extends StatelessWidget {
  final String? url;
  const _DesignThumb({this.url});

  @override
  Widget build(BuildContext context) {
    if (url != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: url!,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          placeholder: (context, url) => Container(color: Colors.grey[100]),
          errorWidget: (context, url, error) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.image_not_supported,
            color: Colors.grey, size: 24),
      );
}

class _StatusBadge extends StatelessWidget {
  final GoldBatchStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: status.color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  const _StatCol(this.label, this.value, this.valueColor);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        const SizedBox(height: 3),
        Text(value,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: valueColor)),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        width: 1,
        color: AppColors.border,
      );
}

class _SizeChip extends StatelessWidget {
  final String size;
  final double remaining;
  const _SizeChip({required this.size, required this.remaining});

  @override
  Widget build(BuildContext context) {
    final hasStock = remaining > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: hasStock
            ? AppColors.stageGold.withValues(alpha: 0.12)
            : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$size  ${(remaining / 1000).toStringAsFixed(2)}kg',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: hasStock ? AppColors.stageGold : AppColors.textSecondary,
        ),
      ),
    );
  }
}
