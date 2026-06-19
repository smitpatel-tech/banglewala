import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/error_formatter.dart';
import '../../../../features/auth/providers/auth_provider.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../dashboard/models/batch_tracking_model.dart';
import '../../../dashboard/providers/tracking_providers.dart';
import '../../providers/packaging_providers.dart';

class WorkTab extends ConsumerStatefulWidget {
  const WorkTab({super.key});

  @override
  ConsumerState<WorkTab> createState() => _WorkTabState();
}

class _WorkTabState extends ConsumerState<WorkTab> {
  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activePackagingBatchesProvider);
    final isOwner = ref.watch(isOwnerProvider);

    return Column(
      children: [
        Expanded(
          child: _buildList(
            asyncValue: activeAsync,
            emptyTitle: 'No Active Work',
            emptySub: 'Packaging tasks currently in progress will appear here.',
            isOwner: isOwner,
          ),
        ),
      ],
    );
  }

  Widget _buildList({
    required AsyncValue<List<BatchTrackingModel>> asyncValue,
    required String emptyTitle,
    required String emptySub,
    required bool isOwner,
  }) {
    return asyncValue.when(
      data: (list) {
        if (list.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(activeBatchesProvider),
            color: AppColors.stagePackaging,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 100),
                EmptyStateWidget(
                  icon: Icons.list_alt_rounded,
                  title: emptyTitle,
                  subtitle: emptySub,
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(activeBatchesProvider),
          color: AppColors.stagePackaging,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) =>
                _PackagingBatchCard(batch: list[i], isOwner: isOwner),
          ),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: ShimmerLoading(itemCount: 4),
      ),
      error: (e, _) => Center(child: Text(formatNetworkError(e))),
    );
  }
}

class _PackagingBatchCard extends ConsumerStatefulWidget {
  final BatchTrackingModel batch;
  final bool isOwner;

  const _PackagingBatchCard({required this.batch, required this.isOwner});

  @override
  ConsumerState<_PackagingBatchCard> createState() =>
      _PackagingBatchCardState();
}

class _PackagingBatchCardState extends ConsumerState<_PackagingBatchCard> {
  bool _isCancelling = false;

  Future<void> _handleCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Packaging?'),
        content: const Text(
          'This will cancel the active packaging and return the jodis back to the Unpacked tab.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    setState(() => _isCancelling = true);
    try {
      final profile = ref.read(currentProfileProvider);
      if (profile == null) throw Exception('Profile not found');

      // Find the one active packaging tx for this batch
      final activeTx = widget.batch.packagingEntries.firstWhere(
        (e) => e.isActive,
        orElse: () => throw Exception('No active packaging transaction found'),
      );

      // Fetch all packaging entries for this batch from the DB
      final allEntries = await ref
          .read(packagingRepositoryProvider)
          .fetchEntriesForBatch(widget.batch.masterBatchId);

      // Match entries to this active tx: entries whose packagingDate equals
      // the tx givenDate AND that have no rejections (i.e. they belong to this run).
      // We exclude entries that have already been completed (have rejection data set)
      // to avoid deleting entries from a previous completed packing round.
      final activeTxDate = activeTx.givenDate?.toIso8601String().substring(
        0,
        10,
      );
      final entryIdsToDelete = allEntries
          .where((e) {
            final entryDate = e.packagingDate.toIso8601String().substring(
              0,
              10,
            );
            // An entry belongs to the active tx if its date matches AND it has no
            // rejections recorded (rejections only get written at complete time).
            return entryDate == activeTxDate && e.totalJodisRejected == 0;
          })
          .map((e) => e.id)
          .toList();

      final ok = await ref
          .read(cancelPackagingProvider.notifier)
          .cancel(activeTx.id, profile.id, entryIdsToDelete);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Packaging cancelled. Jodis returned to Unpacked.'
                  : 'Failed to cancel packaging.',
            ),
            backgroundColor: ok ? AppColors.success : AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const statusColor = AppColors.stagePackaging;
    const statusText = 'ACTIVE';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.batch.batchLabel,
                  style: const TextStyle(
                    fontFamily: 'Courier',
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.stagePackaging,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (widget.batch.designImage != null)
                  Container(
                    width: 40,
                    height: 40,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: NetworkImage(widget.batch.designImage!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  )
                else
                  Container(
                    width: 40,
                    height: 40,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.image_not_supported_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.batch.designName ?? 'Unknown Design',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.batch.designNumber != null)
                        Text(
                          widget.batch.designNumber!,
                          style: AppTextStyles.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: AppColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (widget.isOwner)
                  TextButton.icon(
                    onPressed: _isCancelling
                        ? null
                        : () => _handleCancel(context, ref),
                    icon: _isCancelling
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                  ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => context.push(
                    '/manufacturing/packaging/complete-batch',
                    extra: widget.batch,
                  ),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Finish'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.stagePackaging,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 0,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
