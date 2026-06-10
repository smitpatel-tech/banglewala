import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../../dashboard/providers/tracking_providers.dart';

class ManufacturingHomeScreen extends ConsumerWidget {
  const ManufacturingHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(isOwnerProvider);
    final today = DateFormat('MMM d, yyyy').format(DateTime.now());

    final activeBatchesAsync = ref.watch(activeBatchesProvider);
    final activeBatches = activeBatchesAsync.value ?? [];

    int rawCount = 0;
    int polishCount = 0;
    int goldCount = 0;
    int menaCount = 0;
    int packagingCount = 0;

    for (final batch in activeBatches) {
      switch (batch.currentStage) {
        case TrackingStage.raw:
          rawCount++;
          break;
        case TrackingStage.polish:
          polishCount++;
          break;
        case TrackingStage.gold:
          goldCount++;
          break;
        case TrackingStage.mena:
          menaCount++;
          break;
        case TrackingStage.packaging:
          packagingCount++;
          break;
        case TrackingStage.inventory:
          break;
      }
    }

    final stages = [
      _StageData(
        title: 'Raw Bangles',
        subtitle: 'Give & receive raw work',
        icon: Icons.lens_blur_rounded,
        route: '/manufacturing/raw-bangles',
        color: AppColors.stageRaw,
        stageNumber: 1,
        activeBatches: rawCount,
      ),
      _StageData(
        title: 'Polish',
        subtitle: 'Surface finishing',
        icon: Icons.auto_awesome_rounded,
        route: '/manufacturing/polish',
        color: AppColors.stagePolish,
        stageNumber: 2,
        activeBatches: polishCount,
      ),
      _StageData(
        title: 'Gold',
        subtitle: 'Gold plating',
        icon: Icons.workspace_premium_rounded,
        route: '/manufacturing/gold',
        color: AppColors.stageGold,
        stageNumber: 3,
        activeBatches: goldCount,
      ),
      _StageData(
        title: 'Mena',
        subtitle: 'Enamel & detailing',
        icon: Icons.format_paint_rounded,
        route: '/manufacturing/mena',
        color: AppColors.stageMena,
        stageNumber: 4,
        activeBatches: menaCount,
      ),
      _StageData(
        title: 'Packaging',
        subtitle: 'Final dispatch',
        icon: Icons.local_shipping_rounded,
        route: '/manufacturing/packaging',
        color: AppColors.stagePackaging,
        stageNumber: 5,
        activeBatches: packagingCount,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Header ───────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Production Stages',
                              style: AppTextStyles.pageTitle),
                          const SizedBox(height: 4),
                          const Text(
                            'Track your production flow',
                            style: AppTextStyles.metadata,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        today,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            // ── Horizontal pipeline visual ────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: List.generate(stages.length * 2 - 1, (i) {
                      if (i.isOdd) {
                        return const Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Divider(
                              thickness: 1.5,
                              color: AppColors.border,
                            ),
                          ),
                        );
                      }
                      final s = stages[i ~/ 2];
                      return _PipelineStepNode(stage: s);
                    }),
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            // ── Stage list ───────────────────────────────────────────────
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    return _StageListItem(
                      stage: stages[index],
                    );
                  },
                  childCount: stages.length,
                ),
              ),
            ),

            if (isOwner)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/manufacturing/metal-purchase'),
                    icon: const Icon(Icons.inventory_rounded, size: 18),
                    label: const Text('Metal Purchase Ledger'),
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────────────

class _StageData {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final Color color;
  final int stageNumber;
  final int activeBatches;

  const _StageData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.color,
    required this.stageNumber,
    required this.activeBatches,
  });
}

// ── Pipeline step node (horizontal visual) ────────────────────────────────────

class _PipelineStepNode extends StatelessWidget {
  final _StageData stage;
  const _PipelineStepNode({required this.stage});

  @override
  Widget build(BuildContext context) {
    // Use the cohesive stage color
    final color = stage.color;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(stage.icon, color: color, size: 16),
        ),
        const SizedBox(height: 6),
        Text(
          stage.stageNumber == 1
              ? 'Raw'
              : stage.title.split(' ').first,
          style: AppTextStyles.metadata.copyWith(
            fontSize: 10,
            color: color,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ── Stage list item (tappable row) ─────────────────────────────────────────────

class _StageListItem extends StatefulWidget {
  final _StageData stage;

  const _StageListItem({required this.stage});

  @override
  State<_StageListItem> createState() => _StageListItemState();
}

class _StageListItemState extends State<_StageListItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final bool isActive = _isHovered;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: InkWell(
          onTap: () {
            // Briefly show active state before routing
            setState(() => _isHovered = true);
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) {
                setState(() => _isHovered = false);
                context.push(widget.stage.route);
              }
            });
          },
          onTapDown: (_) => setState(() => _isHovered = true),
          onTapCancel: () => setState(() => _isHovered = false),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive ? widget.stage.color : AppColors.border,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                // Thin left accent bar for active state
                Container(
                  width: 4,
                  height: 80,
                  decoration: BoxDecoration(
                    color: isActive ? widget.stage.color : Colors.transparent,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(11),
                      bottomLeft: Radius.circular(11),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        // Title + subtitle
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: widget.stage.color.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Stage ${widget.stage.stageNumber}',
                                        style: AppTextStyles.badge.copyWith(
                                          color: widget.stage.color,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        widget.stage.title,
                                        style: AppTextStyles.cardTitle.copyWith(
                                          color: AppColors.textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.stage.subtitle,
                                  style: AppTextStyles.metadata,
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 16),

                          // Active batch count
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${widget.stage.activeBatches}',
                                style: AppTextStyles.metricMedium.copyWith(
                                  color: widget.stage.color,
                                ),
                              ),
                              Text('Active', style: AppTextStyles.metadata),
                            ],
                          ),

                          const SizedBox(width: 16),

                          // Chevron
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 24,
                            color: isActive
                                ? widget.stage.color
                                : AppColors.neutralIndicator,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
