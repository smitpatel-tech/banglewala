import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../providers/packaging_providers.dart';
import '../providers/packaging_types_provider.dart';

class UnpackedBatchCard extends ConsumerWidget {
  final BatchTrackingModel batch;

  const UnpackedBatchCard({
    super.key,
    required this.batch,
  });

  // The completed mena entry IDs — needed for moveToInventory.
  List<String> get _completedMenaIds => batch.menaEntries
      .where((e) => e.isCompleted)
      .map((e) => e.id)
      .toList();

  // Latest completed mena entry for size/jodi data.
  StageEntry? get _lastMena =>
      batch.menaEntries.where((e) => e.isCompleted).isNotEmpty
          ? batch.menaEntries.where((e) => e.isCompleted).last
          : batch.menaEntries.isNotEmpty
              ? batch.menaEntries.last
              : null;

  Map<String, double> get _sizeJodis => _lastMena?.effectiveSizeJodis ?? {};
  Map<String, double> get _sizeWeights => _lastMena?.effectiveSizeWeights ?? {};

  double get _totalJodis =>
      _sizeJodis.values.fold(0.0, (a, b) => a + b);
  double get _totalWeight =>
      _lastMena?.weightReceived ??
      batch.totalMenaWeightGiven - batch.totalMenaRejectionWeight;

  /// Whether this batch already has some completed packaging entries.
  bool get _isPartiallyPacked => batch.packagingEntries.any((e) => e.isCompleted);

  /// Sizes already packed or assigned (across all packaging entries).
  Map<String, double> get _alreadyPackedJodis {
    final Map<String, double> packed = {};
    for (final entry in batch.allPackagingEntries) {
      entry.sizeJodiPackaged.forEach((size, count) {
        packed[size] = (packed[size] ?? 0) + count;
      });
    }
    return packed;
  }

  /// Sizes still remaining to be packaged = mena jodis - already packed - rejections.
  Map<String, double> get _remainingJodis {
    final Map<String, double> remaining = Map.from(_sizeJodis);
    // Subtract packaging rejections
    for (final entry in batch.allPackagingEntries) {
      entry.sizeJodiRejected.forEach((size, count) {
        remaining[size] = (remaining[size] ?? 0) - count;
        if ((remaining[size] ?? 0) <= 0) remaining.remove(size);
      });
    }
    // Subtract already-packed jodis
    _alreadyPackedJodis.forEach((size, count) {
      remaining[size] = (remaining[size] ?? 0) - count;
      if ((remaining[size] ?? 0) <= 0) remaining.remove(size);
    });
    return remaining;
  }

  // All sizes that appear in either jodis or weights.
  List<String> get _allSizes {
    final keys = <String>{};
    keys.addAll(_sizeJodis.keys);
    keys.addAll(_sizeWeights.keys);
    return keys.toList()..sort();
  }

