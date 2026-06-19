import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../packaging/models/batch_packaging_entry_model.dart';
import '../models/batch_tracking_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BatchTimelineScreen
// ─────────────────────────────────────────────────────────────────────────────

class BatchTimelineScreen extends StatelessWidget {
  final BatchTrackingModel batch;

  const BatchTimelineScreen({super.key, required this.batch});

  @override
  Widget build(BuildContext context) {
    final isSplit = batch.polishEntries.length > 1 ||
        batch.goldEntries.length > 1 ||
        batch.menaEntries.length > 1;
    final skipped = batch.skippedStages;
    final hasSkips = skipped.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              batch.batchLabel,
              style: AppTextStyles.pageTitle.copyWith(fontSize: 20),
            ),
            if (batch.designName != null)
              Text(
                batch.designName!,
                style: AppTextStyles.metadata,
              ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary card
            _SummaryCard(batch: batch),
            const SizedBox(height: 24),

            // Journey header
            Row(
              children: [
                const Icon(Icons.route_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 6),
                Text('Batch Journey',
                    style: AppTextStyles.titleMedium
                        .copyWith(fontWeight: FontWeight.w800)),
                if (isSplit) ...[
                  const SizedBox(width: 8),
                  _chip('Split Batch', AppColors.warning),
                ],
                if (hasSkips) ...[
                  const SizedBox(width: 8),
                  _chip('Skipped Stages', AppColors.textSecondary),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // ── Raw Stage – always full width ─────────────────────────────
            _StageRow(
              stageName: 'Raw Bangles',
              stageIcon: Icons.lens_blur_rounded,
              stageColor: AppColors.stageRaw,
              entries: [
                StageEntry(
                  id: batch.masterBatchId,
                  workerName: batch.rawWorkerName,
                  status: batch.rawStatus ?? 'active',
                  weightGiven: batch.rawWeightGiven,
                  weightReceived: batch.rawWeightReceived,
                  givenDate: batch.rawGivenDate,
                  receiveDate: batch.rawReceiveDate,
                ),
              ],
            ),

            // ── Polish Stage ──────────────────────────────────────────────
            if (batch.polishEntries.isEmpty)
              _PendingRow(label: 'Polish', color: AppColors.stagePolish)
            else
              _StageRow(
                stageName: 'Polish',
                stageIcon: Icons.auto_awesome_rounded,
                stageColor: AppColors.stagePolish,
                entries: batch.polishEntries,
              ),

            // ── Gold Stage ────────────────────────────────────────────────
            if (skipped.contains(TrackingStage.gold))
              _SkippedRow(label: 'Gold', color: AppColors.stageGold)
            else if (batch.goldEntries.isEmpty)
              _PendingRow(label: 'Gold', color: AppColors.stageGold)
            else
              _StageRow(
                stageName: 'Gold',
                stageIcon: Icons.workspace_premium_rounded,
                stageColor: AppColors.stageGold,
                entries: batch.goldEntries,
              ),

            // ── Mena Stage ────────────────────────────────────────────────
            if (skipped.contains(TrackingStage.mena))
              _SkippedRow(label: 'Mena', color: AppColors.stageMena)
            else if (batch.menaEntries.isEmpty)
              _PendingRow(label: 'Mena', color: AppColors.stageMena)
            else
              _StageRow(
                stageName: 'Mena',
                stageIcon: Icons.format_paint_rounded,
                stageColor: AppColors.stageMena,
                entries: batch.menaEntries,
              ),

            // ── Packaging Stage ───────────────────────────────────────────
            if (skipped.contains(TrackingStage.packaging))
              _SkippedRow(label: 'Packaging', color: const Color(0xFF0891B2))
            else if (batch.packagingEntries.isEmpty)
              _PendingRow(label: 'Packaging', color: const Color(0xFF0891B2))
            else
              _StageRow(
                stageName: 'Packaging',
                stageIcon: Icons.inventory_2_rounded,
                stageColor: const Color(0xFF0891B2),
                entries: batch.packagingEntries,
                packagingData: batch.allPackagingEntries,
              ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, color: color, fontWeight: FontWeight.bold)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _StageRow — connector + header + horizontal entry cards
// ─────────────────────────────────────────────────────────────────────────────

class _StageRow extends StatelessWidget {
  final String stageName;
  final IconData stageIcon;
  final Color stageColor;
  final List<StageEntry> entries;
  final List<BatchPackagingEntryModel>? packagingData;

  const _StageRow({
    required this.stageName,
    required this.stageIcon,
    required this.stageColor,
    required this.entries,
    this.packagingData,
  });

  bool get isSplit => entries.length > 1;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Down connector ────────────────────────────────────────────────
        _VertConnector(color: stageColor),

        // ── Stage header ──────────────────────────────────────────────────
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration:
                  BoxDecoration(color: stageColor, shape: BoxShape.circle),
              child: Icon(stageIcon, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            Text(stageName,
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.w700)),
            if (isSplit) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: stageColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${entries.length}×',
                    style: TextStyle(
                        fontSize: 11,
                        color: stageColor,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),

        const SizedBox(height: 8),

        // ── Cards ─────────────────────────────────────────────────────────
        if (!isSplit)
          // Single entry — full width
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _EntryCard(
              entry: entries.first,
              color: stageColor,
              stageName: stageName,
              packagingData: packagingData,
            ),
          )
        else
          // Multiple entries — horizontal split, each with its own line
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: _SplitBranchRow(
              entries: entries,
              color: stageColor,
              stageName: stageName,
              packagingData: packagingData,
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _SplitBranchRow — horizontal split with branching lines
// ─────────────────────────────────────────────────────────────────────────────

class _SplitBranchRow extends StatelessWidget {
  final List<StageEntry> entries;
  final Color color;
  final String stageName;
  final List<BatchPackagingEntryModel>? packagingData;

  const _SplitBranchRow({
    required this.entries,
    required this.color,
    required this.stageName,
    this.packagingData,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.length > 2) {
      // If 3 or more branches, stack vertically so they remain fully visible
      // without needing horizontal scroll, which is better for mobile UX.
      return Padding(
        padding: const EdgeInsets.only(left: 16, top: 8),
        child: Column(
          children: entries.asMap().entries.map((e) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _EntryCard(
                entry: e.value,
                color: color,
                branchIndex: e.key + 1,
                stageName: stageName,
                packagingData: packagingData,
              ),
            );
          }).toList(),
        ),
      );
    }

    // If exactly 2 branches, keep the nice horizontal T-branch design
    return Column(
      children: [
        // Horizontal branching line
        CustomPaint(
          size: const Size(double.infinity, 20),
          painter: _BranchLinePainter(
            branchCount: entries.length,
            color: color,
          ),
        ),
        // Side-by-side cards with individual downward connectors
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(entries.length, (i) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: i == 0 ? 0 : 4,
                  right: i == entries.length - 1 ? 0 : 4,
                ),
                child: _EntryCard(
                  entry: entries[i],
                  color: color,
                  branchIndex: i + 1,
                  stageName: stageName,
                  packagingData: packagingData,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _EntryCard — expandable card for a single stage entry
// ─────────────────────────────────────────────────────────────────────────────

class _EntryCard extends StatefulWidget {
  final StageEntry entry;
  final Color color;
  final int? branchIndex;
  final String? stageName;
  final List<BatchPackagingEntryModel>? packagingData;

  const _EntryCard({
    required this.entry,
    required this.color,
    this.branchIndex,
    this.stageName,
    this.packagingData,
  });

  @override
  State<_EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<_EntryCard>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _ctrl;
  late final Animation<double> _arrow;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250));
    _arrow = Tween<double>(begin: 0, end: 0.5).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _ctrl.forward() : _ctrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final color = widget.color;
    final isCompleted = e.isCompleted;

    return GestureDetector(
      onTap: _toggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _expanded ? color : AppColors.border,
            width: _expanded ? 1.5 : 1,
          ),
          boxShadow: _expanded
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ]
              : [],
        ),
        child: Column(
          children: [
            // ── Header (always visible) ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  if (widget.branchIndex != null) ...[
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          shape: BoxShape.circle),
                      child: Center(
                        child: Text('${widget.branchIndex}',
                            style: TextStyle(
                                fontSize: 11,
                                color: color,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      e.workerName ?? 'Factory Staff',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Status dot
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCompleted ? AppColors.success : AppColors.warning,
                    ),
                  ),
                  const SizedBox(width: 4),
                  RotationTransition(
                    turns: _arrow,
                    child: Icon(Icons.keyboard_arrow_down_rounded,
                        size: 20, color: color),
                  ),
                ],
              ),
            ),

            // ── Preview section (always visible) ──────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 12, bottom: 10),
              child: Row(
                children: [
                  if (widget.stageName == 'Packaging')
                    Builder(builder: (context) {
                      // Sum total packaged from this worker's entries
                      final workerPacks = widget.packagingData
                              ?.where((p) => p.workerId == e.workerId)
                              .toList() ??
                          [];
                      final totalPacked = workerPacks.fold(
                          0.0, (sum, p) => sum + p.totalJodisPackaged);
                      
                      if (workerPacks.isEmpty) {
                        return _miniChip('Pending', color);
                      }
                      
                      return Row(
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, size: 12, color: AppColors.success),
                          const SizedBox(width: 4),
                          _miniChip('${totalPacked.toStringAsFixed(0)} Jodi Packed', AppColors.success),
                        ],
                      );
                    })
                  else ...[
                    _miniChip(
                        '${e.weightGiven?.toStringAsFixed(1) ?? '—'}g', color),
                    if (isCompleted && e.weightReceived != null) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded,
                          size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      _miniChip(
                          '${e.weightReceived!.toStringAsFixed(1)}g',
                          AppColors.success),
                    ],
                  ],
                ],
              ),
            ),

