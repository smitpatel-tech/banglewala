import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_text_styles.dart';
import '../../providers/metal_management_provider.dart';
import '../../widgets/add_metal_purchase_dialog.dart';
import 'month_filter_header.dart';
import 'purchase_issues_sheet.dart';

// ─── FAB: only visible on the Purchases tab ───────────────────────────────────
class PurchasesFab extends StatelessWidget {
  const PurchasesFab({super.key});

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
class PurchasesTab extends ConsumerWidget {
  const PurchasesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchasesAsync = ref.watch(metalPurchasesProvider);

    return Column(
      children: [
        const MonthFilterHeader(title: 'Purchase History'),
        Expanded(
          child: purchasesAsync.when(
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
                            borderRadius:
                                BorderRadius.vertical(top: Radius.circular(20)),
                          ),
                          builder: (ctx) =>
                              PurchaseIssuesSheet(purchase: purchase),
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
                                          DateFormat('dd MMM yyyy').format(purchase.date),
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
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _infoCol('Available',
                                      '${purchase.availableWeightKg.toStringAsFixed(3)} kg'),
                                  _infoCol('Total',
                                      '${purchase.weightKg.toStringAsFixed(3)} kg'),
                                  _infoCol('Rate/kg',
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
          ),
        ),
      ],
    );
  }

  Widget _infoCol(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: AppTextStyles.bodySmall
                .copyWith(color: Colors.grey.shade600)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 14)),
      ],
    );
  }
}
