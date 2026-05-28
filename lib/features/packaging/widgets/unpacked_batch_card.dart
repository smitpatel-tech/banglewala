import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../dashboard/models/batch_tracking_model.dart';

class UnpackedBatchCard extends StatelessWidget {
  final BatchTrackingModel batch;

  const UnpackedBatchCard({
    super.key,
    required this.batch,
  });

  @override
  Widget build(BuildContext context) {
    // Get the latest mena entry to display sizes/weights.
    final menaEntry = batch.menaEntries.isNotEmpty ? batch.menaEntries.last : null;
    final sizeJodis = menaEntry?.sizeJodiReceived ?? {};
    final sizeWeights = menaEntry?.sizeWeightsReceived ?? {};
    final totalWeightReceived = menaEntry?.weightReceived ?? batch.totalMenaWeightGiven;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: AppColors.stagePackaging.withValues(alpha: 0.2),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent, // Remove ExpansionTile borders
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.stagePackaging.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.inventory_2_rounded,
                    color: AppColors.stagePackaging,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        batch.batchLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.stagePackaging,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${batch.designName ?? "Unknown"} • ${batch.designNumber ?? "No."}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Ready',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.stagePackaging,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${totalWeightReceived.toStringAsFixed(2)} g',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Divider(height: 16),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.straighten_rounded, size: 18, color: Colors.grey),
                    SizedBox(width: 8),
                    Text(
                      'Size-wise Breakdown',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              if (sizeJodis.isEmpty && sizeWeights.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No breakdown data available from Mena stage.',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                )
              else
                ...sizeJodis.keys.map((size) {
                  final jodis = sizeJodis[size] ?? 0.0;
                  final weight = sizeWeights[size] ?? 0.0;
                  // Only show sizes that have a count or weight > 0
                  if (jodis <= 0 && weight <= 0) return const SizedBox.shrink();
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0, left: 26),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Size $size',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '${jodis.toStringAsFixed(jodis.truncateToDouble() == jodis ? 0 : 1)} Jodis • ${weight.toStringAsFixed(2)} g',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // TODO: Implement "Receive Work / Pack" logic which will insert into packaging_records
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Packaging flow not yet implemented')),
                    );
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Start Packaging'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.stagePackaging,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
