import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_text_styles.dart';
import '../../providers/metal_management_provider.dart';
import '../../../../shared/models/metal_purchase_model.dart';

class PurchaseIssuesSheet extends ConsumerWidget {
  final MetalPurchaseModel purchase;
  const PurchaseIssuesSheet({super.key, required this.purchase});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issuesAsync = ref.watch(purchaseIssuesProvider(purchase.id));

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).padding.bottom + 24),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Available: ${(purchase.availableWeightKg * 1000).toStringAsFixed(1)}g',
                  style: TextStyle(
                      color: Colors.blue.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6),
              child: issuesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(formatNetworkError(e), style: const TextStyle(color: Colors.red)),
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
                            Icon(Icons.inventory_2_outlined,
                                size: 48, color: Colors.grey),
                            SizedBox(height: 16),
                            Text('No metal given from this purchase.',
                                style: TextStyle(color: Colors.grey)),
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
                          ? DateFormat('dd MMM yyyy')
                              .format(DateTime.parse(issue['date']))
                          : 'Unknown date';
                      final workerName =
                          issue['workers']?['name'] ?? 'Unknown Karigar';
                      final weightKg =
                          (issue['weight_kg'] as num?)?.toDouble() ?? 0.0;
                      final weightG = weightKg * 1000;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          child: Icon(Icons.person_outline,
                              color: Colors.blue.shade700, size: 20),
                        ),
                        title: Text(workerName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                        subtitle: Text(dateStr,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey)),
                        trailing: Text(
                          '${weightG.toStringAsFixed(2)}g',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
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