  Future<void> _confirmMoveToInventory(
      BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Move to Inventory?'),
        content: Text(
          'This will mark batch ${batch.batchLabel} as complete and move it '
          'to the Inventory. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.success,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Move to Inventory'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final ids = _completedMenaIds;
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No completed mena entries found for this batch.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final ok =
        await ref.read(moveToInventoryProvider.notifier).move(ids);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? '${batch.batchLabel} moved to Inventory ✓'
          : formatNetworkError(ref.read(moveToInventoryProvider).error)),
      backgroundColor: ok ? AppColors.success : AppColors.error,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moveState = ref.watch(moveToInventoryProvider);
    final moveToStockState = ref.watch(moveToStockProvider);
    // Disable all buttons while either move action is in progress
    final isMoving = moveState.isLoading || moveToStockState.isLoading;

    final menaDate = _lastMena?.receiveDate;
    final dateStr = menaDate != null
        ? DateFormat('dd MMM yyyy').format(menaDate)
        : null;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header ─────────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Design image thumbnail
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
                            color: AppColors.stagePackaging,
                            letterSpacing: 0.5,
                          ),
                        ),
                        // Badge: PARTIALLY PACKED or PACKAGING
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (_isPartiallyPacked
                                    ? Colors.orange
                                    : AppColors.stagePackaging)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _isPartiallyPacked
                                ? 'PARTIALLY PACKED'
                                : 'PACKAGING',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: _isPartiallyPacked
                                  ? Colors.orange.shade700
                                  : AppColors.stagePackaging,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (batch.designName != null ||
                        batch.designNumber != null)
                      Text(
                        '${batch.designNumber ?? ''} — ${batch.designName ?? ''}',
                        style: AppTextStyles.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    if (dateStr != null)
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: 12,
                              color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(dateStr,
                              style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ── Stats Row ──────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatCol(
                  label: 'Total Jodis',
                  value: _totalJodis > 0
                      ? _totalJodis
                          .toStringAsFixed(
                              _totalJodis.truncateToDouble() == _totalJodis
                                  ? 0
                                  : 1)
                      : '—',
                  color: AppColors.stagePackaging,
                ),
                _VertDivider(),
                _StatCol(
                  label: 'Weight',
                  value: '${(_totalWeight / 1000).toStringAsFixed(3)} kg',
                  color: AppColors.textPrimary,
                ),
                _VertDivider(),
                _StatCol(
                  label: 'Sizes',
                  value: _allSizes.isNotEmpty
                      ? _allSizes.length.toString()
                      : '—',
                  color: AppColors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final sizeTable = _allSizes.isNotEmpty ? Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: const [
            Icon(Icons.straighten_rounded,
                size: 14, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Text(
              'SIZE-WISE BREAKDOWN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Table header
        const _SizeTableRow(
          size: 'Size',
          jodis: 'Jodis',
          weight: 'Weight',
          isHeader: true,
        ),
        const Divider(height: 8, thickness: 1),
        // Rows
        ..._allSizes.map((size) {
          final j = _sizeJodis[size] ?? 0.0;
          final w = _sizeWeights[size] ?? 0.0;
          if (j <= 0 && w <= 0) return const SizedBox.shrink();
          return _SizeTableRow(
            size: size,
            jodis: j.toStringAsFixed(
                j.truncateToDouble() == j ? 0 : 1),
            weight: w > 0 ? '${w.toStringAsFixed(1)} g' : '—',
          );
        }),
        // Total row
        const Divider(height: 8, thickness: 1),
        _SizeTableRow(
          size: 'Total',
          jodis: _totalJodis.toStringAsFixed(
              _totalJodis.truncateToDouble() == _totalJodis ? 0 : 1),
          weight:
              '${(_totalWeight / 1000).toStringAsFixed(3)} kg',
          isHeader: true,
        ),
      ],
    ) : const SizedBox.shrink();

    // ── Already-packed sizes summary (shown only for partial packs) ──────────
    final alreadyPackedSummary = _isPartiallyPacked
        ? Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded,
                        size: 14, color: Colors.orange.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'ALREADY PACKED',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.orange.shade700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _alreadyPackedJodis.entries.map((e) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: Colors.orange.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '${e.key}: ${e.value.toInt()} jodi ✓',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade700),
                      ),
                    );
                  }).toList(),
                ),
                if (_remainingJodis.isNotEmpty) ...[    
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.pending_rounded,
                          size: 14, color: AppColors.stagePackaging),
                      const SizedBox(width: 6),
                      Text(
                        'REMAINING TO PACK',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.stagePackaging,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _remainingJodis.entries.map((e) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.stagePackaging
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: AppColors.stagePackaging
                                  .withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          '${e.key}: ${e.value.toInt()} jodi',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.stagePackaging),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          )
        : const SizedBox.shrink();

    // ── Action buttons ─────────────────────────────────────────────────────────
    // For a partial pack: show "Pack More" + "Move to Stock"
    // For a fresh batch: show "To Inventory" + "Start Packaging"
    final actions = _isPartiallyPacked
        ? Column(
            children: [
              // Move to Stock — user is done with all packaging
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: isMoving
                      ? null
                      : () async {
                          final ok = await ref
                              .read(moveToStockProvider.notifier)
                              .moveToStock(batch);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(ok
                                ? '${batch.batchLabel} moved to Stock ✓'
                                : 'Error: ${ref.read(moveToStockProvider).error}'),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.error,
                            behavior: SnackBarBehavior.floating,
                          ));
                        },
                  icon: isMoving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.move_to_inbox_rounded, size: 18),
                  label: Text(isMoving ? 'Moving...' : 'Move to Stock',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              if (_remainingJodis.isNotEmpty) ...[  
                const SizedBox(height: 8),
                // Pack More — continue packaging the remaining sizes
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isMoving
                        ? null
                        : () => context.push(
                              '/manufacturing/packaging/pack-batch',
                              extra: batch,
                            ),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: const Text('Pack More Sizes',
                        style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.stagePackaging,
                      side: const BorderSide(color: AppColors.stagePackaging),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ],
            ],
          )
        : Row(
            children: [
              // Move to Inventory (secondary, outlined) — skip packaging
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isMoving
                      ? null
                      : () => _confirmMoveToInventory(context, ref),
                  icon: isMoving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.stagePackaging),
                        )
                      : const Icon(Icons.archive_outlined, size: 18),
                  label: const Text('To Inventory',
                      style: TextStyle(fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.stagePackaging,
                    side: const BorderSide(color: AppColors.stagePackaging),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Start Packaging (primary, filled)
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: isMoving
                      ? null
                      : () => context.push(
                            '/manufacturing/packaging/pack-batch',
                            extra: batch,
                          ),
                  icon: const Icon(Icons.inventory_2_rounded, size: 18),
                  label: const Text('Start Packaging',
                      style: TextStyle(fontSize: 13)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.stagePackaging,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ],
          );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          iconColor: AppColors.textSecondary,
          collapsedIconColor: AppColors.textSecondary,
          title: header,
          children: [
            sizeTable,
            const SizedBox(height: 16),
            alreadyPackedSummary,
            actions,
          ],
        ),
      ),
    );
  }
}

