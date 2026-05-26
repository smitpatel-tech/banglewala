import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import '../repositories/stage_transaction_repository.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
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
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: const TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              labelStyle: TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 12),
              unselectedLabelStyle:
                  TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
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
            // Active Tab
            RefreshIndicator(
              onRefresh: () async => ref.invalidate(rawBanglesTransactionsProvider),
              child: transactionsAsync.when(
                data: (transactions) => _buildTabList(
                  transactions.where((tx) => tx.isActive).toList(),
                  'No Active Batches',
                  'Give work to a karigar to see active batches here.',
                ),
                loading: () => const ShimmerLoading(itemCount: 5),
                error: (e, _) => Center(child: Text('Error: $e')),
              ),
            ),
            // Completed Tab
            const _PaginatedBatchList(
              stage: 'raw_bangles',
              status: 'completed',
              emptyTitle: 'No Completed Batches',
              emptySub: 'Receive work to see completed batches here.',
            ),
            // Cancelled Tab
            const _PaginatedBatchList(
              stage: 'raw_bangles',
              status: 'cancelled',
              emptyTitle: 'No Cancelled Batches',
              emptySub: 'Cancelled work will appear here.',
            ),
          ],
        ),
        ),
        SafeArea(
          child: Container(
            padding: const EdgeInsets.all(16.0),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      context.push('/manufacturing/receive-work',
                          extra: {'stage': 'raw_bangles'});
                    },
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Receive Work'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      context.push('/manufacturing/give-work',
                          extra: {'stage': 'raw_bangles'});
                    },
                    icon: const Icon(Icons.upload_rounded),
                    label: const Text('Give Work'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: const Color(0xFF0D9488),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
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

  Widget _buildTabList(List<StageTransactionModel> list, String emptyTitle, String emptySub) {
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
      padding: const EdgeInsets.all(16.0),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _BatchCard(transaction: list[index]);
      },
    );
  }
}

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
                icon: const Icon(Icons.close, color: Colors.white, size: 32),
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
    final batchId = '#BTL-${transaction.id.substring(0, 4).toUpperCase()}';
    
    final isLoading = ref.watch(metalManagementActionProvider).isLoading;

    Color statusColor;
    String statusText;
    if (transaction.isActive) {
      statusColor = AppColors.stageRaw;
      statusText = 'IN PROGRESS';
    } else if (transaction.isCompleted) {
      statusColor = Colors.green;
      statusText = 'COMPLETED';
    } else {
      statusColor = Colors.red;
      statusText = 'CANCELLED';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _showDetailSheet(context, batchId, dateStr),
      child: _buildCard(context, ref, batchId, dateStr, statusColor, statusText, isLoading),
    );
  }

  void _showDetailSheet(BuildContext context, String batchId, String dateStr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Design photo
            if (transaction.designImage != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: transaction.designImage!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 160,
                    color: Colors.grey[200],
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => const SizedBox.shrink(),
                ),
              ),
            const SizedBox(height: 16),
            // Batch & design info
            Text(batchId,
                style: const TextStyle(
                    fontFamily: 'Courier', fontWeight: FontWeight.bold, fontSize: 18)),
            if (transaction.designName != null || transaction.designNumber != null)
              Text(
                '${transaction.designNumber ?? ''} - ${transaction.designName ?? ''}',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
            const SizedBox(height: 4),
            Text('Karigar: ${transaction.workerName ?? '-'}',
                style: AppTextStyles.bodyMedium),
            Text('Date Given: $dateStr', style: AppTextStyles.bodySmall),
            if (transaction.receiveDate != null)
              Text(
                  'Date Received: ${DateFormat('dd MMM yyyy').format(transaction.receiveDate!)}',
                  style: AppTextStyles.bodySmall),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            // Per-size weight table
            if (transaction.sizeWeightsGiven.isNotEmpty) ...[
              Text('Per-Size Weight Breakdown',
                  style: AppTextStyles.titleMedium),
              const SizedBox(height: 8),
              Table(
                border: TableBorder.all(color: Colors.grey[300]!, borderRadius: BorderRadius.circular(6)),
                columnWidths: const {
                  0: FlexColumnWidth(1.2),
                  1: FlexColumnWidth(1.5),
                  2: FlexColumnWidth(1.5),
                  3: FlexColumnWidth(1),
                  4: FlexColumnWidth(1),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: Colors.grey[100]),
                    children: const [
                      Padding(padding: EdgeInsets.all(8), child: Text('Size', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      Padding(padding: EdgeInsets.all(8), child: Text('Given (g)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      Padding(padding: EdgeInsets.all(8), child: Text('Rcvd (g)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      Padding(padding: EdgeInsets.all(8), child: Text('J. Giv', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      Padding(padding: EdgeInsets.all(8), child: Text('J. Rcv', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    ],
                  ),
                  ...transaction.sizeWeightsGiven.keys.map((size) {
                    final given = transaction.sizeWeightsGiven[size] ?? 0;
                    final received = transaction.sizeWeightsReceived[size];
                    final jodiGiv = transaction.sizeJodiGiven[size] ?? 0;
                    final jodiRcv = transaction.sizeJodiReceived[size];
                    return TableRow(children: [
                      Padding(padding: const EdgeInsets.all(8), child: Text(size, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                      Padding(padding: const EdgeInsets.all(8), child: Text('${given.toStringAsFixed(2)}g', style: const TextStyle(fontSize: 12))),
                      Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(received != null ? '${received.toStringAsFixed(2)}g' : '-',
                              style: TextStyle(fontSize: 12, color: received != null ? Colors.green[700] : Colors.grey))),
                      Padding(padding: const EdgeInsets.all(8), child: Text(jodiGiv > 0 ? jodiGiv.toString().replaceAll(RegExp(r'\.0$'), '') : '-', style: const TextStyle(fontSize: 12))),
                      Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(jodiRcv != null && jodiRcv > 0 ? jodiRcv.toString().replaceAll(RegExp(r'\.0$'), '') : '-',
                              style: TextStyle(fontSize: 12, color: jodiRcv != null ? Colors.green[700] : Colors.grey))),
                    ]);
                  }),
                ],
              ),
              const SizedBox(height: 8),
            ],
            // Totals row
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(children: [
                    const Text('Total Given', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    Text('${((transaction.weightGiven ?? 0) / 1000).toStringAsFixed(3)} kg',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  if (transaction.isCompleted)
                    Column(children: [
                      const Text('Total Received', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      Text('${((transaction.weightReceived ?? 0) / 1000).toStringAsFixed(3)} kg',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                    ]),
                  if (transaction.rate != null)
                    Column(children: [
                      const Text('Rate', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      Text('Rs. ${transaction.rate!.toStringAsFixed(0)}/kg',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, WidgetRef ref, String batchId,
      String dateStr, Color statusColor, String statusText, bool isLoading) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Design Image Thumbnail
              if (transaction.designImage != null)
                GestureDetector(
                  onTap: () => _showImageDialog(context, transaction.designImage!),
                  child: Container(
                    width: 60,
                    height: 60,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: CachedNetworkImage(
                      imageUrl: transaction.designImage!,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(color: Colors.grey[100]),
                      errorWidget: (context, url, error) => const Icon(Icons.image_not_supported, color: Colors.grey),
                    ),
                  ),
                )
              else
                Container(
                  width: 60,
                  height: 60,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.grey.shade100,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(Icons.image_not_supported, color: Colors.grey),
                ),
                
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          batchId,
                          style: const TextStyle(
                            fontFamily: 'Courier',
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (transaction.designName != null || transaction.designNumber != null)
                      Text(
                        '${transaction.designNumber ?? ''} - ${transaction.designName ?? ''}'.trim(),
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          
          if (transaction.isActive) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: isLoading ? null : () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Cancel Task?'),
                      content: const Text('Are you sure you want to cancel this task? The metal will be returned to the Karigar\'s available balance.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true), 
                          child: const Text('Yes, Cancel', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    final success = await ref.read(metalManagementActionProvider.notifier)
                        .cancelGiveWork(transaction.id, transaction.workerId);
                    
                    if (success && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Task cancelled. Metal returned to balance.')),
                      );
                    }
                  }
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 16),
                    SizedBox(width: 4),
                    Text('Cancel Task', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildDataPoint('Weight Given', 
                  '${NumberFormat("#,##0.###").format((transaction.weightGiven ?? 0) / 1000)}kg'),
              ),
              if (transaction.isCompleted)
                Expanded(
                  child: _buildDataPoint('Weight Rcvd', 
                    '${NumberFormat("#,##0.###").format((transaction.weightReceived ?? 0) / 1000)}kg'),
                ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    double totalJodi = 0;
                    if (transaction.isCompleted) {
                      totalJodi = transaction.sizeJodiReceived.isNotEmpty 
                        ? transaction.sizeJodiReceived.values.fold(0.0, (sum, val) => sum + val)
                        : (transaction.jodiReceived?.toDouble() ?? 0.0);
                    } else {
                      totalJodi = transaction.sizeJodiGiven.isNotEmpty 
                        ? transaction.sizeJodiGiven.values.fold(0.0, (sum, val) => sum + val)
                        : (transaction.jodiGiven?.toDouble() ?? 0.0);
                    }
                    
                    return _buildDataPoint(
                      transaction.isCompleted ? 'Jodis Rcvd' : 'Jodis Given', 
                      '${totalJodi.toString().replaceAll(RegExp(r'\.0$'), '')} pairs'
                    );
                  }
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.person_outline,
                      size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    transaction.workerName ?? 'Unknown',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    dateStr,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataPoint(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.textSecondary,
            letterSpacing: 0.5,
            fontSize: 10,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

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
  ConsumerState<_PaginatedBatchList> createState() => _PaginatedBatchListState();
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
        if (lastPage.length < _pageSize) return null; // No more items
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
            padding: const EdgeInsets.all(16.0),
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            builderDelegate: PagedChildBuilderDelegate<StageTransactionModel>(
              itemBuilder: (context, item, index) => _BatchCard(transaction: item),
              noItemsFoundIndicatorBuilder: (context) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 100),
                  EmptyStateWidget(
                    icon: Icons.list_alt_rounded,
                    title: widget.emptyTitle,
                    subtitle: widget.emptySub,
                  ),
                ],
              ),
              firstPageProgressIndicatorBuilder: (_) => const ShimmerLoading(itemCount: 5),
            ),
          ),
        );
      },
    );
  }
}
