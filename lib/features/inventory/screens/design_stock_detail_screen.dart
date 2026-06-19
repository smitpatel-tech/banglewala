import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/stock_providers.dart';

class DesignStockDetailScreen extends StatelessWidget {
  final DesignStockSummary summary;

  const DesignStockDetailScreen({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_IN');
    final totalJodi = summary.totalJodis;
    final avgCost = summary.weightedAvgCost;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // ── App Bar ──────────────────────────────────────────────────────
          SliverAppBar(
            backgroundColor: AppColors.surface,
            elevation: 0,
            pinned: true,
            leading: const BackButton(color: AppColors.textPrimary),
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(summary.designName,
                    style: AppTextStyles.headlineSmall,
                    overflow: TextOverflow.ellipsis),
                Text('#${summary.designNumber}',
                    style: AppTextStyles.metadata),
              ],
            ),
          ),

          // ── Design Summary Header Card ────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primary,
                      AppColors.primaryDark,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.inventory_2_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  summary.designName,
                                  style: AppTextStyles.titleLarge
                                      .copyWith(color: Colors.white),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '#${summary.designNumber}',
                                    style: AppTextStyles.badge
                                        .copyWith(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _WhiteSummaryTile(
                              label: 'Total Jodi',
                              value: fmt.format(totalJodi),
                              icon: Icons.shopping_bag_outlined,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _WhiteSummaryTile(
                              label: 'Avg Cost / Jodi',
                              value: avgCost != null
                                  ? '₹${avgCost.toStringAsFixed(2)}'
                                  : '—',
                              icon: Icons.currency_rupee_rounded,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _WhiteSummaryTile(
                              label: 'Batches',
                              value: summary.batchCount.toString(),
                              icon: Icons.layers_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Section Label ─────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text('Batch Breakdown',
                  style: AppTextStyles.sectionTitle),
            ),
          ),

          // ── Batch Cards ───────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final item = summary.items[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _BatchCard(item: item, index: i),
                  );
                },
                childCount: summary.items.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── White Summary Tile (inside gradient header) ───────────────────────────────

class _WhiteSummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _WhiteSummaryTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white70, size: 16),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyles.labelLarge.copyWith(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.labelSmall
                .copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

// ── Batch Card ────────────────────────────────────────────────────────────────

class _BatchCard extends StatefulWidget {
  final UnifiedStockItem item;
  final int index;

  const _BatchCard({required this.item, required this.index});

  @override
  State<_BatchCard> createState() => _BatchCardState();
}

class _BatchCardState extends State<_BatchCard>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final fmt = NumberFormat('#,##0', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');

    // Determine batch label
    final String batchLabel = item.isManual
        ? 'Manual Entry'
        : (item.batchLabel ?? 'Batch');

    // Batch date
    final batchDate = item.isManual
        ? item.manual!.createdAt
        : (item.batch!.rawGivenDate ?? item.batch!.menaReceiveDate);

    // Size breakdown — already in memory
    final sizesMap = item.sizesJodi;
    final sortedSizes = sizesMap.keys.toList()..sort();
    final totalJodi = item.totalJodis;
    final costPerJodi = item.costPerJodi;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _expanded ? AppColors.primary.withValues(alpha: 0.4) : AppColors.border,
        ),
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
          // ── Batch Header (tappable) ────────────────────────────────────
          GestureDetector(
            onTap: _toggle,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Batch icon
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: item.isManual
                          ? AppColors.secondaryContainer
                          : AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item.isManual
                          ? Icons.add_box_rounded
                          : Icons.layers_rounded,
                      color: item.isManual
                          ? AppColors.secondary
                          : AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              batchLabel,
                              style: AppTextStyles.labelLarge,
                            ),
                            if (item.isManual) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  'Manual',
                                  style: AppTextStyles.badge
                                      .copyWith(color: AppColors.secondary),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            _InfoChip(
                              icon: Icons.shopping_bag_outlined,
                              label: '${fmt.format(totalJodi)} Jodi',
                              color: AppColors.stageGold,
                            ),
                            const SizedBox(width: 8),
                            if (costPerJodi != null)
                              _InfoChip(
                                icon: Icons.currency_rupee_rounded,
                                label: '₹${costPerJodi.toStringAsFixed(2)}',
                                color: AppColors.secondary,
                              ),
                          ],
                        ),
                        if (batchDate != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded,
                                  size: 11,
                                  color: AppColors.neutralIndicator),
                              const SizedBox(width: 4),
                              Text(
                                dateFmt.format(batchDate),
                                style: AppTextStyles.metadata,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Expand chevron
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _expanded
                          ? AppColors.primary
                          : AppColors.neutralIndicator,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Expandable Size Breakdown ──────────────────────────────────
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: Column(
              children: [
                const Divider(height: 1, color: AppColors.border),

                // Header row
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Size',
                            style: AppTextStyles.labelMedium
                                .copyWith(fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Text('Available',
                            style: AppTextStyles.labelMedium
                                .copyWith(fontWeight: FontWeight.w600),
                            textAlign: TextAlign.right),
                      ),
                    ],
                  ),
                ),

                // Size rows
                ...sortedSizes.map((size) {
                  final jodi = sizesMap[size] ?? 0;
                  return Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Center(
                                  child: Text(
                                    size,
                                    style: AppTextStyles.badge
                                        .copyWith(color: AppColors.primary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${fmt.format(jodi)} Jodi',
                            style: AppTextStyles.labelLarge
                                .copyWith(color: AppColors.stageGold),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // Batch Totals Footer
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Row(
                    children: [
                      const Icon(Icons.summarize_rounded,
                          size: 13, color: AppColors.neutralIndicator),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Batch Total: ${fmt.format(totalJodi)} Jodi',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (costPerJodi != null)
                        Text(
                          'Value: ₹${fmt.format((totalJodi * costPerJodi).round())}',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Info Chip (inside batch card header) ──────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTextStyles.badge.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
