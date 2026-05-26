import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../repositories/designs_repository.dart';
import '../../../shared/models/design_model.dart';
import 'package:cached_network_image/cached_network_image.dart';

class DesignsListScreen extends ConsumerWidget {
  const DesignsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final designsState = ref.watch(designsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Designs', style: AppTextStyles.headlineSmall),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(designsProvider.notifier).refresh(),
          ),
        ],
      ),
      body: designsState.when(
        data: (designs) {
          if (designs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.design_services_outlined,
                      size: 64, color: AppColors.textHint),
                  const SizedBox(height: 16),
                  const Text('No designs yet',
                      style: AppTextStyles.headlineMedium),
                  const SizedBox(height: 8),
                  const Text('Tap + to add your first design',
                      style: AppTextStyles.bodySmall),
                ],
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.72,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: designs.length,
            itemBuilder: (context, index) =>
                _DesignCard(design: designs[index]),
          );
        },
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              const Text('Could not load designs',
                  style: AppTextStyles.bodyLarge),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => ref.read(designsProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/inventory/designs/add'),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add, color: AppColors.onPrimary),
      ),
    );
  }
}

// ── Design Card ──────────────────────────────────────────────────────────────

class _DesignCard extends StatelessWidget {
  const _DesignCard({required this.design});
  final DesignModel design;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: design.photoUrl != null && design.photoUrl!.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: design.photoUrl!,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: AppColors.surfaceVariant,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: AppColors.surfaceVariant,
                      child: Center(
                        child: Icon(Icons.image_not_supported,
                            color: AppColors.onSurfaceVariant, size: 36),
                      ),
                    ),
                  )
                : Container(
                    color: AppColors.surfaceVariant,
                    child: Center(
                      child: Icon(Icons.image_not_supported,
                          color: AppColors.onSurfaceVariant, size: 36),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        design.nameEn,
                        style: AppTextStyles.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () =>
                          context.push('/inventory/designs/edit', extra: design),
                      borderRadius: BorderRadius.circular(16),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.edit_outlined,
                            size: 16, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('#${design.designNumber}',
                    style: AppTextStyles.labelMedium),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.scale,
                        size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        design.sizeWeights.isNotEmpty
                            ? design.sizeWeights.entries
                                .map((e) =>
                                    '${e.key}:${e.value.toStringAsFixed(1)}g')
                                .join('  ')
                            : (design.weightGm != null
                                ? '${design.weightGm}g'
                                : '-'),
                        style: AppTextStyles.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (design.setSize != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Set ${design.setSize}',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.primary),
                        ),
                      ),
                  ],
                ),
                if (design.availableSizes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    children: design.availableSizes
                        .map((s) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(s, style: AppTextStyles.labelSmall),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

