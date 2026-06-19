import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../providers/stage_transaction_provider.dart';
import '../providers/metal_management_provider.dart';

class BanglesSubScreen extends ConsumerWidget {
  const BanglesSubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(rawBanglesTransactionsProvider);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          // ── Sub-tabs: Active / Completed / Cancelled ─────────────────────
          Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: const TabBar(
              tabs: [
                Tab(text: 'Active'),
                Tab(text: 'Completed'),
                Tab(text: 'Cancelled'),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              children: [
                // Active
                RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(rawBanglesTransactionsProvider),
                  child: transactionsAsync.when(
                    data: (transactions) => _buildTabList(
                      transactions.where((tx) => tx.isActive).toList(),
                      'No active batches',
                      'Give work to a karigar to see active batches.',
                    ),
                    loading: () => const ShimmerLoading(itemCount: 5),
                    error: (e, _) =>
                        Center(child: Text(formatNetworkError(e))),
                  ),
                ),
                // Completed
                const _PaginatedBatchList(
                  stage: 'raw_bangles',
                  status: 'completed',
                  emptyTitle: 'No completed batches',
                  emptySub: 'Receive work to see completed batches.',
                ),
                // Cancelled
                const _PaginatedBatchList(
                  stage: 'raw_bangles',
                  status: 'cancelled',
                  emptyTitle: 'No cancelled batches',
                  emptySub: 'Cancelled work will appear here.',
                ),
              ],
            ),
          ),

          // ── Action buttons ────────────────────────────────────────────────
          SafeArea(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/manufacturing/receive-work',
                        extra: {'stage': 'raw_bangles'},
                      ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Receive Work'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        foregroundColor: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push(
                        '/manufacturing/give-work',
                        extra: {'stage': 'raw_bangles'},
                      ),
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('Give Work'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabList(
    List<StageTransactionModel> list,
    String emptyTitle,
    String emptySub,
  ) {
    if (list.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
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
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) =>
          _BatchCard(transaction: list[index]),
    );
  }
}

// ── Batch Card ────────────────────────────────────────────────────────────────

class _BatchCard extends ConsumerWidget {
  final StageTransactionModel transaction;
  const _BatchCard({required this.transaction});

