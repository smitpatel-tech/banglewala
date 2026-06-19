import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/supabase_service.dart';

// ── Filter enum ────────────────────────────────────────────────────────────────

enum SalesFilter {
  last10Days,
  monthly, // current calendar month
  yearly; // current calendar year

  String get label {
    switch (this) {
      case SalesFilter.last10Days:
        return 'Last 10 Days';
      case SalesFilter.monthly:
        return 'This Month';
      case SalesFilter.yearly:
        return 'This Year';
    }
  }

  /// Inclusive start date for this filter.
  DateTime get startDate {
    final now = DateTime.now();
    switch (this) {
      case SalesFilter.last10Days:
        return DateTime(now.year, now.month, now.day - 9);
      case SalesFilter.monthly:
        return DateTime(now.year, now.month, 1);
      case SalesFilter.yearly:
        return DateTime(now.year, 1, 1);
    }
  }
}

// ── Data models ────────────────────────────────────────────────────────────────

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
  final List<DesignSales> topDesigns; // sorted highest revenue first
  final SalesFilter filter;

  const SalesSummary({
    required this.totalRevenue,
    required this.totalJodis,
    required this.monthlyRevenue,
    required this.topDesigns,
    required this.filter,
  });
}

// ── Repository ─────────────────────────────────────────────────────────────────

