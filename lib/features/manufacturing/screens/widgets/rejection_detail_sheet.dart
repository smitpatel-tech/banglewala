import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../polish/models/polish_models.dart';

class RejectionDetailSheet extends StatelessWidget {
  final PolishTransactionModel tx;
  const RejectionDetailSheet({super.key, required this.tx});

  @override
  Widget build(BuildContext context) {
    final sizes = <String>{
      ...tx.sizeRejectionJodi.keys,
      ...tx.sizeRejectionBangles.keys,
    }.toList()..sort();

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
                    Text('Total Weight',
                        style: TextStyle(
                            color: Colors.orange.shade800, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(
                      '${tx.rejectionWeightGrams.toStringAsFixed(2)}g',
                      style: TextStyle(
                          color: Colors.orange.shade900,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Icon(Icons.monitor_weight_outlined,
                    color: Colors.orange.shade400, size: 32),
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                            flex: 2,
                            child: Text('Size',
                                style: AppTextStyles.labelSmall.copyWith(
                                    fontWeight: FontWeight.bold))),
                        Expanded(
                            flex: 3,
                            child: Text('Jodi',
                                style: AppTextStyles.labelSmall.copyWith(
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center)),
                        Expanded(
                            flex: 3,
                            child: Text('Bangles',
                                style: AppTextStyles.labelSmall.copyWith(
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.right)),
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
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                  flex: 2,
                                  child: Text(size,
                                      style: AppTextStyles.bodyMedium.copyWith(
                                          fontWeight: FontWeight.w600))),
                              Expanded(
                                  flex: 3,
                                  child: Text(
                                      jodi > 0 ? jodi.toString() : '-',
                                      style: AppTextStyles.bodyMedium,
                                      textAlign: TextAlign.center)),
                              Expanded(
                                  flex: 3,
                                  child: Text(
                                      bangles > 0 ? bangles.toString() : '-',
                                      style: AppTextStyles.bodyMedium,
                                      textAlign: TextAlign.right)),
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
