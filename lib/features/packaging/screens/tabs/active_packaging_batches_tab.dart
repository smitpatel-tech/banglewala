import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/packaging_providers.dart';
import '../../widgets/active_packaging_batch_card.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';

class ActivePackagingBatchesTab extends ConsumerWidget {
  const ActivePackagingBatchesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncActive = ref.watch(activePackagingBatchesProvider);

    return RefreshIndicator(
      color: AppColors.stagePackaging,
      onRefresh: () async => ref.invalidate(activePackagingBatchesProvider),
      child: asyncActive.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: ShimmerLoading(itemCount: 3),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error: $e',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error)),
          ),
        ),
        data: (batches) {
          if (batches.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120),
                EmptyStateWidget(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Active Packaging',
                  subtitle: 'Batches currently being packaged will appear here.',
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: batches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => ActivePackagingBatchCard(batch: batches[i]),
          );
        },
      ),
    );
  }
}