  void _showImageDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                  errorWidget: (context, url, error) => const Center(
                    child: Icon(Icons.broken_image, size: 64, color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr =
        DateFormat('dd MMM yyyy').format(transaction.transactionDate);
    final batchId = transaction.batchLabel;
    final isLoading = ref.watch(metalManagementActionProvider).isLoading;

    Color statusColor;
    String statusText;
    IconData statusIcon;
    if (transaction.isActive) {
      statusColor = AppColors.warning;
      statusText = 'In Progress';
      statusIcon = Icons.hourglass_top_rounded;
    } else if (transaction.isCompleted) {
      statusColor = AppColors.success;
      statusText = 'Completed';
      statusIcon = Icons.check_circle_outline_rounded;
    } else {
      statusColor = AppColors.error;
      statusText = 'Cancelled';
      statusIcon = Icons.cancel_outlined;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showDetailSheet(context, batchId, dateStr),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Card header ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Design image thumbnail
                  _DesignThumbnail(
                    imageUrl: transaction.designImage,
                    onTap: transaction.designImage != null
                        ? () => _showImageDialog(context, transaction.designImage!)
                        : null,
                  ),
                  const SizedBox(width: 12),

                  // Batch ID + design info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                batchId,
                                style: AppTextStyles.cardTitle.copyWith(
                                  color: AppColors.primary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            // Status badge
                            _StatusBadge(
                              text: statusText,
                              color: statusColor,
                              icon: statusIcon,
                            ),
                          ],
                        ),
                        if (transaction.designNumber != null ||
                            transaction.designName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${transaction.designNumber ?? ''} ${transaction.designName ?? ''}'
                                .trim(),
                            style: AppTextStyles.metadataMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Data row: Weight Given | Jodis | Weight Received ──────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _DataRow(transaction: transaction),
            ),

            const SizedBox(height: 12),

            // ── Divider ───────────────────────────────────────────────────
            const Divider(height: 1),

            // ── Footer: worker + date + cancel ────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  const Icon(Icons.person_outline,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      transaction.workerName ?? 'Unknown karigar',
                      style: AppTextStyles.metadata,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (transaction.isActive) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.calendar_today_outlined,
                        size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(dateStr, style: AppTextStyles.metadata),
                    const SizedBox(width: 12),
                    Semantics(
                      label: 'Cancel batch',
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: isLoading
                            ? null
                            : () => _handleCancel(context, ref),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.cancel_outlined,
                                  color: isLoading
                                      ? AppColors.textHint
                                      : AppColors.error,
                                  size: 14),
                              const SizedBox(width: 3),
                              Text(
                                'Cancel',
                                style: AppTextStyles.metadata.copyWith(
                                  color: isLoading
                                      ? AppColors.textHint
                                      : AppColors.error,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.calendar_today_outlined,
                        size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(dateStr, style: AppTextStyles.metadata),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleCancel(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Task?'),
        content: const Text(
          'This will cancel the batch. The metal will be returned to your available stock.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Yes, Cancel',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final success = await ref
          .read(metalManagementActionProvider.notifier)
          .cancelGiveWork(transaction.id, transaction.workerId);
      if (success && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Task cancelled. Metal returned.')),
        );
      }
    }
  }

  void _showDetailSheet(
      BuildContext context, String batchId, String dateStr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Design photo
            if (transaction.designImage != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: transaction.designImage!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 160,
                    color: AppColors.surfaceVariant,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => const SizedBox.shrink(),
                ),
              ),

            const SizedBox(height: 16),

            // Batch ID
            Text(
              batchId,
              style: AppTextStyles.metricMedium.copyWith(
                color: AppColors.primary,
              ),
            ),

            if (transaction.designName != null ||
                transaction.designNumber != null) ...[
              const SizedBox(height: 4),
              Text(
                '${transaction.designNumber ?? ''} · ${transaction.designName ?? ''}'
                    .trim(),
                style: AppTextStyles.metadataMedium,
              ),
            ],

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // Section: Basic info
            Text('Details', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 12),
            _DetailRow('Karigar', transaction.workerName ?? '-'),
            _DetailRow('Date Given', dateStr),
            if (transaction.receiveDate != null)
              _DetailRow(
                'Date Received',
                DateFormat('dd MMM yyyy').format(transaction.receiveDate!),
              ),
            if (transaction.rate != null)
              _DetailRow(
                'Rate',
                'Rs. ${transaction.rate!.toStringAsFixed(0)}/kg',
              ),

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // Section: Weight summary
            Text('Weight Summary', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 12),
            _WeightSummaryRow(transaction: transaction),

            // Section: Per-size breakdown
            if (transaction.sizeWeightsGiven.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),
              Text('Per-Size Breakdown', style: AppTextStyles.sectionTitle),
              const SizedBox(height: 12),
              _SizeBreakdownTable(transaction: transaction),
            ],

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ── Design thumbnail ──────────────────────────────────────────────────────────

class _DesignThumbnail extends StatelessWidget {
  final String? imageUrl;
  final VoidCallback? onTap;

  const _DesignThumbnail({this.imageUrl, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
          color: AppColors.surfaceVariant,
        ),
        clipBehavior: Clip.hardEdge,
        child: imageUrl != null
            ? CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                placeholder: (_, __) =>
                    Container(color: AppColors.surfaceVariant),
                errorWidget: (_, __, ___) => const Icon(
                  Icons.image_not_supported_outlined,
                  color: AppColors.textHint,
                  size: 22,
                ),
              )
            : const Icon(
                Icons.image_outlined,
                color: AppColors.textHint,
                size: 22,
              ),
      ),
    );
  }
}

