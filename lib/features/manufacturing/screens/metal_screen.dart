import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../polish/models/polish_models.dart';
import '../../polish/providers/polish_providers.dart';
import '../providers/metal_management_provider.dart';
import '../../../shared/models/scrap_log_model.dart';
import '../widgets/add_metal_purchase_dialog.dart';
import '../../../shared/models/metal_purchase_model.dart';

class MetalScreen extends ConsumerWidget {
  const MetalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          title: const Text(
            'Metal',
            style: TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w700,
              fontSize: 22,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black87),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
              // ignore: unused_result
              ref.refresh(metalPurchasesProvider);
              // ignore: unused_result
              ref.refresh(polishRejectionsProvider);
              // ignore: unused_result
              ref.refresh(scrapLogsProvider);
            },
            ),
          ],
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            tabs: [
              Tab(icon: Icon(Icons.inventory_2_outlined, size: 18), text: 'Purchases'),
              Tab(icon: Icon(Icons.block_outlined, size: 18), text: 'Rejection'),
              Tab(icon: Icon(Icons.delete_outline, size: 18), text: 'Scrap'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PurchasesTab(),
            _RejectionsTab(),
            _ScrapTab(),
          ],
        ),
        floatingActionButton: _PurchasesFab(),
      ),
    );
  }
}

// ─── FAB only visible on purchases tab ────────────────────────────────────────
class _PurchasesFab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tabController = DefaultTabController.maybeOf(context);
    if (tabController == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: tabController,
      builder: (context, _) {
        if (tabController.index != 0) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          onPressed: () {
            showDialog(
              context: context,
              builder: (context) => const AddMetalPurchaseDialog(),
            );
          },
          backgroundColor: Colors.blue.shade700,
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text('Add Purchase',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold)),
        );
      },
    );
  }
}

// ─── Purchases Tab ────────────────────────────────────────────────────────────
class _PurchasesTab extends ConsumerWidget {
  const _PurchasesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchasesAsync = ref.watch(metalPurchasesProvider);

