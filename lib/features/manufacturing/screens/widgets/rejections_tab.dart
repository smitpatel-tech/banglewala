import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../polish/providers/polish_providers.dart';
import 'month_filter_header.dart';
import 'rejection_card.dart';

class RejectionsTab extends ConsumerWidget {
  const RejectionsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rejectionsAsync = ref.watch(polishRejectionsProvider);

    return Column(
      children: [
        const MonthFilterHeader(title: 'Rejections'),
        Expanded(
          child: rejectionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(formatNetworkError(e)),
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
                Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
                SizedBox(height: 16),
                Text(
                  'No rejections recorded',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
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

        final totalRejWt = rejections.fold<double>(
            0, (sum, r) => sum + r.rejectionWeightGrams);

        return Column(
          children: [
            // Summary header
            Container(
              margin: const EdgeInsets.all(16),
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.orange.shade700,
                    Colors.deepOrange.shade800,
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: rejections.length,
                itemBuilder: (context, index) {
                  return RejectionCard(tx: rejections[index]);
                },
              ),
            ),
          ],
        );
            },
          ),
        ),
      ],
    );
  }
}
