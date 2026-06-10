import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/stock_providers.dart';

class StockListScreen extends ConsumerStatefulWidget {
  const StockListScreen({super.key});

  @override
  ConsumerState<StockListScreen> createState() => _StockListScreenState();
}

class _StockListScreenState extends ConsumerState<StockListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stockAsync = ref.watch(stockBatchesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/inventory/stock/add'),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          'Add Stock',
          style: AppTextStyles.bodyMediumMedium.copyWith(color: Colors.white),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          // ── App Bar ────────────────────────────────────────────────────────
          SliverAppBar(
            backgroundColor: AppColors.surface,
            elevation: 0,
            pinned: true,
            expandedHeight: 140,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(48, 0, 16, 16),
              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ready Stock', style: AppTextStyles.headlineSmall),
                  const SizedBox(height: 2),
                  stockAsync.whenData((list) => list).maybeWhen(
                        data: (list) => Text(
                          '${list.length} item${list.length == 1 ? '' : 's'} available',
                          style: AppTextStyles.metadata,
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                ],
              ),
            ),
          ),

          // ── Search Bar ─────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: _SearchBar(controller: _searchController, ref: ref),
            ),
          ),

          // ── Content ────────────────────────────────────────────────────────
          stockAsync.when(
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.error, size: 48),
                    const SizedBox(height: 12),
                    Text('Failed to load stock',
                        style: AppTextStyles.cardTitle),
                    const SizedBox(height: 4),
                    Text(e.toString(),
                        style: AppTextStyles.metadata,
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return SliverFillRemaining(
                  child: _EmptyState(
                    isFiltered: _searchController.text.isNotEmpty,
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _StockCard(item: items[i]),
                    ),
                    childCount: items.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── Search Bar ────────────────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final WidgetRef ref;

  const _SearchBar({required this.controller, required this.ref});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: controller,
        style: AppTextStyles.bodyMedium,
        decoration: InputDecoration(
          hintText: 'Search by design name or number...',
          hintStyle: AppTextStyles.metadata,
          prefixIcon: const Icon(Icons.search_rounded,
              color: AppColors.neutralIndicator, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, __) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: AppColors.neutralIndicator, size: 18),
                onPressed: () {
                  controller.clear();
                  ref.read(stockSearchQueryProvider.notifier).clear();
                },
              );
            },
          ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        onChanged: (v) =>
            ref.read(stockSearchQueryProvider.notifier).update(v),
      ),
    );
  }
}

// ── Stock Card ────────────────────────────────────────────────────────────────

class _StockCard extends StatelessWidget {
  final UnifiedStockItem item;
  const _StockCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final jodiMap = item.sizesJodi;
    final totalJodi = item.totalJodis;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Card Header ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: item.isManual
                        ? AppColors.secondaryContainer
                        : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item.isManual
                        ? Icons.add_box_rounded
                        : Icons.inventory_2_rounded,
                    color: item.isManual
                        ? AppColors.secondary
                        : AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.designName,
                        style: AppTextStyles.cardTitle,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _Chip(
                            label: '#${item.designNumber}',
                            color: AppColors.stageGold,
                          ),
                          const SizedBox(width: 6),
                          if (!item.isManual && item.batchLabel != null)
                            _Chip(
                              label: item.batchLabel!,
                              color: AppColors.primary,
                            ),
                          if (item.isManual)
                            _Chip(
                              label: 'Manual',
                              color: AppColors.secondary,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Ready badge
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.success, size: 12),
                          const SizedBox(width: 4),
                          Text('Ready',
                              style: AppTextStyles.badge
                                  .copyWith(color: AppColors.success)),
                        ],
                      ),
                    ),
                    if (item.section != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Section ${item.section}',
                          style: AppTextStyles.badge
                              .copyWith(color: AppColors.primary),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // ── Metrics Row ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _MetricCell(
                    label: 'Total Jodis',
                    value: totalJodi > 0
                        ? totalJodi.toStringAsFixed(0)
                        : '—',
                    icon: Icons.shopping_bag_outlined,
                    color: AppColors.stageGold,
                  ),
                ),
                Container(width: 1, height: 40, color: AppColors.border),
                Expanded(
                  child: _MetricCell(
                    label: 'Sizes',
                    value: jodiMap.isNotEmpty
                        ? jodiMap.keys.take(3).join(', ')
                        : '—',
                    icon: Icons.straighten_rounded,
                    color: AppColors.stageMena,
                  ),
                ),
                Container(width: 1, height: 40, color: AppColors.border),
                Expanded(
                  child: _MetricCell(
                    label: 'Cost / Jodi',
                    value: item.costPerJodi != null
                        ? '₹${item.costPerJodi!.toStringAsFixed(0)}'
                        : '—',
                    isPlaceholder: item.costPerJodi == null,
                    icon: Icons.currency_rupee_rounded,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),

          // ── Size Breakdown ────────────────────────────────────────────────
          if (jodiMap.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(color: AppColors.border, height: 1),
                  const SizedBox(height: 12),
                  Text('Size Breakdown',
                      style: AppTextStyles.labelSmall
                          .copyWith(letterSpacing: 0.8)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: jodiMap.entries.map((e) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          '${e.key}: ${e.value.toStringAsFixed(0)} jodi',
                          style: AppTextStyles.labelMedium
                              .copyWith(color: AppColors.textPrimary),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

          // ── Notes ─────────────────────────────────────────────────────────
          if (item.notes != null && item.notes!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.notes_rounded,
                      size: 14, color: AppColors.neutralIndicator),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(item.notes!,
                        style: AppTextStyles.metadata),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: AppTextStyles.badge.copyWith(color: color),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isPlaceholder;

  const _MetricCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.isPlaceholder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 4),
          isPlaceholder
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      style: AppTextStyles.cardTitle
                          .copyWith(color: AppColors.textHint),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.access_time_rounded,
                        color: AppColors.textHint, size: 11),
                  ],
                )
              : Text(
                  value,
                  style:
                      AppTextStyles.cardTitle.copyWith(color: color),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.metadata,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Empty State ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final bool isFiltered;

  const _EmptyState({this.isFiltered = false});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.inventory_2_rounded,
                color: AppColors.primary, size: 40),
          ),
          const SizedBox(height: 20),
          Text(
            isFiltered ? 'No matches found' : 'No stock yet',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 8),
          Text(
            isFiltered
                ? 'Try a different search term.'
                : 'Tap "Add Stock" to add inventory manually,\nor complete a batch through the factory pipeline.',
            style: AppTextStyles.metadata,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
