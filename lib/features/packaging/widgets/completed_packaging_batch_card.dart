
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../providers/packaging_providers.dart';

/// Card shown for batches that have been fully packaged but NOT yet moved to Stock.
/// The user explicitly clicks "Move to Stock" when they are ready.
class CompletedPackagingBatchCard extends ConsumerStatefulWidget {
  final BatchTrackingModel batch;

  const CompletedPackagingBatchCard({super.key, required this.batch});

  @override
  ConsumerState<CompletedPackagingBatchCard> createState() =>
      _CompletedPackagingBatchCardState();
}

class _CompletedPackagingBatchCardState
    extends ConsumerState<CompletedPackagingBatchCard> {
  bool _isMoving = false;

  Future<void> _moveToStock() async {
    setState(() => _isMoving = true);
    final ok = await ref
        .read(moveToStockProvider.notifier)
        .moveToStock(widget.batch);
    if (!mounted) return;
    setState(() => _isMoving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${widget.batch.batchLabel} moved to Stock ✓'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${ref.read(moveToStockProvider).error}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final batch = widget.batch;
    final packDate = batch.packagingEntries.isNotEmpty
        ? batch.packagingEntries.last.receiveDate
        : null;
    final dateStr =
        packDate != null ? DateFormat('dd MMM yyyy').format(packDate) : null;

    // Get mena-level jodis given (best proxy for what's packed)
    final menaJodis = <String, double>{};
    for (final m in batch.menaEntries) {
      m.sizeJodiGiven.forEach((size, count) {
        menaJodis[size] = (menaJodis[size] ?? 0) + count;
      });
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (batch.designImage != null && batch.designImage!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: batch.designImage!,
                      width: 62,
                      height: 62,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.inventory_2_rounded,
                        color: AppColors.success, size: 28),
                  ),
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
                              color: AppColors.success,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'PACKED ✓',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: AppColors.success,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (batch.designName != null || batch.designNumber != null)
                        Text(
                          '${batch.designNumber ?? ''} — ${batch.designName ?? ''}',
                          style: AppTextStyles.bodyMedium
                              .copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 4),
                      // Show packaging types used
                      if (batch.packagingEntries.isNotEmpty) ...[
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: batch.packagingEntries
                              .map((e) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.success
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                          color: AppColors.success
                                              .withValues(alpha: 0.3)),
                                    ),
                                    child: Text(
                                      '${e.workerName ?? 'Type'}: ${e.sizeRejectionJodi.length} sizes',
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.success,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ))
                              .toList(),
                        ),
                      ],
                      if (dateStr != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                size: 12, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text('Packed: $dateStr',
                                style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Jodi Summary ───────────────────────────────────────────────────
          if (menaJodis.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: menaJodis.entries.map((e) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${e.key}: ${e.value.toInt()} jodi',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary),
                    ),
                  );
                }).toList(),
              ),
            ),

          // ── Move to Stock Button ───────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isMoving ? null : _moveToStock,
                icon: _isMoving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.move_to_inbox_rounded, size: 18),
                label: Text(
                    _isMoving ? 'Moving...' : 'Move to Stock',
                    style: const TextStyle(fontSize: 13,
                        fontWeight: FontWeight.bold)),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
