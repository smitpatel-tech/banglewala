import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/settings/providers/business_settings_provider.dart';
import '../models/batch_tracking_model.dart';
import '../providers/tracking_providers.dart';
import '../../../shared/widgets/loading_widget.dart';

class DashboardHomeScreen extends ConsumerWidget {
  const DashboardHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(businessSettingsProvider);
    final businessName = businessAsync.value?.businessName;
    final logoUrl = businessAsync.value?.logoUrl;
    final activeBatchesAsync = ref.watch(activeBatchesProvider);
    final isOwner = ref.watch(isOwnerProvider);
    final today = DateFormat('d MMM yyyy, EEEE').format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(activeBatchesProvider);
            ref.invalidate(completedBatchesProvider);
          },
          child: CustomScrollView(
            slivers: [
              // ── Top header ────────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (logoUrl != null && logoUrl.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primaryContainer,
                            backgroundImage: CachedNetworkImageProvider(logoUrl),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              businessName != null && businessName.isNotEmpty
                                  ? businessName
                                  : 'BangleERP',
                              style: AppTextStyles.pageTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(today, style: AppTextStyles.metadata),
                          ],
                        ),
                      ),
                      if (isOwner)
                        IconButton(
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: AppColors.textSecondary,
                            size: 22,
                          ),
                          tooltip: 'Settings',
                          onPressed: () => context.go('/settings'),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 4)),

              // ── Stage pipeline summary ────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: activeBatchesAsync.when(
                    data: (batches) => _StagePipelineSummary(batches: batches),
                    loading: () => const _PipelineSkeleton(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),

              // ── Recent activity header ─────────────────────────────────────
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text('Recent Batches', style: AppTextStyles.sectionTitle),
                ),
              ),

              // ── Recent activity list ──────────────────────────────────────
              SliverToBoxAdapter(
                child: activeBatchesAsync.when(
                  data: (batches) {
                    final recent = batches.take(6).toList();
                    if (recent.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Center(
                            child: Text(
                              'No active batches in the factory',
                              style: AppTextStyles.metadata,
                            ),
                          ),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: List.generate(recent.length, (i) {
                            return _RecentBatchRow(
                              batch: recent[i],
                              isLast: i == recent.length - 1,
                            );
                          }),
                        ),
                      ),
                    );
                  },
                  loading: () => const ShimmerLoading(itemCount: 4),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(formatNetworkError(e), style: AppTextStyles.metadata),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              // ── Quick actions ─────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickAction(
                          label: 'All Batches',
                          icon: Icons.list_alt_rounded,
                          onTap: () => context.push('/dashboard/batches'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAction(
                          label: 'Sales',
                          icon: Icons.bar_chart_rounded,
                          onTap: () => context.push('/sales'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Stage Pipeline Summary ────────────────────────────────────────────────

class _StagePipelineSummary extends StatelessWidget {
  final List<BatchTrackingModel> batches;
  const _StagePipelineSummary({required this.batches});

  int _countStage(TrackingStage stage) =>
      batches.where((b) => b.currentStage == stage).length;

  @override
  Widget build(BuildContext context) {
    final stages = [
      (label: 'Raw', color: AppColors.stageRaw, stage: TrackingStage.raw),
      (label: 'Polish', color: AppColors.stagePolish, stage: TrackingStage.polish),
      (label: 'Gold', color: AppColors.stageGold, stage: TrackingStage.gold),
      (label: 'Mena', color: AppColors.stageMena, stage: TrackingStage.mena),
      (label: 'Pkg', color: AppColors.stagePackaging, stage: TrackingStage.packaging),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pipeline', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 12),
          Row(
            children: List.generate(stages.length * 2 - 1, (i) {
              if (i.isOdd) {
                // Arrow connector
                return const Expanded(
                  child: Center(
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: AppColors.textHint,
                    ),
                  ),
                );
              }
              final s = stages[i ~/ 2];
              final count = _countStage(s.stage);
              return _StageNode(
                label: s.label,
                color: s.color,
                count: count,
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _StageNode extends StatelessWidget {
  final String label;
  final Color color;
  final int count;

  const _StageNode({
    required this.label,
    required this.color,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: count > 0 ? color.withValues(alpha: 0.12) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: count > 0 ? color.withValues(alpha: 0.4) : AppColors.border,
            ),
          ),
          child: Center(
            child: Text(
              '$count',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: count > 0 ? color : AppColors.textHint,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTextStyles.metadata.copyWith(fontSize: 11),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PipelineSkeleton extends StatelessWidget {
  const _PipelineSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}

// ── Recent Batch Row ──────────────────────────────────────────────────────

class _RecentBatchRow extends StatelessWidget {
  final BatchTrackingModel batch;
  final bool isLast;

  const _RecentBatchRow({required this.batch, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final stage = batch.currentStage;
    final stageName = _stageName(stage);

    return InkWell(
      onTap: () => context.push(
        '/dashboard/batch/${batch.masterBatchId}',
        extra: batch,
      ),
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(isLast ? 0 : 0),
        bottom: Radius.circular(isLast ? 12 : 0),
      ),
      child: Container(
        decoration: BoxDecoration(
          border: isLast
              ? null
              : const Border(
                  bottom: BorderSide(color: AppColors.divider),
                ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Stage color indicator
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: _stageColor(batch.currentStage),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            // Batch ID + design
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    batch.batchLabel,
                    style: AppTextStyles.cardTitle.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (batch.designName != null)
                    Text(
                      batch.designName!,
                      style: AppTextStyles.metadata,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            // Stage badge
            _StageBadge(
              label: stageName, 
              color: _stageColor(stage),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textHint,
            ),
          ],
        ),
      ),
    );
  }

  Color _stageColor(TrackingStage s) {
    switch (s) {
      case TrackingStage.raw: return AppColors.stageRaw;
      case TrackingStage.polish: return AppColors.stagePolish;
      case TrackingStage.gold: return AppColors.stageGold;
      case TrackingStage.mena: return AppColors.stageMena;
      case TrackingStage.packaging: return AppColors.stagePackaging;
      case TrackingStage.inventory: return AppColors.success;
    }
  }

  String _stageName(TrackingStage s) {
    switch (s) {
      case TrackingStage.raw: return 'Raw';
      case TrackingStage.polish: return 'Polish';
      case TrackingStage.gold: return 'Gold';
      case TrackingStage.mena: return 'Mena';
      case TrackingStage.packaging: return 'Packaging';
      case TrackingStage.inventory: return 'Done';
    }
  }
}

// ── Status Badge ──────────────────────────────────────────────────────────

class _StageBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StageBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

// ── Quick Action ──────────────────────────────────────────────────────────

class _QuickAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}
