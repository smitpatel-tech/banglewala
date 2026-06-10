import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/sales_providers.dart';

class SalesDashboardScreen extends ConsumerStatefulWidget {
  const SalesDashboardScreen({super.key});

  @override
  ConsumerState<SalesDashboardScreen> createState() =>
      _SalesDashboardScreenState();
}

class _SalesDashboardScreenState
    extends ConsumerState<SalesDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(salesSummaryProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text('Sales', style: AppTextStyles.pageTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.textSecondary, size: 20),
            onPressed: () => ref.invalidate(salesSummaryProvider),
            tooltip: 'Refresh',
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: TabBar(
              controller: _tabCtrl,
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'Top Designs'),
              ],
            ),
          ),
        ),
      ),
      body: salesAsync.when(
        loading: () => const _SalesLoadingSkeleton(),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.error, size: 40),
              const SizedBox(height: 12),
              Text('Could not load sales data',
                  style: AppTextStyles.sectionTitle),
              const SizedBox(height: 6),
              Text(e.toString(),
                  style: AppTextStyles.metadata,
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => ref.invalidate(salesSummaryProvider),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (summary) => TabBarView(
          controller: _tabCtrl,
          children: [
            _OverviewTab(summary: summary),
            _TopDesignsTab(designs: summary.topDesigns),
          ],
        ),
      ),
    );
  }
}

// ── Overview tab ──────────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  final SalesSummary summary;
  const _OverviewTab({required this.summary});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // KPI row
        _SalesKpiRow(summary: summary),
        const SizedBox(height: 20),

        // Monthly revenue bar chart
        _SectionHeader(title: 'Monthly Revenue', subtitle: 'Last 6 months'),
        const SizedBox(height: 12),
        _MonthlyRevenueChart(months: summary.monthlyRevenue),
        const SizedBox(height: 20),

        // Volume vs target line chart
        _SectionHeader(title: 'Jodis Sold', subtitle: 'Pairs dispatched per month'),
        const SizedBox(height: 12),
        _JodiVolumeChart(months: summary.monthlyRevenue),
        const SizedBox(height: 20),

        // Stage breakdown
        _SectionHeader(title: 'Revenue by Design', subtitle: 'Contribution breakdown'),
        const SizedBox(height: 12),
        _DesignPieChart(designs: summary.topDesigns),
      ],
    );
  }
}

// ── KPI Row ───────────────────────────────────────────────────────────────────

class _SalesKpiRow extends StatelessWidget {
  final SalesSummary summary;
  const _SalesKpiRow({required this.summary});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##,##0');
    final thisMon = summary.monthlyRevenue.isNotEmpty
        ? summary.monthlyRevenue.last
        : null;

    return Row(
      children: [
        Expanded(
          child: _SalesKpiCard(
            label: 'This Month',
            value: thisMon != null
                ? '₹${fmt.format(thisMon.revenue)}'
                : '—',
            sub: thisMon != null ? '${thisMon.jodis} jodis' : '',
            color: AppColors.primary,
            icon: Icons.currency_rupee_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SalesKpiCard(
            label: 'Total Revenue',
            value: '₹${fmt.format(summary.totalRevenue)}',
            sub: '${summary.totalJodis} jodis total',
            color: AppColors.success,
            icon: Icons.trending_up_rounded,
          ),
        ),
      ],
    );
  }
}

class _SalesKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;
  final IconData icon;

  const _SalesKpiCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
              const Spacer(),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: AppTextStyles.metricMedium.copyWith(color: color),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.labelLarge),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(sub, style: AppTextStyles.metadata),
          ],
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(title, style: AppTextStyles.sectionTitle),
        if (subtitle != null) ...[
          const SizedBox(width: 8),
          Text(subtitle!, style: AppTextStyles.metadata),
        ],
      ],
    );
  }
}

// ── Monthly Revenue Bar Chart ─────────────────────────────────────────────────

class _MonthlyRevenueChart extends StatefulWidget {
  final List<MonthlySales> months;
  const _MonthlyRevenueChart({required this.months});

  @override
  State<_MonthlyRevenueChart> createState() => _MonthlyRevenueChartState();
}