// ── Status badge ──────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;

  const _StatusBadge({
    required this.text,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.badge.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

// ── Data row (primary metrics) ────────────────────────────────────────────────

class _DataRow extends StatelessWidget {
  final StageTransactionModel transaction;
  const _DataRow({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat('#,##0.###');
    final weightGiven = (transaction.weightGiven ?? 0) / 1000;
    final weightRcvd = (transaction.weightReceived ?? 0) / 1000;

    double totalJodi = 0;
    if (transaction.isCompleted) {
      totalJodi = transaction.sizeJodiReceived.isNotEmpty
          ? transaction.sizeJodiReceived.values.fold(0.0, (s, v) => s + v)
          : (transaction.jodiReceived?.toDouble() ?? 0.0);
    } else {
      totalJodi = transaction.sizeJodiGiven.isNotEmpty
          ? transaction.sizeJodiGiven.values.fold(0.0, (s, v) => s + v)
          : (transaction.jodiGiven?.toDouble() ?? 0.0);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DataPoint(
              label: 'Wt. Given',
              value: '${nf.format(weightGiven)}kg',
            ),
          ),
          if (transaction.isCompleted) ...[
            Container(width: 1, height: 32, color: AppColors.border),
            Expanded(
              child: _DataPoint(
                label: 'Wt. Rcvd',
                value: '${nf.format(weightRcvd)}kg',
                valueColor: AppColors.success,
              ),
            ),
          ],
          Container(width: 1, height: 32, color: AppColors.border),
          Expanded(
            child: _DataPoint(
              label: transaction.isCompleted ? 'Jodis Rcvd' : 'Jodis Given',
              value: totalJodi.toStringAsFixed(0),
            ),
          ),
        ],
      ),
    );
  }
}

class _DataPoint extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DataPoint({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: AppTextStyles.labelSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.bodyMediumMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: valueColor ?? AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

// ── Detail sheet helpers ──────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: AppTextStyles.metadata),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightSummaryRow extends StatelessWidget {
  final StageTransactionModel transaction;
  const _WeightSummaryRow({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat('#,##0.###');
    final given = (transaction.weightGiven ?? 0) / 1000;
    final rcvd = (transaction.weightReceived ?? 0) / 1000;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(children: [
            Text('Total Given', style: AppTextStyles.labelSmall),
            const SizedBox(height: 4),
            Text('${nf.format(given)} kg',
                style: AppTextStyles.bodyMediumMedium.copyWith(
                  fontWeight: FontWeight.w700,
                )),
          ]),
          if (transaction.isCompleted)
            Column(children: [
              Text('Total Received', style: AppTextStyles.labelSmall),
              const SizedBox(height: 4),
              Text('${nf.format(rcvd)} kg',
                  style: AppTextStyles.bodyMediumMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  )),
            ]),
          if (transaction.rate != null)
            Column(children: [
              Text('Rate', style: AppTextStyles.labelSmall),
              const SizedBox(height: 4),
              Text('₹${transaction.rate!.toStringAsFixed(0)}/kg',
                  style: AppTextStyles.bodyMediumMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  )),
            ]),
        ],
      ),
    );
  }
}

