import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/supabase_service.dart';

// ── Data models ───────────────────────────────────────────────────────────────

/// Revenue + jodi count for a single calendar month.
class MonthlySales {
  final String month; // e.g. "Jan", "Feb"
  final int year;
  final double revenue;
  final int jodis;

  const MonthlySales({
    required this.month,
    required this.year,
    required this.revenue,
    required this.jodis,
  });
}

/// Per-design aggregated sales.
class DesignSales {
  final String designId;
  final String designName;
  final String? designNumber;
  final String? designImage;
  final double revenue;
  final int jodis;
  final double? avgRate; // revenue / jodis

  const DesignSales({
    required this.designId,
    required this.designName,
    this.designNumber,
    this.designImage,
    required this.revenue,
    required this.jodis,
    this.avgRate,
  });
}

/// Top-level summary passed to the Sales screen.
class SalesSummary {
  final double totalRevenue;
  final int totalJodis;
  final List<MonthlySales> monthlyRevenue; // sorted oldest → newest, last 6 months
  final List<DesignSales> topDesigns;      // sorted highest revenue first

  const SalesSummary({
    required this.totalRevenue,
    required this.totalJodis,
    required this.monthlyRevenue,
    required this.topDesigns,
  });
}

// ── Repository ────────────────────────────────────────────────────────────────

class SalesRepository {
  /// Queries packaging_batches completions joined with master_batches → designs.
  /// Falls back to graceful empty state if tables don't exist yet.
  Future<SalesSummary> fetchSummary() async {
    try {
      // ── Monthly revenue: last 6 calendar months ───────────────────────────
      final now = DateTime.now();
      final sixMonthsAgo = DateTime(now.year, now.month - 5, 1);

      final rawMonthly = await SupabaseService.client
          .from('packaging_batches')
          .select(
              'receive_date, total_jodi_received, selling_price_per_jodi')
          .eq('status', 'completed')
          .gte('receive_date', sixMonthsAgo.toIso8601String())
          .order('receive_date');

      // Aggregate by month
      final Map<String, _MonthAgg> monthMap = {};
      for (final row in rawMonthly) {
        final date = DateTime.tryParse(row['receive_date'] as String? ?? '');
        if (date == null) continue;

        final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
        final jodis = (row['total_jodi_received'] as num?)?.toInt() ?? 0;
        final pricePerJodi =
            (row['selling_price_per_jodi'] as num?)?.toDouble() ?? 0;
        final revenue = jodis * pricePerJodi;

        monthMap.update(
          key,
          (agg) => _MonthAgg(
            year: date.year,
            monthNum: date.month,
            revenue: agg.revenue + revenue,
            jodis: agg.jodis + jodis,
          ),
          ifAbsent: () => _MonthAgg(
            year: date.year,
            monthNum: date.month,
            revenue: revenue,
            jodis: jodis,
          ),
        );
      }

      // Fill in missing months with 0s so chart always shows 6 bars
      final List<MonthlySales> monthly = [];
      for (int i = 5; i >= 0; i--) {
        final dt = DateTime(now.year, now.month - i, 1);
        final key =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
        final agg = monthMap[key];
        monthly.add(MonthlySales(
          month: DateFormat('MMM').format(dt),
          year: dt.year,
          revenue: agg?.revenue ?? 0,
          jodis: agg?.jodis ?? 0,
        ));
      }

      // ── Per-design revenue ────────────────────────────────────────────────
      final rawDesigns = await SupabaseService.client
          .from('packaging_batches')
          .select(
              'total_jodi_received, selling_price_per_jodi, master_batch:master_batches(design_id, design:designs(id, design_name, design_number, design_image))')
          .eq('status', 'completed');

      final Map<String, _DesignAgg> designMap = {};
      for (final row in rawDesigns) {
        final jodis = (row['total_jodi_received'] as num?)?.toInt() ?? 0;
        final pricePerJodi =
            (row['selling_price_per_jodi'] as num?)?.toDouble() ?? 0;
        final revenue = jodis * pricePerJodi;

        final masterBatch = row['master_batch'] as Map<String, dynamic>?;
        final design = masterBatch?['design'] as Map<String, dynamic>?;
        if (design == null) continue;

        final id = design['id'] as String? ?? masterBatch?['design_id'] as String? ?? '';
        final name = design['design_name'] as String? ?? 'Unknown';

        designMap.update(
          id,
          (a) => _DesignAgg(
            id: id,
            name: name,
            number: design['design_number'] as String?,
            image: design['design_image'] as String?,
            revenue: a.revenue + revenue,
            jodis: a.jodis + jodis,
          ),
          ifAbsent: () => _DesignAgg(
            id: id,
            name: name,
            number: design['design_number'] as String?,
            image: design['design_image'] as String?,
            revenue: revenue,
            jodis: jodis,
          ),
        );
      }

      final topDesigns = designMap.values
          .map((a) => DesignSales(
                designId: a.id,
                designName: a.name,
                designNumber: a.number,
                designImage: a.image,
                revenue: a.revenue,
                jodis: a.jodis,
                avgRate: a.jodis > 0 ? a.revenue / a.jodis : null,
              ))
          .toList()
        ..sort((a, b) => b.revenue.compareTo(a.revenue));

      final totalRevenue =
          topDesigns.fold<double>(0, (s, d) => s + d.revenue);
      final totalJodis = topDesigns.fold<int>(0, (s, d) => s + d.jodis);

      return SalesSummary(
        totalRevenue: totalRevenue,
        totalJodis: totalJodis,
        monthlyRevenue: monthly,
        topDesigns: topDesigns,
      );
    } catch (_) {
      // If table or columns don't exist yet, return graceful empty state
      // with placeholder months so charts render without crashing
      return _emptyWithMonths();
    }
  }

  SalesSummary _emptyWithMonths() {
    final now = DateTime.now();
    final monthly = List.generate(6, (i) {
      final dt = DateTime(now.year, now.month - (5 - i), 1);
      return MonthlySales(
        month: DateFormat('MMM').format(dt),
        year: dt.year,
        revenue: 0,
        jodis: 0,
      );
    });
    return SalesSummary(
      totalRevenue: 0,
      totalJodis: 0,
      monthlyRevenue: monthly,
      topDesigns: [],
    );
  }
}

// ── Internal aggregation helpers ──────────────────────────────────────────────

class _MonthAgg {
  final int year;
  final int monthNum;
  final double revenue;
  final int jodis;
  const _MonthAgg({
    required this.year,
    required this.monthNum,
    required this.revenue,
    required this.jodis,
  });
}

class _DesignAgg {
  final String id;
  final String name;
  final String? number;
  final String? image;
  final double revenue;
  final int jodis;
  const _DesignAgg({
    required this.id,
    required this.name,
    this.number,
    this.image,
    required this.revenue,
    required this.jodis,
  });
}

// ── Providers ─────────────────────────────────────────────────────────────────

final salesRepositoryProvider = Provider<SalesRepository>((_) => SalesRepository());

final salesSummaryProvider = FutureProvider<SalesSummary>((ref) async {
  final repo = ref.watch(salesRepositoryProvider);
  return repo.fetchSummary();
});