    return purchasesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error loading purchases: $error'),
            TextButton(
              onPressed: () => ref.refresh(metalPurchasesProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (purchases) {
        if (purchases.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No metal purchases found',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount: purchases.length,
          itemBuilder: (context, index) {
            final purchase = purchases[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 0,
              color: Colors.white,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    builder: (ctx) => _PurchaseIssuesSheet(purchase: purchase),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.category_outlined,
                                    color: Colors.blue.shade700, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    purchase.supplierName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                  Text(
                                    DateFormat('dd MMM yyyy')
                                        .format(purchase.date),
                                    style: const TextStyle(
                                        color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Text(
                            '₹${NumberFormat('#,##,##0.00').format(purchase.computedTotal)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.green.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            _buildInfoColumn('Available',
                                '${purchase.availableWeightKg.toStringAsFixed(3)} kg'),
                            _buildInfoColumn('Total',
                                '${purchase.weightKg.toStringAsFixed(3)} kg'),
                            _buildInfoColumn('Rate/kg',
                                '₹${NumberFormat('#,##,##0').format(purchase.ratePerKg)}'),
                          ],
                        ),
                      ),
                      if (purchase.billNumber != null ||
                          purchase.notes != null) ...[
                        const SizedBox(height: 12),
                        if (purchase.billNumber != null)
                          Text('Bill: ${purchase.billNumber}',
                              style: const TextStyle(
                                  color: Colors.black54, fontSize: 13)),
                        if (purchase.notes != null)
                          Text('Note: ${purchase.notes}',
                              style: const TextStyle(
                                  color: Colors.black54, fontSize: 13)),
                      ]
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfoColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 14)),
      ],
    );
  }
}

// ─── Purchase Issues Detail Sheet ─────────────────────────────────────────────
class _PurchaseIssuesSheet extends ConsumerWidget {
  final MetalPurchaseModel purchase;
  const _PurchaseIssuesSheet({required this.purchase});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issuesAsync = ref.watch(purchaseIssuesProvider(purchase.id));

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).padding.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Given Metal Details', style: AppTextStyles.titleLarge),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Available: ${(purchase.availableWeightKg * 1000).toStringAsFixed(1)}g',
                  style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
              child: issuesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text('Error: $e', style: const TextStyle(color: Colors.red)),
                  ),
                ),
                data: (issues) {
                  if (issues.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32.0),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey),
                            SizedBox(height: 16),
                            Text('No metal given from this purchase.', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    );
                  }
                  
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: issues.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final issue = issues[index];
                      final dateStr = issue['date'] != null 
                        ? DateFormat('dd MMM yyyy').format(DateTime.parse(issue['date'])) 
                        : 'Unknown date';
                      final workerName = issue['workers']?['name'] ?? 'Unknown Karigar';
                      final weightKg = (issue['weight_kg'] as num?)?.toDouble() ?? 0.0;
                      final weightG = weightKg * 1000;
                      
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          child: Icon(Icons.person_outline, color: Colors.blue.shade700, size: 20),
                        ),
                        title: Text(workerName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(dateStr, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        trailing: Text(
                          '${weightG.toStringAsFixed(2)}g',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Rejections Tab ───────────────────────────────────────────────────────────
class _RejectionsTab extends ConsumerWidget {
  const _RejectionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rejectionsAsync = ref.watch(polishRejectionsProvider);

    return rejectionsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error: $e'),
            TextButton(
              onPressed: () => ref.refresh(polishRejectionsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (rejections) {
        if (rejections.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline,
                    size: 64, color: Colors.green),
                SizedBox(height: 16),
                Text(
                  'No rejections recorded',
                  style: TextStyle(
                      fontSize: 18, color: Colors.grey),
                ),
                SizedBox(height: 8),
                Text(
                  'Rejections from completed polish batches\nwill appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        // Total rejection weight
        final totalRejWt = rejections.fold<double>(
            0, (sum, r) => sum + r.rejectionWeightGrams);

        return Column(
          children: [
            // Summary header
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.orange.shade700,
                    Colors.deepOrange.shade800
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Rejection Metal',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        '${(totalRejWt / 1000).toStringAsFixed(3)} kg',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${rejections.length} batches',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            // List
            Expanded(
              child: ListView.builder(
                padding:
                    const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: rejections.length,
                itemBuilder: (context, index) {
                  return _RejectionCard(tx: rejections[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Rejection Card ───────────────────────────────────────────────────────────
class _RejectionCard extends StatelessWidget {
  final PolishTransactionModel tx;
  const _RejectionCard({required this.tx});

  @override
  Widget build(BuildContext context) {
    final receivedDate = tx.receivedDate != null
        ? DateFormat('dd MMM yyyy').format(tx.receivedDate!)
        : '—';
    final totalRejWtG = tx.rejectionWeightGrams;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (ctx) => _RejectionDetailSheet(tx: tx),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Header row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.block_outlined,
                          color: Colors.orange.shade700, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '#PLH-${tx.id.substring(0, 6).toUpperCase()}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          receivedDate,
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Text(
                    '${totalRejWtG.toStringAsFixed(2)}g',
                    style: TextStyle(
                        color: Colors.orange.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
              ],
            ),

            // Design and karigar info
            if (tx.designName != null || tx.workerName != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    if (tx.designName != null) ...[
                      const Icon(Icons.style_outlined,
                          size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${tx.designNumber ?? ''} ${tx.designName ?? ''}',
                          style: AppTextStyles.bodySmall.copyWith(
                              fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    if (tx.workerName != null) ...[
                      const SizedBox(width: 12),
                      const Icon(Icons.person_outline,
                          size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        tx.workerName!,
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Rejection credited to (original manufacturing karigar)
            if (tx.sourceWorkerName != null && tx.sourceWorkerName!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Row(
                  children: [
                    Icon(Icons.arrow_forward_rounded,
                        size: 14, color: Colors.blue.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'Credited to: ',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: Colors.blue.shade600),
                    ),
                    Text(
                      tx.sourceWorkerName!,
                      style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.blue.shade800,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}

// ─── Rejection Detail Sheet ───────────────────────────────────────────────────
class _RejectionDetailSheet extends StatelessWidget {
  final PolishTransactionModel tx;
  const _RejectionDetailSheet({required this.tx});

  @override
  Widget build(BuildContext context) {
    final sizes = <String>{
      ...tx.sizeRejectionJodi.keys,
      ...tx.sizeRejectionBangles.keys,
    }.toList()..sort();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).padding.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text('Rejection Details', style: AppTextStyles.titleLarge),
          const SizedBox(height: 16),
          
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Weight', style: TextStyle(color: Colors.orange.shade800, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${tx.rejectionWeightGrams.toStringAsFixed(2)}g',
                        style: TextStyle(color: Colors.orange.shade900, fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                Icon(Icons.monitor_weight_outlined, color: Colors.orange.shade400, size: 32),
              ],
            ),
          ),
          
          if (sizes.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Size Breakdown', style: AppTextStyles.titleMedium),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    child: Row(
                      children: [
                        Expanded(flex: 2, child: Text('Size', style: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold))),
                        Expanded(flex: 3, child: Text('Jodi', style: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                        Expanded(flex: 3, child: Text('Bangles', style: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.right)),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ...sizes.map((size) {
                    final jodi = tx.sizeRejectionJodi[size] ?? 0;
                    final bangles = tx.sizeRejectionBangles[size] ?? 0;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(flex: 2, child: Text(size, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600))),
                              Expanded(flex: 3, child: Text(jodi > 0 ? jodi.toString() : '-', style: AppTextStyles.bodyMedium, textAlign: TextAlign.center)),
                              Expanded(flex: 3, child: Text(bangles > 0 ? bangles.toString() : '-', style: AppTextStyles.bodyMedium, textAlign: TextAlign.right)),
                            ],
                          ),
                        ),
                        if (size != sizes.last) const Divider(height: 1),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Scrap Tab ────────────────────────────────────────────────────────────────
class _ScrapTab extends ConsumerWidget {
  const _ScrapTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scrapAsync = ref.watch(scrapLogsProvider);

    return scrapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error: $e'),
            TextButton(
              onPressed: () => ref.refresh(scrapLogsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return const Center(
            child: Column(
               mainAxisAlignment: MainAxisAlignment.center,
               children: [
                 Icon(Icons.delete_outline, size: 64, color: Colors.grey),
                 SizedBox(height: 16),
                 Text(
                   'No scrap metal recorded',
                   style: TextStyle(fontSize: 18, color: Colors.grey),
                 ),
                 SizedBox(height: 8),
                 Text(
                   'Scrap generated from gold stage rejections\nwill appear here.',
                   textAlign: TextAlign.center,
                   style: TextStyle(color: Colors.grey),
                 ),
               ],
            ),
          );
        }

        final totalScrapKg = logs.fold<double>(0, (sum, log) => sum + log.weightKg);

        return Column(
          children: [
            // Summary header
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.shade700, Colors.grey.shade900],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Scrap Metal',
                          style: TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        '${totalScrapKg.toStringAsFixed(3)} kg',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${logs.length} logs',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            // List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: logs.length,
                itemBuilder: (context, index) {
                  return _ScrapCard(log: logs[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScrapCard extends StatelessWidget {
  final ScrapLogModel log;
  const _ScrapCard({required this.log});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (ctx) => _ScrapDetailSheet(log: log),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.delete_outline,
                          color: Colors.grey.shade700, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          log.sourceStage.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          DateFormat('dd MMM yyyy').format(log.date),
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    '${(log.weightKg * 1000).toStringAsFixed(2)}g',
                    style: TextStyle(
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
              ],
            ),
            if (log.designName != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.style_outlined, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      '${log.designNumber ?? ''} ${log.designName ?? ''}',
                      style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
            if (log.notes != null && log.notes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Note: ${log.notes}',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}

// ─── Scrap Detail Sheet ───────────────────────────────────────────────────────
class _ScrapDetailSheet extends StatelessWidget {
  final ScrapLogModel log;
  const _ScrapDetailSheet({required this.log});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).padding.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text('Scrap Details', style: AppTextStyles.titleLarge),
          const SizedBox(height: 16),
          
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Weight', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${(log.weightKg * 1000).toStringAsFixed(2)}g',
                        style: TextStyle(color: Colors.grey.shade900, fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                Icon(Icons.scale_outlined, color: Colors.grey.shade400, size: 32),
              ],
            ),
          ),
          
          if (log.jodiCount > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Jodi', style: TextStyle(color: Colors.blue.shade700, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text('${log.jodiCount}',
                          style: TextStyle(color: Colors.blue.shade900, fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Icon(Icons.scatter_plot_outlined, color: Colors.blue.shade400, size: 32),
                ],
              ),
            ),
          ],
          
          if (log.notes != null && log.notes!.isNotEmpty) ...[
             const SizedBox(height: 24),
             Text('Notes', style: AppTextStyles.titleMedium),
             const SizedBox(height: 8),
             Text(log.notes!, style: AppTextStyles.bodyMedium),
          ],
          
          const SizedBox(height: 16),
          Text(
            '* Size-wise breakdown is not tracked for scrap metal.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontStyle: FontStyle.italic),
          )
        ],
      ),
    );
  }
}