class _SizeBreakdownTable extends StatelessWidget {
  final StageTransactionModel transaction;
  const _SizeBreakdownTable({required this.transaction});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(1.4),
          1: FlexColumnWidth(1.5),
          2: FlexColumnWidth(1.5),
          3: FlexColumnWidth(1),
          4: FlexColumnWidth(1),
        },
        children: [
          // Header
          TableRow(
            decoration: const BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            children: ['Size', 'Given', 'Rcvd', 'J.Giv', 'J.Rcv']
                .map((h) => Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      child: Text(
                        h,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ))
                .toList(),
          ),
          // Data rows
          ...transaction.sizeWeightsGiven.keys.map((size) {
            final given = transaction.sizeWeightsGiven[size] ?? 0;
            final received = transaction.sizeWeightsReceived[size];
            final jodiGiv = transaction.sizeJodiGiven[size] ?? 0;
            final jodiRcv = transaction.sizeJodiReceived[size];
            return TableRow(
              decoration: const BoxDecoration(
                border:
                    Border(top: BorderSide(color: AppColors.divider)),
              ),
              children: [
                _tableCell(size, bold: true),
                _tableCell('${given.toStringAsFixed(2)}g'),
                _tableCell(
                  received != null ? '${received.toStringAsFixed(2)}g' : '—',
                  color: received != null ? AppColors.success : null,
                ),
                _tableCell(
                  jodiGiv > 0
                      ? jodiGiv.toStringAsFixed(0).replaceAll('.0', '')
                      : '—',
                ),
                _tableCell(
                  jodiRcv != null && jodiRcv > 0
                      ? jodiRcv.toStringAsFixed(0).replaceAll('.0', '')
                      : '—',
                  color: jodiRcv != null ? AppColors.success : null,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _tableCell(String text, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        style: AppTextStyles.metadata.copyWith(
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
          color: color ?? AppColors.textPrimary,
          fontSize: 12,
        ),
      ),
    );
  }
}

// ── Paginated list for completed/cancelled ────────────────────────────────────

class _PaginatedBatchList extends ConsumerStatefulWidget {
  final String stage;
  final String status;
  final String emptyTitle;
  final String emptySub;

  const _PaginatedBatchList({
    required this.stage,
    required this.status,
    required this.emptyTitle,
    required this.emptySub,
  });

  @override
  ConsumerState<_PaginatedBatchList> createState() =>
      _PaginatedBatchListState();
}

class _PaginatedBatchListState extends ConsumerState<_PaginatedBatchList> {
  static const _pageSize = 20;
  late final PagingController<int, StageTransactionModel> _pagingController;

  @override
  void initState() {
    super.initState();
    _pagingController = PagingController<int, StageTransactionModel>(
      getNextPageKey: (state) {
        final pages = state.pages;
        if (pages == null || pages.isEmpty) return 0;
        final lastPage = pages.last;
        if (lastPage.length < _pageSize) return null;
        final keys = state.keys;
        if (keys == null || keys.isEmpty) return 0;
        return keys.last + _pageSize;
      },
      fetchPage: (pageKey) async {
        final repository = ref.read(stageTransactionRepositoryProvider);
        return await repository.fetchAll(
          stage: widget.stage,
          status: widget.status,
          offset: pageKey,
          limit: _pageSize,
        );
      },
    );
  }

  @override
  void dispose() {
    _pagingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PagingState<int, StageTransactionModel>>(
      valueListenable: _pagingController,
      builder: (context, pagingState, _) {
        return RefreshIndicator(
          onRefresh: () async {
            _pagingController.refresh();
            _pagingController.fetchNextPage();
          },
          child: PagedListView<int, StageTransactionModel>.separated(
            state: pagingState,
            fetchNextPage: _pagingController.fetchNextPage,
            padding: const EdgeInsets.all(16),
            separatorBuilder: (context, index) =>
                const SizedBox(height: 8),
            builderDelegate:
                PagedChildBuilderDelegate<StageTransactionModel>(
              itemBuilder: (context, item, index) =>
                  _BatchCard(transaction: item),
              noItemsFoundIndicatorBuilder: (context) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 80),
                  EmptyStateWidget(
                    icon: Icons.list_alt_rounded,
                    title: widget.emptyTitle,
                    subtitle: widget.emptySub,
                  ),
                ],
              ),
              firstPageProgressIndicatorBuilder: (_) =>
                  const ShimmerLoading(itemCount: 5),
            ),
          ),
        );
      },
    );
  }
}
