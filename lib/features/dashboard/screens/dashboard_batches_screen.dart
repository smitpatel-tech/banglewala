import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../models/batch_tracking_model.dart';
import '../providers/tracking_providers.dart';

class DashboardBatchesScreen extends ConsumerStatefulWidget {
  const DashboardBatchesScreen({super.key});

  @override
  ConsumerState<DashboardBatchesScreen> createState() => _DashboardBatchesScreenState();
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
    _searchCtrl.addListener(() => setState(() => _query = _searchCtrl.text.trim().toLowerCase()));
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
      return label.contains(_query) || name.contains(_query) || num.contains(_query);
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
            title: const Text('Batches'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () {
                  ref.invalidate(activeBatchesProvider);
                  ref.invalidate(completedBatchesProvider);
                },
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(104),
              child: Column(
                children: [
                  // Search bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search by batch no. or design name...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () => _searchCtrl.clear(),
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: AppColors.surfaceVariant,
                      ),
                    ),
                  ),
                  // Tabs
                  TabBar(
                    controller: _tabCtrl,
                    labelColor: AppColors.primary,
                    unselectedLabelColor: AppColors.textSecondary,
                    indicatorColor: AppColors.primary,
                    indicatorWeight: 3,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    tabs: const [
                      Tab(text: 'Active'),
                      Tab(text: 'Completed'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            // ── Active Tab ─────────────────────────────────────────────────
            activeBatchesAsync.when(
              data: (batches) {
                final filtered = _filter(batches);
                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    title: _query.isEmpty
                        ? 'No active batches in the factory.'
                        : 'No batches match "$_query".',
                    icon: Icons.inventory_2_outlined,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(activeBatchesProvider),
                  child: _BatchList(batches: filtered),
                );
              },
              loading: () => const ShimmerLoading(),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),

            // ── Completed Tab ──────────────────────────────────────────────
            completedBatchesAsync.when(
              data: (batches) {
                final filtered = _filter(batches);
                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    title: _query.isEmpty
                        ? 'No completed batches yet.'
                        : 'No batches match "$_query".',
                    icon: Icons.check_circle_outline_rounded,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(completedBatchesProvider),
                  child: _BatchList(batches: filtered),
                );
              },
              loading: () => const ShimmerLoading(),
              error: (e, _) => Center(child: Text('Error: $e')),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      color: Colors.white,
      child: InkWell(
        onTap: () => context.push('/dashboard/batch/${batch.masterBatchId}', extra: batch),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header Row ────────────────────────────────────────────────
              Row(
                children: [
                  // Batch number chip
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      batch.batchLabel,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // Stage badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _stageColor(stage).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _stageName(stage),
                      style: AppTextStyles.labelSmall.copyWith(color: _stageColor(stage)),
                    ),
                  ),
                ],
              ),

              // ── Design Name ───────────────────────────────────────────────
              if (batch.designName != null) ...[
                const SizedBox(height: 6),
                Text(
                  batch.designName!,
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // ── Progress Bar ──────────────────────────────────────────────
              _ProgressBar(currentStage: stage, batch: batch),

              const SizedBox(height: 14),

              // ── Footer Row ────────────────────────────────────────────────
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 15, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      batch.currentWorkerName ?? '—',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    batch.currentWeight != null
                        ? '${batch.currentWeight!.toStringAsFixed(2)}g'
                        : '—',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textSecondary),
                ],
              ),
            ],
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
      case TrackingStage.packaging: return const Color(0xFF0891B2);
      case TrackingStage.inventory: return AppColors.success;
    }
  }

  String _stageName(TrackingStage stage) {
    switch (stage) {
      case TrackingStage.raw: return 'Raw Stage';
      case TrackingStage.polish: return 'Polish Stage';
      case TrackingStage.gold: return 'Gold Stage';
      case TrackingStage.mena: return 'Mena Stage';
      case TrackingStage.packaging: return 'Packaging';
      case TrackingStage.inventory: return '✓ Completed';
    }
  }
}

// ── Progress Bar Widget ───────────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  final TrackingStage currentStage;
  final BatchTrackingModel batch;

  const _ProgressBar({required this.currentStage, required this.batch});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _dot('Raw', TrackingStage.raw, currentStage),
        _line(currentStage.index > TrackingStage.raw.index),
        _dot('Polish', TrackingStage.polish, currentStage,
            splitCount: batch.polishEntries.length),
        _line(currentStage.index > TrackingStage.polish.index),
        _dot('Gold', TrackingStage.gold, currentStage,
            splitCount: batch.goldEntries.length),
        _line(currentStage.index > TrackingStage.gold.index),
        _dot('Mena', TrackingStage.mena, currentStage,
            splitCount: batch.menaEntries.length),
        _line(currentStage.index > TrackingStage.mena.index),
        _dot('Pkg', TrackingStage.packaging, currentStage),
      ],
    );
  }

  Widget _dot(String label, TrackingStage dotStage, TrackingStage currentStage,
      {int splitCount = 0}) {
    Color dotColor;

    if (currentStage == TrackingStage.inventory ||
        currentStage.index > dotStage.index) {
      dotColor = AppColors.success; // completed
    } else if (currentStage.index == dotStage.index) {
      dotColor = AppColors.warning; // ongoing
    } else {
      dotColor = AppColors.border; // pending
    }

    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            // Split indicator badge
            if (splitCount > 1)
              Positioned(
                top: -4,
                right: -6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$splitCount',
                    style: const TextStyle(fontSize: 7, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: dotColor == AppColors.border ? AppColors.textSecondary : AppColors.textPrimary,
            fontWeight: dotColor == AppColors.border ? FontWeight.normal : FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _line(bool active) => Expanded(
        child: Container(
          height: 2,
          color: active ? AppColors.success : AppColors.border,
          margin: const EdgeInsets.only(bottom: 14),
        ),
      );
}
