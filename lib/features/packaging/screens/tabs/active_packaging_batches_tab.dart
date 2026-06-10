import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/packaging_providers.dart';
import '../../widgets/active_packaging_batch_card.dart';
import '../../../../core/constants/app_colors.dart';

class ActivePackagingBatchesTab extends ConsumerWidget {
  const ActivePackagingBatchesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBatches = ref.watch(activePackagingBatchesProvider);

    return asyncBatches.when(
      data: (batches) {
        if (batches.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined,
                    size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                const SizedBox(height: 16),
                const Text('No active packaging batches',
                    style: TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          );
        }

        return RefreshIndicator(
          color: AppColors.stagePackaging,
          onRefresh: () async {
            ref.invalidate(activePackagingBatchesProvider);
          },
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: batches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return ActivePackagingBatchCard(batch: batches[index]);
            },
          ),
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.stagePackaging),
      ),
      error: (err, stack) => Center(
        child: Text('Error: $err', style: const TextStyle(color: AppColors.error)),
      ),
    );
  }
}
