import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../models/batch_tracking_model.dart';
import '../providers/tracking_providers.dart';

class DashboardBatchesScreen extends ConsumerStatefulWidget {
  const DashboardBatchesScreen({super.key});

  @override
  ConsumerState<DashboardBatchesScreen> createState() =>
      _DashboardBatchesScreenState();
}

class _DashboardBatchesScreenState extends ConsumerState<DashboardBatchesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _searchCtrl.addListener(
        () => setState(() => _query = _searchCtrl.text.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<BatchTrackingModel> _filter(List<BatchTrackingModel> batches) {
    if (_query.isEmpty) return batches;
    return batches.where((b) {
      final label = b.batchLabel.toLowerCase();
      final name = (b.designName ?? '').toLowerCase();
      final num = (b.designNumber ?? '').toLowerCase();
      return label.contains(_query) ||
          name.contains(_query) ||
          num.contains(_query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final activeBatchesAsync = ref.watch(activeBatchesProvider);
    final completedBatchesAsync = ref.watch(completedBatchesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            pinned: true,
            floating: true,
            backgroundColor: AppColors.surface,
            elevation: 0,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            title: const Text(
              'Batches',
              style: AppTextStyles.pageTitle,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded,
                    color: AppColors.textSecondary, size: 20),
                onPressed: () {
                  ref.invalidate(activeBatchesProvider);
                  ref.invalidate(completedBatchesProvider);
                },
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(108),
              child: Container(
                color: AppColors.surface,
                child: Column(
                  children: [
                    // Search bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TextField(
                        controller: _searchCtrl,
                        style: AppTextStyles.bodyMedium,
                        decoration: InputDecoration(
                          hintText: 'Search batch, design...',
                          hintStyle: AppTextStyles.metadata,
                          prefixIcon: const Icon(Icons.search_rounded,
                              size: 18, color: AppColors.textHint),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded,
                                      size: 16, color: AppColors.textHint),
                                  onPressed: () => _searchCtrl.clear(),
                                )
                              : null,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          isDense: true,
                        ),
                      ),
                    ),
                    // Tabs
                    TabBar(
                      controller: _tabCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                      tabs: const [
                        Tab(text: 'Active'),
                        Tab(text: 'Completed'),
                      ],
                    ),
                    const SizedBox(height: 1),
                  ],
                ),
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            // ── Active ────────────────────────────────────────────────────
            activeBatchesAsync.when(
              data: (batches) {
                final filtered = _filter(batches);
                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    title: _query.isEmpty
                        ? 'No active batches'
                        : 'No results for "$_query"',
                    subtitle: _query.isEmpty
                        ? 'Give work to a karigar to start tracking.'
                        : null,
                    icon: Icons.inventory_2_outlined,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(activeBatchesProvider),
                  child: _BatchList(batches: filtered),
                );
              },
              loading: () => const ShimmerLoading(),
              error: (e, _) => Center(
                child: Text(formatNetworkError(e), style: AppTextStyles.metadata),
              ),
            ),

            // ── Completed ─────────────────────────────────────────────────
            completedBatchesAsync.when(
              data: (batches) {
                final filtered = _filter(batches);
                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    title: _query.isEmpty
                        ? 'No completed batches yet'
                        : 'No results for "$_query"',
                    icon: Icons.check_circle_outline_rounded,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(completedBatchesProvider),
                  child: _BatchList(batches: filtered),
                );
              },
              loading: () => const ShimmerLoading(),
              error: (e, _) => Center(
                child: Text(formatNetworkError(e), style: AppTextStyles.metadata),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Batch List ────────────────────────────────────────────────────────────────

class _BatchList extends StatelessWidget {
  final List<BatchTrackingModel> batches;
  const _BatchList({required this.batches});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: batches.length,
      itemBuilder: (context, index) => _BatchCard(batch: batches[index]),
    );
  }
}

// ── Batch Card ────────────────────────────────────────────────────────────────

class _BatchCard extends StatelessWidget {
  final BatchTrackingModel batch;
  const _BatchCard({required this.batch});

  @override
  Widget build(BuildContext context) {
    final stage = batch.currentStage;
    final stageColor = _stageColor(stage);
    final stageName = _stageName(stage);
    final weight = batch.currentWeight;
    final weightStr = weight != null
        ? '${weight.toStringAsFixed(2)}g'
        : '—';

    // Last movement date
    String lastUpdated = '—';
    final dates = <DateTime?>[
      batch.rawGivenDate,
      batch.rawReceiveDate,
      if (batch.polishEntries.isNotEmpty) batch.polishEntries.last.givenDate,
      if (batch.polishEntries.isNotEmpty) batch.polishEntries.last.receiveDate,
      if (batch.goldEntries.isNotEmpty) batch.goldEntries.last.givenDate,
      if (batch.goldEntries.isNotEmpty) batch.goldEntries.last.receiveDate,
      if (batch.menaEntries.isNotEmpty) batch.menaEntries.last.givenDate,
      if (batch.menaEntries.isNotEmpty) batch.menaEntries.last.receiveDate,
    ].whereType<DateTime>().toList();
    if (dates.isNotEmpty) {
      dates.sort((a, b) => b.compareTo(a));
      lastUpdated = DateFormat('d MMM').format(dates.first);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => context.push(
            '/dashboard/batch/${batch.masterBatchId}',
            extra: batch,
          ),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Stage color stripe
                Container(
                  width: 4,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _stageColor(batch.currentStage),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),

                // Batch ID + design name
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        batch.batchLabel,
                        style: AppTextStyles.cardTitle.copyWith(
                          color: AppColors.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (batch.designName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${batch.designNumber ?? ''} ${batch.designName!}'.trim(),
                          style: AppTextStyles.metadata,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (batch.totalScrap > 0 || batch.skippedStages.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (batch.totalScrap > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'Scrap: ${batch.totalScrap.toStringAsFixed(1)}g', 
                                  style: const TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ...batch.skippedStages.map((s) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Skipped: ${_stageName(s)}', 
                                style: const TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold),
                              ),
                            )),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      // Progress indicator
                      _ProgressBar(
                        currentStage: stage,
                        batch: batch,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Right column: stage badge + weight + time
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _StageBadge(label: stageName, color: stageColor),
                    const SizedBox(height: 6),
                    Text(
                      weightStr,
                      style: AppTextStyles.bodyMediumMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lastUpdated,
                      style: AppTextStyles.metadata,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _stageColor(TrackingStage stage) {
    switch (stage) {
      case TrackingStage.raw: return AppColors.stageRaw;
      case TrackingStage.polish: return AppColors.stagePolish;
      case TrackingStage.gold: return AppColors.stageGold;
      case TrackingStage.mena: return AppColors.stageMena;
      case TrackingStage.packaging: return AppColors.stagePackaging;
      case TrackingStage.inventory: return AppColors.success;
    }
  }

  String _stageName(TrackingStage stage) {
    switch (stage) {
      case TrackingStage.raw: return 'Raw';
      case TrackingStage.polish: return 'Polish';
      case TrackingStage.gold: return 'Gold';
      case TrackingStage.mena: return 'Mena';
      case TrackingStage.packaging: return 'Packaging';
      case TrackingStage.inventory: return '✓ Done';
    }
  }
}

// ── Stage Badge ───────────────────────────────────────────────────────────────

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

// ── Progress Bar ──────────────────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  final TrackingStage currentStage;
  final BatchTrackingModel batch;

  const _ProgressBar({required this.currentStage, required this.batch});

  @override
  Widget build(BuildContext context) {
    final stages = [
      TrackingStage.raw,
      TrackingStage.polish,
      TrackingStage.gold,
      TrackingStage.mena,
      TrackingStage.packaging,
    ];

    final skipped = batch.skippedStages;

    return Row(
      children: stages.asMap().entries.expand((entry) {
        final i = entry.key;
        final stage = entry.value;
        final isSkipped = skipped.contains(stage);

        Color dotColor;
        Widget dotWidget;

        if (isSkipped) {
          // Skipped stage: grey with an X symbol
          dotWidget = Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.border,
              border: Border.all(color: AppColors.textHint, width: 1),
            ),
            child: const Center(
              child: Text('×',
                  style: TextStyle(fontSize: 7, color: AppColors.textHint, height: 1)),
            ),
          );
          dotColor = AppColors.border;
        } else if (currentStage == TrackingStage.inventory ||
            currentStage.index > stage.index) {
          dotColor = AppColors.success;
          dotWidget = Container(
            width: 8,
            height: 8,
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: dotColor),
          );
        } else if (currentStage.index == stage.index) {
          dotColor = AppColors.warning;
          dotWidget = Container(
            width: 8,
            height: 8,
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: dotColor),
          );
        } else {
          dotColor = AppColors.border;
          dotWidget = Container(
            width: 8,
            height: 8,
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: dotColor),
          );
        }

        if (i == stages.length - 1) return [dotWidget];

        final nextStage = stages[i + 1];
        final nextSkipped = skipped.contains(nextStage);
        // Line is green if this stage is done AND next is not skipped OR if next is skipped but we've passed it
        final lineActive = !isSkipped &&
            (currentStage.index > stage.index ||
                currentStage == TrackingStage.inventory);
        final lineColor = lineActive
            ? (nextSkipped ? AppColors.textHint : AppColors.success)
            : AppColors.border;

        return [
          dotWidget,
          Expanded(
            child: Container(
              height: nextSkipped ? 1 : 2,
              decoration: nextSkipped
                  ? BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: AppColors.textHint,
                          width: 1,
                          style: BorderStyle.solid,
                        ),
                      ),
                    )
                  : BoxDecoration(color: lineColor),
              margin: const EdgeInsets.symmetric(horizontal: 2),
            ),
          ),
        ];
      }).toList(),
    );
  }
}