class SalesRepository {
  /// Fetches real sales data from [invoices] + [invoice_items].
  ///
  /// Strategy:
  /// - Monthly chart: always last 6 calendar months (trend context), queries
  ///   from `invoices` table with embedded `invoice_items` for jodis count.
  /// - KPIs + top designs: scoped to [filter] date range, queries from
  ///   `invoices` → `invoice_items` → `designs` (same as billing repository).
  ///
  /// All queries go from the PARENT table (invoices) so that status/date
  /// filters work correctly in PostgREST — filtering on embedded resources
  /// via `.eq('embedded.column', value)` doesn't work.
  Future<SalesSummary> fetchSummary({
    SalesFilter filter = SalesFilter.monthly,
  }) async {
    final now = DateTime.now();
    final filterStart = filter.startDate;

    // Helper: format a DateTime as a plain YYYY-MM-DD string without toIso8601String
    // (avoids time-zone suffixes that PostgREST date columns don't expect).
    String ymd(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    // ── 1. Monthly revenue chart: last 6 calendar months ─────────────────────
    final sixMonthsAgo = DateTime(now.year, now.month - 5, 1);

    final rawMonthly = await SupabaseService.client
        .from('invoices')
        .select('date, total, invoice_items(quantity, unit)')
        .eq('status', 'active')
        .gte('date', ymd(sixMonthsAgo))
        .order('date', ascending: true);

    final Map<String, _MonthAgg> monthMap = {};
    for (final row in rawMonthly) {
      final date = DateTime.tryParse(row['date'] as String? ?? '');
      if (date == null) continue;

      final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
      final invoiceTotal =
          double.tryParse(row['total']?.toString() ?? '') ?? 0.0;

      // Count Pairs jodis from embedded items
      int jodis = 0;
      final items = row['invoice_items'];
      if (items is List) {
        for (final item in items) {
          if (item is Map && (item['unit'] as String?) == 'Pairs') {
            jodis += (double.tryParse(item['quantity']?.toString() ?? '') ?? 0)
                .round();
          }
        }
      }

      monthMap.update(
        key,
        (agg) => _MonthAgg(
          year: date.year,
          monthNum: date.month,
          revenue: agg.revenue + invoiceTotal,
          jodis: agg.jodis + jodis,
        ),
        ifAbsent: () => _MonthAgg(
          year: date.year,
          monthNum: date.month,
          revenue: invoiceTotal,
          jodis: jodis,
        ),
      );
    }

    // Fill missing months so chart always shows 6 bars
    final List<MonthlySales> monthly = [];
    for (int i = 5; i >= 0; i--) {
      final dt = DateTime(now.year, now.month - i, 1);
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      final agg = monthMap[key];
      monthly.add(MonthlySales(
        month: DateFormat('MMM').format(dt),
        year: dt.year,
        revenue: agg?.revenue ?? 0,
        jodis: agg?.jodis ?? 0,
      ));
    }

    // ── 2. KPIs + top designs for the selected filter period ──────────────────
    // Query from invoices → invoice_items → designs.
    // Using both column name variants (design_name/name_en, design_image/photo_url,
    // total/total_amount) to handle schema differences between migrations and code.
    final rawInvoices = await SupabaseService.client
        .from('invoices')
        .select(
            'total, invoice_items(quantity, unit, total, total_amount, design_id, '
            'designs(id, name_en, design_number, photo_url))')
        .eq('status', 'active')
        .gte('date', ymd(filterStart));

    final Map<String, _DesignAgg> designMap = {};
    double totalRevenue = 0;
    int totalJodis = 0;

    for (final inv in rawInvoices) {
      // Invoice-level total is the authoritative revenue figure
      final invTotal = double.tryParse(inv['total']?.toString() ?? '') ?? 0.0;
      totalRevenue += invTotal;

      final items = inv['invoice_items'];
      if (items is! List) continue;

      for (final item in items) {
        if (item is! Map) continue;

        final designId = item['design_id'] as String? ?? '';
        // Skip items with no design link (custom description items)
        if (designId.isEmpty) continue;

        // Item revenue: try 'total' first, fallback to 'total_amount'
        final itemRevenue =
            double.tryParse(item['total']?.toString() ?? '') ??
            double.tryParse(item['total_amount']?.toString() ?? '') ??
            0.0;

        final unit = item['unit'] as String? ?? '';
        final qty =
            (double.tryParse(item['quantity']?.toString() ?? '') ?? 0).round();
        final jodis = unit == 'Pairs' ? qty : 0;
        totalJodis += jodis;

        // Design metadata — designs table uses name_en and photo_url
        final designRaw = item['designs'];
        final d = designRaw is Map ? designRaw : null;
        final name = (d?['name_en'] as String?) ?? 'Unknown';
        final number = d?['design_number'] as String?;
        final image = d?['photo_url'] as String?;

        designMap.update(
          designId,
          (a) => _DesignAgg(
            id: designId,
            name: name,
            number: number,
            image: image,
            revenue: a.revenue + itemRevenue,
            jodis: a.jodis + jodis,
          ),
          ifAbsent: () => _DesignAgg(
            id: designId,
            name: name,
            number: number,
            image: image,
            revenue: itemRevenue,
            jodis: jodis,
          ),
        );
      }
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

    return SalesSummary(
      totalRevenue: totalRevenue,
      totalJodis: totalJodis,
      monthlyRevenue: monthly,
      topDesigns: topDesigns,
      filter: filter,
    );
  }
}


// ── Internal aggregation helpers ───────────────────────────────────────────────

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

// ── Providers ──────────────────────────────────────────────────────────────────

final salesRepositoryProvider =
    Provider<SalesRepository>((_) => SalesRepository());

// ── Filter notifier ────────────────────────────────────────────────────────────

class _SalesFilterNotifier extends Notifier<SalesFilter> {
  @override
  SalesFilter build() => SalesFilter.monthly;

  void setFilter(SalesFilter f) => state = f;
}

/// Which filter the user has selected (default: This Month).
final salesFilterProvider =
    NotifierProvider<_SalesFilterNotifier, SalesFilter>(
        _SalesFilterNotifier.new);

/// The main data provider — re-fetches whenever the filter changes.
final salesSummaryProvider = FutureProvider<SalesSummary>((ref) async {
  final repo = ref.watch(salesRepositoryProvider);
  final filter = ref.watch(salesFilterProvider);
  return repo.fetchSummary(filter: filter);
});