            // ── Expandable detail ─────────────────────────────────────────
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: _DetailPanel(
                entry: e,
                color: color,
                stageName: widget.stageName,
                packagingData: widget.packagingData,
              ),
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 250),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, color: color, fontWeight: FontWeight.w700)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _DetailPanel — expanded content inside an entry card
// ─────────────────────────────────────────────────────────────────────────────

class _DetailPanel extends StatelessWidget {
  final StageEntry entry;
  final Color color;
  final String? stageName;
  final List<BatchPackagingEntryModel>? packagingData;

  const _DetailPanel({
    required this.entry,
    required this.color,
    this.stageName,
    this.packagingData,
  });

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final isCompleted = e.isCompleted;
    
    final rej = e.rejectionWeightGrams ?? 0.0;
    final unaccountedLoss = (e.weightGiven != null && e.weightReceived != null)
        ? e.weightGiven! - e.weightReceived! - rej
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: color.withValues(alpha: 0.2), height: 1),
          const SizedBox(height: 10),

          if (stageName == 'Packaging')
            _buildPackagingDetails(e)
          else ...[
            _row('Given', e.weightGiven, e.givenDate, color),

          if (isCompleted && e.weightReceived != null) ...[
            const SizedBox(height: 8),
            _row('Received', e.weightReceived, e.receiveDate, AppColors.success),
          ] else if (!isCompleted) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.hourglass_top_rounded,
                    size: 13, color: AppColors.warning),
                const SizedBox(width: 4),
                Text('Work in progress',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ],

          if (rej > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.delete_outline, size: 14, color: Colors.red),
                  const SizedBox(width: 4),
                  Text(
                    'Scrap / Rejection: ${rej.toStringAsFixed(2)}g',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.red),
                  ),
                ],
              ),
            ),
          ],

          if (unaccountedLoss != null && unaccountedLoss.abs() > 0.001) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: unaccountedLoss > 0
                    ? AppColors.error.withValues(alpha: 0.08)
                    : AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    unaccountedLoss > 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                    size: 14,
                    color: unaccountedLoss > 0 ? AppColors.error : AppColors.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${unaccountedLoss > 0 ? 'Unaccounted Loss' : 'Gain'}: ${unaccountedLoss > 0 ? '-' : '+'}${unaccountedLoss.abs().toStringAsFixed(2)}g',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color:
                            unaccountedLoss > 0 ? AppColors.error : AppColors.success),
                  ),
                ],
              ),
            ),
          ],
          ], // This closes the else ...[ from line 577
        ],
      ),
    );
  }

  Widget _buildPackagingDetails(StageEntry e) {
    final workerPacks = packagingData
            ?.where((p) => p.workerId == e.workerId)
            .toList() ??
        [];

    if (workerPacks.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.hourglass_top_rounded,
              size: 13, color: AppColors.warning),
          const SizedBox(width: 4),
          Text('Work in progress',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: workerPacks.map((pack) {
        final rej = pack.totalJodisRejected;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      pack.packagingTypeName ?? 'Packaging Box',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary),
                    ),
                    Text(
                      DateFormat('d MMM, h:mm a').format(pack.packagingDate),
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Packed',
                              style: TextStyle(
                                  fontSize: 10, color: AppColors.textSecondary)),
                          Text(
                            '${pack.totalJodisPackaged.toStringAsFixed(0)} Jodi',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.success),
                          ),
                        ],
                      ),
                    ),
                    if (rej > 0)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Rejected',
                                style: TextStyle(
                                    fontSize: 10, color: AppColors.textSecondary)),
                            Text(
                              '${rej.toStringAsFixed(0)} Jodi',
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.error),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _row(String label, double? weight, DateTime? date, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary)),
        ),
        Text(
          weight != null ? '${weight.toStringAsFixed(2)}g' : '—',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.bold, color: color),
        ),
        const Spacer(),
        if (date != null)
          Text(
            DateFormat('d MMM, h:mm a').format(date),
            style: const TextStyle(
                fontSize: 10, color: AppColors.textSecondary),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _PendingRow — greyed-out "not started" stage
// ─────────────────────────────────────────────────────────────────────────────

class _PendingRow extends StatelessWidget {
  final String label;
  final Color color;

  const _PendingRow({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _VertConnector(color: AppColors.border),
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border, width: 2),
                color: Colors.white,
              ),
              child: const Icon(Icons.hourglass_empty_rounded,
                  size: 14, color: AppColors.border),
            ),
            const SizedBox(width: 8),
            Text(
              '$label — Pending',
              style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _SkippedRow — visually distinct "skipped" stage row
// ─────────────────────────────────────────────────────────────────────────────

class _SkippedRow extends StatelessWidget {
  final String label;
  final Color color;

  const _SkippedRow({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Dashed vertical connector
        Padding(
          padding: const EdgeInsets.only(left: 15),
          child: SizedBox(
            width: 2,
            height: 20,
            child: CustomPaint(
              painter: _DashedLinePainter(color: AppColors.textHint),
            ),
          ),
        ),
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.textHint, width: 1.5),
                color: AppColors.background,
              ),
              child: const Icon(Icons.not_interested_rounded,
                  size: 14, color: AppColors.textHint),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textHint,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.lineThrough,
                  decorationColor: AppColors.textHint),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.textHint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text('Skipped',
                  style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textHint,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _DashedLinePainter — dashed vertical line for skipped stage connector
// ─────────────────────────────────────────────────────────────────────────────

class _DashedLinePainter extends CustomPainter {
  final Color color;
  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const dashHeight = 4.0;
    const gap = 3.0;
    double y = 0;
    while (y < size.height) {
      canvas.drawLine(Offset(size.width / 2, y),
          Offset(size.width / 2, (y + dashHeight).clamp(0, size.height)), paint);
      y += dashHeight + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) => old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// _VertConnector — thin vertical line between stages
// ─────────────────────────────────────────────────────────────────────────────

class _VertConnector extends StatelessWidget {
  final Color color;
  const _VertConnector({required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 9),
      child: SizedBox(
        width: 14,
        height: 24,
        child: CustomPaint(
          painter: _ArrowConnectorPainter(color: color),
        ),
      ),
    );
  }
}

class _ArrowConnectorPainter extends CustomPainter {
  final Color color;
  const _ArrowConnectorPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.width / 2;
    
    // Draw vertical line
    canvas.drawLine(
      Offset(cx, 0),
      Offset(cx, size.height),
      paint,
    );

    // Draw arrowhead at the bottom
    final arrowSize = 5.0;
    final path = Path()
      ..moveTo(cx - arrowSize, size.height - arrowSize)
      ..lineTo(cx, size.height)
      ..lineTo(cx + arrowSize, size.height - arrowSize);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ArrowConnectorPainter old) => old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// _BranchLinePainter — draws horizontal T-branching lines
// ─────────────────────────────────────────────────────────────────────────────

class _BranchLinePainter extends CustomPainter {
  final int branchCount;
  final Color color;

  const _BranchLinePainter({required this.branchCount, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final cx = size.width / 2;
    final slotW = size.width / branchCount;

    // Vertical drop from top center
    canvas.drawLine(
      Offset(cx, 0),
      Offset(cx, size.height / 2),
      paint,
    );

    // Horizontal bar connecting all branch tops
    final firstCx = slotW / 2;
    final lastCx = slotW * (branchCount - 1) + slotW / 2;

    canvas.drawLine(
      Offset(firstCx, size.height / 2),
      Offset(lastCx, size.height / 2),
      paint,
    );

    // Vertical drops to each branch
    for (int i = 0; i < branchCount; i++) {
      final x = slotW * i + slotW / 2;
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BranchLinePainter old) =>
      old.branchCount != branchCount || old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// _SummaryCard — top summary panel
// ─────────────────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final BatchTrackingModel batch;
  const _SummaryCard({required this.batch});

  @override
  Widget build(BuildContext context) {
    final stage = batch.currentStage;
    final stageColor = _stageColor(stage);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Left color stripe
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: stageColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 16),
          _statCol('Current Stage', _stageName(stage), stageColor),
          Container(
              width: 1, height: 40, color: AppColors.border),
          _statCol(
            'Weight',
            batch.currentWeight != null
                ? '${batch.currentWeight!.toStringAsFixed(2)}g'
                : '—',
            AppColors.textPrimary,
          ),
          Container(
              width: 1, height: 40, color: AppColors.border),
          _statCol(
              'Splits',
              '${batch.polishEntries.isEmpty ? 1 : batch.polishEntries.length}×',
              AppColors.primary),
        ],
      ),
    );
  }

  Widget _statCol(String label, String value, Color valueColor) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: AppColors.textSecondary),
              textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: valueColor),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Color _stageColor(TrackingStage s) {
    switch (s) {
      case TrackingStage.raw: return AppColors.stageRaw;
      case TrackingStage.polish: return AppColors.stagePolish;
      case TrackingStage.gold: return AppColors.stageGold;
      case TrackingStage.mena: return AppColors.stageMena;
      case TrackingStage.packaging: return const Color(0xFF0891B2);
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
      case TrackingStage.inventory: return '✓ Done';
    }
  }
}