class _MonthlyRevenueChartState extends State<_MonthlyRevenueChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final maxY = widget.months.isEmpty
        ? 100000.0
        : widget.months.map((m) => m.revenue).reduce((a, b) => a > b ? a : b) *
            1.2;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          barTouchData: BarTouchData(
            touchCallback: (event, response) {
              setState(() {
                _touchedIndex =
                    response?.spot?.touchedBarGroupIndex ?? -1;
              });
            },
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryDark,
              tooltipRoundedRadius: 8,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final m = widget.months[groupIndex];
                return BarTooltipItem(
                  '${m.month}\n₹${NumberFormat('#,##,##0').format(m.revenue)}\n${m.jodis} jodis',
                  AppTextStyles.badge.copyWith(
                      color: Colors.white, height: 1.6),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                interval: maxY / 4,
                getTitlesWidget: (value, meta) => Text(
                  '₹${NumberFormat.compact().format(value)}',
                  style: AppTextStyles.metadata.copyWith(fontSize: 10),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= widget.months.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      widget.months[idx].month.substring(0, 3),
                      style: AppTextStyles.metadata.copyWith(fontSize: 10),
                    ),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 4,
            getDrawingHorizontalLine: (_) => const FlLine(
              color: AppColors.divider,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(widget.months.length, (i) {
            final isTouched = i == _touchedIndex;
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: widget.months[i].revenue.toDouble(),
                  color: isTouched
                      ? AppColors.primary
                      : AppColors.primaryLight,
                  width: 22,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

// ── Jodi Volume Line Chart ────────────────────────────────────────────────────

class _JodiVolumeChart extends StatelessWidget {
  final List<MonthlySales> months;
  const _JodiVolumeChart({required this.months});

  @override
  Widget build(BuildContext context) {
    if (months.isEmpty) return const SizedBox.shrink();

    final maxY = months
            .map((m) => m.jodis.toDouble())
            .reduce((a, b) => a > b ? a : b) *
        1.3;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      height: 180,
      child: LineChart(
        LineChartData(
          maxY: maxY,
          minY: 0,
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryDark,
              tooltipRoundedRadius: 8,
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem(
                        '${months[s.x.toInt()].month}: ${s.y.toInt()} jodis',
                        AppTextStyles.badge
                            .copyWith(color: Colors.white),
                      ))
                  .toList(),
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: maxY / 4,
                getTitlesWidget: (v, m) => Text(
                  v.toInt().toString(),
                  style: AppTextStyles.metadata.copyWith(fontSize: 10),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= months.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      months[idx].month.substring(0, 3),
                      style: AppTextStyles.metadata.copyWith(fontSize: 10),
                    ),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 4,
            getDrawingHorizontalLine: (_) => const FlLine(
              color: AppColors.divider,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                months.length,
                (i) => FlSpot(i.toDouble(), months[i].jodis.toDouble()),
              ),
              isCurved: true,
              curveSmoothness: 0.35,
              color: AppColors.secondary,
              barWidth: 2.5,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) =>
                    FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.surface,
                  strokeColor: AppColors.secondary,
                  strokeWidth: 2,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.secondary.withValues(alpha: 0.18),
                    AppColors.secondary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Design Pie / Donut Chart ──────────────────────────────────────────────────

class _DesignPieChart extends StatefulWidget {
  final List<DesignSales> designs;
  const _DesignPieChart({required this.designs});

  @override
  State<_DesignPieChart> createState() => _DesignPieChartState();
}

class _DesignPieChartState extends State<_DesignPieChart> {
  int _touched = -1;

  static const _palette = [
    AppColors.primary,
    AppColors.secondary,
    AppColors.stagePolish,
    AppColors.stageMena,
    AppColors.stagePackaging,
    AppColors.stageRaw,
  ];

  @override
  Widget build(BuildContext context) {
    if (widget.designs.isEmpty) {
      return const SizedBox.shrink();
    }
    final total = widget.designs
        .fold<double>(0, (s, d) => s + d.revenue);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Donut
          SizedBox(
            width: 140,
            height: 140,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 38,
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    setState(() {
                      _touched =
                          response?.touchedSection?.touchedSectionIndex ?? -1;
                    });
                  },
                ),
                sections: List.generate(
                  widget.designs.length > 6 ? 6 : widget.designs.length,
                  (i) {
                    final d = widget.designs[i];
                    final pct = total > 0 ? d.revenue / total * 100 : 0.0;
                    final isTouched = i == _touched;
                    return PieChartSectionData(
                      value: d.revenue.toDouble(),
                      color: _palette[i % _palette.length],
                      radius: isTouched ? 44 : 36,
                      title: isTouched
                          ? '${pct.toStringAsFixed(0)}%'
                          : '',
                      titleStyle: AppTextStyles.badge.copyWith(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Legend
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(
                widget.designs.length > 6 ? 6 : widget.designs.length,
                (i) {
                  final d = widget.designs[i];
                  final pct = total > 0
                      ? (d.revenue / total * 100).toStringAsFixed(1)
                      : '0';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: _palette[i % _palette.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            d.designName,
                            style: AppTextStyles.metadata.copyWith(
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$pct%',
                          style: AppTextStyles.metadata.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Top Designs Tab ───────────────────────────────────────────────────────────

class _TopDesignsTab extends StatelessWidget {
  final List<DesignSales> designs;
  const _TopDesignsTab({required this.designs});

  @override
  Widget build(BuildContext context) {
    if (designs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No design sales data yet.',
            style: AppTextStyles.metadata,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final maxRevenue = designs.first.revenue.toDouble();
    final fmt = NumberFormat('#,##,##0');

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: designs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final d = designs[i];
        final pct = maxRevenue > 0 ? d.revenue / maxRevenue : 0.0;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Rank badge
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: i < 3
                          ? AppColors.secondary.withValues(alpha: 0.15)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        '#${i + 1}',
                        style: AppTextStyles.badge.copyWith(
                          color: i < 3
                              ? AppColors.secondary
                              : AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      d.designName,
                      style: AppTextStyles.cardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '₹${fmt.format(d.revenue)}',
                    style: AppTextStyles.bodyMediumMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Revenue bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    i < 3 ? AppColors.primary : AppColors.primaryLight,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('${d.jodis} jodis sold',
                      style: AppTextStyles.metadata),
                  const Spacer(),
                  if (d.avgRate != null)
                    Text(
                      'Avg ₹${fmt.format(d.avgRate!)} /jodi',
                      style: AppTextStyles.metadata,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Loading skeleton ──────────────────────────────────────────────────────────

class _SalesLoadingSkeleton extends StatelessWidget {
  const _SalesLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: _SkeletonBox(height: 100, radius: 12)),
            const SizedBox(width: 12),
            Expanded(child: _SkeletonBox(height: 100, radius: 12)),
          ],
        ),
        const SizedBox(height: 20),
        _SkeletonBox(height: 220, radius: 12),
        const SizedBox(height: 20),
        _SkeletonBox(height: 180, radius: 12),
        const SizedBox(height: 20),
        _SkeletonBox(height: 160, radius: 12),
      ],
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double height;
  final double radius;
  const _SkeletonBox({required this.height, required this.radius});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
