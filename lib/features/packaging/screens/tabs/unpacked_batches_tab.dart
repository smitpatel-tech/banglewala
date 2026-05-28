import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../providers/packaging_providers.dart';
import '../../widgets/unpacked_batch_card.dart';

class UnpackedBatchesTab extends ConsumerWidget {
  const UnpackedBatchesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batchesAsync = ref.watch(unpackedBatchesProvider);

    return batchesAsync.when(
      data: (batches) {
        if (batches.isEmpty) {
          return const Center(
            child: Text(
              'No unpacked batches currently.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          itemCount: batches.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final batch = batches[index];
            return UnpackedBatchCard(batch: batch);
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.stagePackaging),
      ),
      error: (error, stack) => Center(
        child: Text(
          'Error loading batches: $error',
          style: const TextStyle(color: Colors.red),
        ),
      ),
    );
  }
}
