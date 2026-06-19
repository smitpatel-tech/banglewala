import 'dart:math' show pow, log, ln10;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/error_formatter.dart';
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
    final activeFilter = ref.watch(salesFilterProvider);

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
          preferredSize: const Size.fromHeight(96),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Filter chip bar ──────────────────────────────────────
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: SalesFilter.values.map((f) {
                      final selected = f == activeFilter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () {
                            ref
                                .read(salesFilterProvider.notifier)
                                .setFilter(f);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              f.label,
                              style: AppTextStyles.badge.copyWith(
                                color: selected
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                // ── Tab bar ──────────────────────────────────────────────
                TabBar(
                  controller: _tabCtrl,
                  tabs: const [
                    Tab(text: 'Overview'),
                    Tab(text: 'Top Designs'),
                  ],
                ),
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
              Text(formatNetworkError(e),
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

// ── Overview tab ───────────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  final SalesSummary summary;
  const _OverviewTab({required this.summary});

  @override
  Widget build(BuildContext context) {
    final hasData = summary.totalRevenue > 0 || summary.totalJodis > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // Filter label context
        _FilterBanner(filter: summary.filter),
        const SizedBox(height: 12),

        // KPI row
        _SalesKpiRow(summary: summary),
        const SizedBox(height: 20),

        // Monthly revenue bar chart
        _SectionHeader(title: 'Monthly Revenue', subtitle: 'Last 6 months'),
        const SizedBox(height: 12),
        _MonthlyRevenueChart(months: summary.monthlyRevenue),
        const SizedBox(height: 20),

        // Jodi volume line chart
        _SectionHeader(
            title: 'Jodis Sold',
            subtitle: 'Pairs dispatched per month'),
        const SizedBox(height: 12),
        _JodiVolumeChart(months: summary.monthlyRevenue),
        const SizedBox(height: 20),

        // Design donut chart — only when there's data in the filter period
        if (hasData && summary.topDesigns.isNotEmpty) ...[
          _SectionHeader(
              title: 'Revenue by Design',
              subtitle: 'Contribution breakdown'),
          const SizedBox(height: 12),
          _DesignPieChart(designs: summary.topDesigns),
        ] else if (!hasData) ...[
          _EmptyState(filter: summary.filter),
        ],
      ],
    );
  }
}

// ── Filter banner ──────────────────────────────────────────────────────────────

class _FilterBanner extends StatelessWidget {
  final SalesFilter filter;
  const _FilterBanner({required this.filter});

  String get _description {
    switch (filter) {
      case SalesFilter.last10Days:
        return 'Showing KPIs & top designs for the last 10 days. The charts always display the last 6 months for trend context.';
      case SalesFilter.monthly:
        return 'Showing KPIs & top designs for this calendar month.';
      case SalesFilter.yearly:
        return 'Showing KPIs & top designs for this calendar year.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded,
              color: AppColors.primary, size: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _description,
              style: AppTextStyles.metadata
                  .copyWith(color: AppColors.primaryDark),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final SalesFilter filter;
  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined,
              color: AppColors.textHint, size: 48),
          const SizedBox(height: 12),
          Text(
            'No sales for ${filter.label.toLowerCase()}',
            style: AppTextStyles.sectionTitle
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'Create invoices in the Billing section to see data here.',
            style: AppTextStyles.metadata,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── KPI Row ────────────────────────────────────────────────────────────────────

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
            label: summary.filter.label,
            value: '₹${fmt.format(summary.totalRevenue)}',
            sub: '${summary.totalJodis} jodis',
            color: AppColors.primary,
            icon: Icons.currency_rupee_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SalesKpiCard(
            label: 'This Month',
            value: thisMon != null
                ? '₹${fmt.format(thisMon.revenue)}'
                : '—',
            sub: thisMon != null ? '${thisMon.jodis} jodis' : '',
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

// ── Section header ─────────────────────────────────────────────────────────────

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

// ── Monthly Revenue Bar Chart ──────────────────────────────────────────────────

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
    final hasValues =
        widget.months.any((m) => m.revenue > 0);
    final maxY = !hasValues
        ? 100000.0
        : widget.months
                .map((m) => m.revenue)
                .reduce((a, b) => a > b ? a : b) *
            1.2;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      height: 220,
      child: !hasValues
          ? _ChartEmptyOverlay(
              message: 'No invoices in the last 6 months',
              icon: Icons.bar_chart_rounded,
            )
          : BarChart(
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
                        '${m.month} ${m.year}\n₹${NumberFormat('#,##,##0').format(m.revenue)}\n${m.jodis} jodis',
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
                      reservedSize: 52,
                      interval: maxY / 4,
                      getTitlesWidget: (value, meta) => Text(
                        '₹${NumberFormat.compact().format(value)}',
                        style: AppTextStyles.metadata
                            .copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= widget.months.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            widget.months[idx].month.substring(0, 3),
                            style: AppTextStyles.metadata
                                .copyWith(fontSize: 10),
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

// ── Jodi Volume Line Chart ─────────────────────────────────────────────────────

class _JodiVolumeChart extends StatelessWidget {
  final List<MonthlySales> months;
  const _JodiVolumeChart({required this.months});

  @override
  Widget build(BuildContext context) {
    final hasValues = months.any((m) => m.jodis > 0);

    final rawMax = !hasValues
        ? 100.0
        : months
                .map((m) => m.jodis.toDouble())
                .reduce((a, b) => a > b ? a : b) *
            1.3;

    // Round up to the nearest "nice" step so axis labels are clean integers.
    // E.g. rawMax=412 → step=100 → maxY=500 with labels 0,100,200,300,400,500
    final double step = _niceStep(rawMax / 4);
    final double maxY = (rawMax / step).ceil() * step;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      height: 180,
      child: !hasValues
          ? _ChartEmptyOverlay(
              message: 'No jodis sold in the last 6 months',
              icon: Icons.show_chart_rounded,
            )
          : LineChart(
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
                      reservedSize: 40,
                      interval: step,
                      getTitlesWidget: (v, m) {
                        // Only show labels at exact step multiples to avoid
                        // fl_chart inserting intermediate fractional ticks.
                        if (v == 0 || v % step != 0) return const SizedBox.shrink();
                        return Text(
                          v.toInt().toString(),
                          style: AppTextStyles.metadata.copyWith(fontSize: 10),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      interval: 1, // must be explicit to avoid duplicate labels
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (value != idx.toDouble()) return const SizedBox.shrink();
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
                  horizontalInterval: step,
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
                    preventCurveOverShooting: true, // stops line dipping below actual data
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

// ── Design Pie / Donut Chart ───────────────────────────────────────────────────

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
    if (widget.designs.isEmpty) return const SizedBox.shrink();

    final total =
        widget.designs.fold<double>(0, (s, d) => s + d.revenue);
    final displayCount =
        widget.designs.length > 6 ? 6 : widget.designs.length;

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
                      _touched = response
                              ?.touchedSection?.touchedSectionIndex ??
                          -1;
                    });
                  },
                ),
                sections: List.generate(displayCount, (i) {
                  final d = widget.designs[i];
                  final pct =
                      total > 0 ? d.revenue / total * 100 : 0.0;
                  final isTouched = i == _touched;
                  return PieChartSectionData(
                    value: d.revenue.toDouble(),
                    color: _palette[i % _palette.length],
                    radius: isTouched ? 44 : 36,
                    title:
                        isTouched ? '${pct.toStringAsFixed(0)}%' : '',
                    titleStyle: AppTextStyles.badge.copyWith(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Legend
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(displayCount, (i) {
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
              }),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Chart empty overlay ────────────────────────────────────────────────────────

class _ChartEmptyOverlay extends StatelessWidget {
  final String message;
  final IconData icon;
  const _ChartEmptyOverlay({required this.message, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.textHint, size: 32),
          const SizedBox(height: 8),
          Text(message, style: AppTextStyles.metadata),
        ],
      ),
    );
  }
}

// ── Top Designs Tab ────────────────────────────────────────────────────────────

class _TopDesignsTab extends StatelessWidget {
  final List<DesignSales> designs;
  const _TopDesignsTab({required this.designs});

  @override
  Widget build(BuildContext context) {
    if (designs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.design_services_outlined,
                  color: AppColors.textHint, size: 48),
              const SizedBox(height: 16),
              Text(
                'No design sales yet',
                style: AppTextStyles.sectionTitle
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              const Text(
                'Add designs to your invoices to see them ranked here.',
                style: AppTextStyles.metadata,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final maxRevenue = designs.first.revenue.toDouble();
    final fmt = NumberFormat('#,##,##0');

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: designs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final d = designs[i];
        final pct = maxRevenue > 0 ? d.revenue / maxRevenue : 0.0;
        final isTopThree = i < 3;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isTopThree
                  ? AppColors.primary.withValues(alpha: 0.25)
                  : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Rank badge
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isTopThree
                          ? AppColors.secondary.withValues(alpha: 0.15)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        '#${i + 1}',
                        style: AppTextStyles.badge.copyWith(
                          color: isTopThree
                              ? AppColors.secondary
                              : AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.designName,
                          style: AppTextStyles.cardTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (d.designNumber != null)
                          Text(
                            '#${d.designNumber}',
                            style: AppTextStyles.metadata,
                          ),
                      ],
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
              // Revenue progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isTopThree ? AppColors.primary : AppColors.primaryLight,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.shopping_bag_outlined,
                      size: 13, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text('${d.jodis} jodis sold',
                      style: AppTextStyles.metadata),
                  const Spacer(),
                  if (d.avgRate != null) ...[
                    Icon(Icons.price_change_outlined,
                        size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      'Avg ₹${fmt.format(d.avgRate!)} /jodi',
                      style: AppTextStyles.metadata,
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Loading skeleton ───────────────────────────────────────────────────────────

class _SalesLoadingSkeleton extends StatelessWidget {
  const _SalesLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SkeletonBox(height: 36, radius: 8),
        const SizedBox(height: 12),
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

/// Returns a "nice" step value for chart Y-axis intervals.
/// Rounds [rawStep] up to the nearest value in the sequence
/// 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, …
/// so that axis labels are always clean integers like 100, 500, 1000.
double _niceStep(double rawStep) {
  if (rawStep <= 0) return 1;
  final magnitude = (rawStep == 0)
      ? 1.0
      : pow(10, (log(rawStep) / ln10).floor()).toDouble();
  final normalized = rawStep / magnitude;
  final double niceFraction;
  if (normalized <= 1) {
    niceFraction = 1;
  } else if (normalized <= 2) {
    niceFraction = 2;
  } else if (normalized <= 5) {
    niceFraction = 5;
  } else {
    niceFraction = 10;
  }
  return niceFraction * magnitude;
}