// ── Design thumbnail ──────────────────────────────────────────────────────────

class _DesignThumb extends StatelessWidget {
  final String? url;
  const _DesignThumb({this.url});

  @override
  Widget build(BuildContext context) {
    if (url != null && url!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CachedNetworkImage(
          imageUrl: url!,
          width: 62,
          height: 62,
          fit: BoxFit.cover,
          placeholder: (_, __) => _placeholder(),
          errorWidget: (_, __, ___) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          color: AppColors.stagePackaging.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.inventory_2_outlined,
            color: AppColors.stagePackaging, size: 28),
      );
}

// ── Size table row ────────────────────────────────────────────────────────────

class _SizeTableRow extends StatelessWidget {
  final String size;
  final String jodis;
  final String weight;
  final bool isHeader;

  const _SizeTableRow({
    required this.size,
    required this.jodis,
    required this.weight,
    this.isHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = isHeader
        ? const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          )
        : AppTextStyles.bodySmall;

    final valueStyle = isHeader
        ? style
        : style.copyWith(
            fontWeight: FontWeight.w600, color: AppColors.textPrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(size, style: style),
          ),
          Expanded(
            flex: 3,
            child: Text(
              jodis,
              style: isHeader
                  ? style
                  : valueStyle.copyWith(color: AppColors.stagePackaging),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              weight,
              style: valueStyle,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Stat column ───────────────────────────────────────────────────────────────

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCol({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 10, color: AppColors.textSecondary)),
        const SizedBox(height: 3),
        Text(value,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color)),
      ],
    );
  }
}

class _VertDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(height: 32, width: 1, color: AppColors.border);
}
