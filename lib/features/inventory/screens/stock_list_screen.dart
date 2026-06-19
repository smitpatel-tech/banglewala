import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/error_formatter.dart';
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
    final summaryAsync = ref.watch(designStockSummaryProvider);
    final statsAsync = ref.watch(stockDashboardStatsProvider);
    final sortMode = ref.watch(stockSortModeProvider);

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
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Ready Stock', style: AppTextStyles.headlineSmall),
                summaryAsync.maybeWhen(
                  data: (list) => Text(
                    '${list.length} design${list.length == 1 ? '' : 's'}',
                    style: AppTextStyles.metadata,
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),

          // ── Search Bar ─────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: TextField(
                  controller: _searchController,
                  style: AppTextStyles.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Search Design...',
                    hintStyle: AppTextStyles.metadata,
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: AppColors.neutralIndicator, size: 20),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (context, value, child) {
                        if (value.text.isEmpty) return const SizedBox.shrink();
                        return IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: AppColors.neutralIndicator, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            ref.read(stockSearchQueryProvider.notifier).clear();
                          },
                        );
                      },
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 13),
                  ),
                  onChanged: (v) =>
                      ref.read(stockSearchQueryProvider.notifier).update(v),
                ),
              ),
            ),
          ),

          // ── Dashboard Summary Strip ────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _DashboardStrip(statsAsync: statsAsync),
            ),
          ),

          // ── Sort Chips ─────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _SortChip(
                      label: 'Most Stock',
                      icon: Icons.arrow_downward_rounded,
                      isSelected: sortMode == StockSortMode.mostStock,
                      onTap: () => ref
                          .read(stockSortModeProvider.notifier)
                          .set(StockSortMode.mostStock),
                    ),
                    const SizedBox(width: 8),
                    _SortChip(
                      label: 'Lowest Stock',
                      icon: Icons.arrow_upward_rounded,
                      isSelected: sortMode == StockSortMode.leastStock,
                      onTap: () => ref
                          .read(stockSortModeProvider.notifier)
                          .set(StockSortMode.leastStock),
                    ),
                    const SizedBox(width: 8),
                    _SortChip(
                      label: 'Recently Produced',
                      icon: Icons.schedule_rounded,
                      isSelected: sortMode == StockSortMode.recentlyProduced,
                      onTap: () => ref
                          .read(stockSortModeProvider.notifier)
                          .set(StockSortMode.recentlyProduced),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 10)),

          // ── Design Cards List ──────────────────────────────────────────────
          summaryAsync.when(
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
                    Text(formatNetworkError(e),
                        style: AppTextStyles.metadata,
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
            data: (designs) {
              if (designs.isEmpty) {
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
                      child: _DesignCard(summary: designs[i]),
                    ),
                    childCount: designs.length,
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

// ── Dashboard Summary Strip ───────────────────────────────────────────────────

class _DashboardStrip extends StatelessWidget {
  final AsyncValue<StockDashboardStats> statsAsync;

  const _DashboardStrip({required this.statsAsync});

  @override
  Widget build(BuildContext context) {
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
      child: statsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Could not load stats', style: AppTextStyles.metadata),
        ),
        data: (stats) => IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.design_services_rounded,
                  color: AppColors.primary,
                  label: 'Total Designs',
                  value: stats.totalDesigns.toString(),
                ),
              ),
              _VerticalDivider(),
              Expanded(
                child: _StatTile(
                  icon: Icons.shopping_bag_outlined,
                  color: AppColors.stageGold,
                  label: 'Total Stock',
                  value: _formatJodi(stats.totalJodi),
                  suffix: 'Jodi',
                ),
              ),
              _VerticalDivider(),
              Expanded(
                child: _StatTile(
                  icon: Icons.currency_rupee_rounded,
                  color: AppColors.success,
                  label: 'Inv. Value',
                  value: _formatCurrency(stats.totalInventoryValue),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatJodi(double v) {
    if (v >= 1000) {
      return '${(v / 1000).toStringAsFixed(1)}K';
    }
    return v.toStringAsFixed(0);
  }

  static String _formatCurrency(double v) {
    if (v >= 100000) {
      return '₹${(v / 100000).toStringAsFixed(1)}L';
    }
    if (v >= 1000) {
      return '₹${(v / 1000).toStringAsFixed(1)}K';
    }
    return '₹${v.toStringAsFixed(0)}';
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, color: AppColors.border);
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? suffix;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: AppTextStyles.metricMedium.copyWith(
                    color: color,
                    fontSize: 18,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (suffix != null) ...[
                const SizedBox(width: 3),
                Text(suffix!,
                    style: AppTextStyles.labelSmall.copyWith(color: color)),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.labelSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Sort Chip ─────────────────────────────────────────────────────────────────

class _SortChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SortChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? Colors.white : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Design Card ───────────────────────────────────────────────────────────────

class _DesignCard extends StatelessWidget {
  final DesignStockSummary summary;

  const _DesignCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final totalJodi = summary.totalJodis;
    final avgCost = summary.weightedAvgCost;
    final fmt = NumberFormat('#,##0', 'en_IN');

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      shadowColor: AppColors.textPrimary.withValues(alpha: 0.04),
      child: InkWell(
        onTap: () => context.push('/inventory/stock/design', extra: summary),
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Icon avatar
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.inventory_2_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.designName,
                          style: AppTextStyles.cardTitle,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _Chip(
                              label: '#${summary.designNumber}',
                              color: AppColors.stageGold,
                            ),
                            const SizedBox(width: 6),
                            _Chip(
                              label:
                                  '${summary.batchCount} Batch${summary.batchCount == 1 ? '' : 'es'}',
                              color: AppColors.stageMena,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Arrow
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.neutralIndicator,
                    size: 22,
                  ),
                ],
              ),
            ),

            // ── Divider ─────────────────────────────────────────────────
            const Divider(height: 1, color: AppColors.border),

            // ── Metrics Row ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricCell(
                      label: 'Available',
                      value: '${fmt.format(totalJodi)} Jodi',
                      icon: Icons.shopping_bag_outlined,
                      color: AppColors.stageGold,
                    ),
                  ),
                  Container(width: 1, height: 36, color: AppColors.border),
                  Expanded(
                    child: _MetricCell(
                      label: 'Avg Cost',
                      value: avgCost != null
                          ? '₹${avgCost.toStringAsFixed(2)}'
                          : '—',
                      icon: Icons.currency_rupee_rounded,
                      color: AppColors.secondary,
                      isPlaceholder: avgCost == null,
                    ),
                  ),
                ],
              ),
            ),

            // ── Tap Hint Footer ──────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.layers_rounded,
                      size: 12, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Tap to view batch details →',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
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
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              isPlaceholder
                  ? Row(
                      children: [
                        Text(
                          value,
                          style: AppTextStyles.labelLarge
                              .copyWith(color: AppColors.textHint),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.access_time_rounded,
                            color: AppColors.textHint, size: 11),
                      ],
                    )
                  : Text(
                      value,
                      style: AppTextStyles.labelLarge.copyWith(color: color),
                      overflow: TextOverflow.ellipsis,
                    ),
              Text(label, style: AppTextStyles.metadata),
            ],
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
            isFiltered ? 'No designs found' : 'No stock yet',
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
