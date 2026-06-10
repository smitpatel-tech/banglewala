import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../providers/packaging_providers.dart';
import '../../widgets/unpacked_batch_card.dart';

class UnpackedBatchesTab extends ConsumerWidget {
  const UnpackedBatchesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batchesAsync = ref.watch(unpackedBatchesProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(unpackedBatchesProvider),
      color: AppColors.stagePackaging,
      child: batchesAsync.when(
        data: (batches) {
          if (batches.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120),
                EmptyStateWidget(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Unpacked Batches',
                  subtitle:
                      'Batches that complete Mena stage will appear here for packaging.',
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            itemCount: batches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => UnpackedBatchCard(batch: batches[i]),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: ShimmerLoading(itemCount: 4),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error loading batches:\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ),
      ),
    );
  }
}
