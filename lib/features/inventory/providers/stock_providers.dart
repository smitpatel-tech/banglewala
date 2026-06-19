import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/supabase_service.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../../dashboard/repositories/tracking_repository.dart';
import '../models/manual_stock_model.dart';
import '../repositories/manual_stock_repository.dart';

// ── Search query state ────────────────────────────────────────────────────────
class _SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String query) => state = query;
  void clear() => state = '';
}

final stockSearchQueryProvider =
    NotifierProvider<_SearchQueryNotifier, String>(_SearchQueryNotifier.new);

// ── Size filter state (null = all sizes) ──────────────────────────────────────
class _SizeFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void update(String? size) => state = size;
  void clear() => state = null;
}

final stockSizeFilterProvider =
    NotifierProvider<_SizeFilterNotifier, String?>(_SizeFilterNotifier.new);

// ── Date filter state (null = all dates) ──────────────────────────────────────
/// Filters by date the batch was moved to inventory (receive_date of mena stage)
class _DateFilterNotifier extends Notifier<DateTimeRange?> {
  @override
  DateTimeRange? build() => null;

  void update(DateTimeRange? range) => state = range;
  void clear() => state = null;
}

final stockDateFilterProvider =
    NotifierProvider<_DateFilterNotifier, DateTimeRange?>(_DateFilterNotifier.new);

// ── Unified stock item ─────────────────────────────────────────────────────────
/// Wraps either a factory batch or a manual stock entry so the UI
/// can render them in the same list.
class UnifiedStockItem {
  final BatchTrackingModel? batch;
  final ManualStockModel? manual;
  /// Sold jodis per size for factory batches (from batch_sales table).
  final Map<String, double> soldJodis;
  /// Sold jodis per size for manual stock entries (from manual_stock_sales).
  final Map<String, double> manualSoldJodis;

  const UnifiedStockItem.fromBatch(this.batch, {this.soldJodis = const {}})
      : manual = null,
        manualSoldJodis = const {};
  const UnifiedStockItem.fromManual(this.manual, {this.manualSoldJodis = const {}})
      : batch = null,
        soldJodis = const {};

  bool get isManual => manual != null;

  String get designName =>
      batch?.designName ?? manual?.designName ?? 'Unknown';
  String get designNumber =>
      batch?.designNumber ?? manual?.designNumber ?? '—';
  String? get designId =>
      batch?.designId ?? manual?.designId;
  String? get designPhotoUrl =>
      batch?.designImage ?? manual?.designPhotoUrl;

  DateTime get createdAt =>
      batch?.rawGivenDate ?? manual?.createdAt ?? DateTime(2000);

  /// Date the item was moved into inventory:
  /// - For factory batches: the mena stage receive_date (when moved to stock)
  /// - For manual stock: the created_at date
  DateTime? get inventoryDate =>
      batch?.menaReceiveDate ?? manual?.createdAt;

  Map<String, double> get sizesJodi {
    if (manual != null) {
      // Compute available manual stock by subtracting sales recorded in manual_stock_sales
      final base = Map<String, double>.from(manual!.sizesJodi);
      manualSoldJodis.forEach((size, count) {
        if (base.containsKey(size)) {
          base[size] = base[size]! - count;
          if (base[size]! <= 0) base.remove(size);
        }
      });
      return base;
    }
    if (batch == null) return {};

    final Map<String, double> jodiMap = {};

    // For factory batches: sum the successfully PACKAGED jodis from completed runs.
    final completedRuns = batch!.allPackagingEntries.where(
        (e) => e.totalJodisRejected > 0 || e.totalJodisPackaged > 0);
    for (final entry in completedRuns) {
      entry.sizeJodiPackaged.forEach((size, count) {
        jodiMap[size] = (jodiMap[size] ?? 0) + count;
      });
    }

    // ── Fallback: use mena stage size data ────────────────────────────────────
    if (jodiMap.isEmpty && batch!.menaEntries.isNotEmpty) {
      for (final mena in batch!.menaEntries) {
        final sizeData = mena.sizeJodiReceived.isNotEmpty
            ? mena.sizeJodiReceived
            : mena.sizeJodiGiven;
        sizeData.forEach((size, count) {
          if (count > 0) {
            jodiMap[size] = (jodiMap[size] ?? 0) + count;
          }
        });
      }
    }

    // Subtract sold jodis (from invoices)
    soldJodis.forEach((size, count) {
      if (jodiMap.containsKey(size)) {
        jodiMap[size] = jodiMap[size]! - count;
        if (jodiMap[size]! <= 0) jodiMap.remove(size);
      }
    });
    return jodiMap;
  }

  double get totalJodis =>
      sizesJodi.values.fold(0.0, (s, v) => s + v);

  /// Cost per jodi — from the manufacturing calculation for factory batches,
  /// or avgPricePerJodi for manually added stock.
  double? get costPerJodi =>
      batch?.costPerJodi ?? manual?.avgPricePerJodi;

  /// Kept for backward-compat: same as costPerJodi for manual stock.
  double? get avgPricePerJodi => manual?.avgPricePerJodi;
  String? get section => manual?.section;
  String? get notes => manual?.notes;
  String? get batchLabel => batch?.batchLabel;

  /// The packaging type name used for this batch (e.g. "Box", "Dozen", "Pairs").
  /// Reads from the first completed packaging entry. Falls back to 'Pairs' for
  /// manual stock entries (which are always counted in pairs/jodis).
  String get packagingTypeName {
    if (batch != null && batch!.allPackagingEntries.isNotEmpty) {
      final name = batch!.allPackagingEntries
          .map((e) => e.packagingTypeName)
          .whereType<String>()
          .firstOrNull;
      if (name != null && name.isNotEmpty) return name;
    }
    return 'Pairs';
  }
}

// ── Raw completed batches from DB ─────────────────────────────────────────────
final completedBatchesRawProvider =
    FutureProvider<List<BatchTrackingModel>>((ref) async {
  final repo = TrackingRepository(client: SupabaseService.client);
  final all = await repo.getBatches(activeOnly: false);
  // A batch is considered in stock if it has ANY completed packaging runs
  return all.where((b) => b.packagingEntries.any((e) => e.isCompleted)).toList();
});

// ── Raw manual stock entries from DB ──────────────────────────────────────────
final manualStockRawProvider =
    FutureProvider<List<ManualStockModel>>((ref) async {
  final repo = ref.read(manualStockRepositoryProvider);
  return repo.fetchAll();
});

// ── Batch sales (sold factory batch jodis) ───────────────────────────────────
final batchSalesRawProvider =
    FutureProvider<Map<String, Map<String, double>>>((ref) async {
  final repo = ref.read(manualStockRepositoryProvider);
  return repo.fetchBatchSales();
});

// ── Manual stock sales (sold manual stock jodis) ─────────────────────────────
final manualStockSalesRawProvider =
    FutureProvider<Map<String, Map<String, double>>>((ref) async {
  final repo = ref.read(manualStockRepositoryProvider);
  return repo.fetchManualStockSales();
});

// ── Filtered unified stock list ───────────────────────────────────────────────
final stockBatchesProvider =
    Provider<AsyncValue<List<UnifiedStockItem>>>((ref) {
  final batchesAsync  = ref.watch(completedBatchesRawProvider);
  final manualAsync   = ref.watch(manualStockRawProvider);
  final salesAsync    = ref.watch(batchSalesRawProvider);
  final manSalesAsync = ref.watch(manualStockSalesRawProvider);
  final query      = ref.watch(stockSearchQueryProvider).trim().toLowerCase();
  final sizeFilter = ref.watch(stockSizeFilterProvider);
  final dateFilter = ref.watch(stockDateFilterProvider);

  // If any is loading, show loading
  if (batchesAsync is AsyncLoading ||
      manualAsync is AsyncLoading ||
      salesAsync is AsyncLoading ||
      manSalesAsync is AsyncLoading) {
    return const AsyncLoading();
  }

  // Surface errors
  if (batchesAsync is AsyncError) {
    return AsyncError<List<UnifiedStockItem>>(
        (batchesAsync as AsyncError).error,
        (batchesAsync as AsyncError).stackTrace);
  }
  if (manualAsync is AsyncError) {
    return AsyncError<List<UnifiedStockItem>>(
        (manualAsync as AsyncError).error,
        (manualAsync as AsyncError).stackTrace);
  }
  if (salesAsync is AsyncError) {
    return AsyncError<List<UnifiedStockItem>>(
        (salesAsync as AsyncError).error,
        (salesAsync as AsyncError).stackTrace);
  }
  if (manSalesAsync is AsyncError) {
    return AsyncError<List<UnifiedStockItem>>(
        (manSalesAsync as AsyncError).error,
        (manSalesAsync as AsyncError).stackTrace);
  }

  final batches   = batchesAsync.value ?? [];
  final manuals   = manualAsync.value ?? [];
  final sales     = salesAsync.value ?? {};
  final manSales  = manSalesAsync.value ?? {};

  // Combine into unified items, passing sold jodis to factory batches
  final List<UnifiedStockItem> all = [
    ...batches.map((b) => UnifiedStockItem.fromBatch(
          b,
          soldJodis: sales[b.masterBatchId] ?? {},
        )),
    ...manuals.map((m) => UnifiedStockItem.fromManual(
          m,
          manualSoldJodis: manSales[m.id] ?? {},
        )),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  // Remove items that are completely sold out
  final available = all.where((item) => item.totalJodis > 0).toList();

  return AsyncData(available.where((item) {
    // Search filter
    if (query.isNotEmpty) {
      final name   = item.designName.toLowerCase();
      final number = item.designNumber.toLowerCase();
      final label  = (item.batchLabel ?? '').toLowerCase();
      final matchesSearch = name.contains(query) ||
          number.contains(query) ||
          label.contains(query);
      if (!matchesSearch) return false;
    }

    // Size filter
    if (sizeFilter != null && sizeFilter.isNotEmpty) {
      if (!item.sizesJodi.containsKey(sizeFilter)) return false;
    }

    // Date filter (by date moved to inventory = mena receive_date)
    if (dateFilter != null) {
      final movedDate = item.inventoryDate;
      if (movedDate == null) return false;
      final d = DateTime(movedDate.year, movedDate.month, movedDate.day);
      final start = DateTime(
          dateFilter.start.year, dateFilter.start.month, dateFilter.start.day);
      final end = DateTime(
          dateFilter.end.year, dateFilter.end.month, dateFilter.end.day);
      if (d.isBefore(start) || d.isAfter(end)) return false;
    }

    return true;
  }).toList());
});

// ── Add manual stock action ───────────────────────────────────────────────────
class AddManualStockState {
  const AddManualStockState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

class AddManualStockNotifier extends Notifier<AddManualStockState> {
  @override
  AddManualStockState build() => const AddManualStockState();

  Future<bool> add(ManualStockModel entry) async {
    state = const AddManualStockState(isLoading: true);
    try {
      final repo = ref.read(manualStockRepositoryProvider);
      await repo.insert(entry);
      ref.invalidate(manualStockRawProvider);
      state = const AddManualStockState();
      return true;
    } catch (e) {
      state = AddManualStockState(error: e);
      return false;
    }
  }
}

final addManualStockProvider =
    NotifierProvider<AddManualStockNotifier, AddManualStockState>(
  AddManualStockNotifier.new,
);

// ════════════════════════════════════════════════════════════════════════════
// NEW: Design-grouped stock aggregation
// ════════════════════════════════════════════════════════════════════════════

// ── Sort mode ─────────────────────────────────────────────────────────────────
enum StockSortMode { mostStock, leastStock, recentlyProduced }

class _StockSortModeNotifier extends Notifier<StockSortMode> {
  @override
  StockSortMode build() => StockSortMode.mostStock;

  void set(StockSortMode mode) => state = mode;
}

final stockSortModeProvider =
    NotifierProvider<_StockSortModeNotifier, StockSortMode>(
  _StockSortModeNotifier.new,
);

// ── Design-level stock summary ────────────────────────────────────────────────
/// Aggregated view of all stock items belonging to one design.
class DesignStockSummary {
  final String designKey; // designId if available, else designNumber
  final String designName;
  final String designNumber;
  final String? designPhotoUrl;
  final List<UnifiedStockItem> items;

  const DesignStockSummary({
    required this.designKey,
    required this.designName,
    required this.designNumber,
    this.designPhotoUrl,
    required this.items,
  });

  /// Total jodis across all batches for this design.
  double get totalJodis =>
      items.fold(0.0, (s, i) => s + i.totalJodis);

  /// Weighted average cost: Σ(qty × cost) / Σ(qty)
  /// Only items with a known cost contribute to the weighted mean.
  double? get weightedAvgCost {
    double totalWeightedCost = 0.0;
    double totalQtyWithCost = 0.0;
    for (final item in items) {
      final cost = item.costPerJodi;
      final qty = item.totalJodis;
      if (cost != null && qty > 0) {
        totalWeightedCost += qty * cost;
        totalQtyWithCost += qty;
      }
    }
    if (totalQtyWithCost == 0) return null;
    return totalWeightedCost / totalQtyWithCost;
  }

  int get batchCount => items.length;

  /// Latest date across all items (used for "recently produced" sort).
  DateTime get latestDate =>
      items.fold(DateTime(2000), (latest, i) {
        final d = i.inventoryDate ?? i.createdAt;
        return d.isAfter(latest) ? d : latest;
      });
}

// ── Provider: grouped + filtered + sorted list of DesignStockSummary ─────────
final designStockSummaryProvider =
    Provider<AsyncValue<List<DesignStockSummary>>>((ref) {
  final stockAsync = ref.watch(stockBatchesProvider);
  final query = ref.watch(stockSearchQueryProvider).trim().toLowerCase();
  final sortMode = ref.watch(stockSortModeProvider);

  return stockAsync.whenData((items) {
    // Group by design
    final Map<String, List<UnifiedStockItem>> grouped = {};
    for (final item in items) {
      // Use designId when available, fall back to designNumber as key
      final key = item.designId ?? item.designNumber;
      grouped.putIfAbsent(key, () => []).add(item);
    }

    // Build summary list
    List<DesignStockSummary> summaries = grouped.entries.map((e) {
      final representative = e.value.first;
      return DesignStockSummary(
        designKey: e.key,
        designName: representative.designName,
        designNumber: representative.designNumber,
        designPhotoUrl: representative.designPhotoUrl,
        items: e.value,
      );
    }).toList();

    // Apply search filter (design name or number)
    if (query.isNotEmpty) {
      summaries = summaries.where((s) {
        return s.designName.toLowerCase().contains(query) ||
            s.designNumber.toLowerCase().contains(query);
      }).toList();
    }

    // Apply sort
    switch (sortMode) {
      case StockSortMode.mostStock:
        summaries.sort((a, b) => b.totalJodis.compareTo(a.totalJodis));
      case StockSortMode.leastStock:
        summaries.sort((a, b) => a.totalJodis.compareTo(b.totalJodis));
      case StockSortMode.recentlyProduced:
        summaries.sort((a, b) => b.latestDate.compareTo(a.latestDate));
    }

    return summaries;
  });
});

// ── Dashboard summary stats (for the 3 stat tiles on the stock screen) ────────
class StockDashboardStats {
  final int totalDesigns;
  final double totalJodi;
  final double totalInventoryValue;

  const StockDashboardStats({
    required this.totalDesigns,
    required this.totalJodi,
    required this.totalInventoryValue,
  });
}

final stockDashboardStatsProvider = Provider<AsyncValue<StockDashboardStats>>((ref) {
  // Watch the UN-filtered list (no search/sort applied) for accurate global stats
  final batchesAsync  = ref.watch(completedBatchesRawProvider);
  final manualAsync   = ref.watch(manualStockRawProvider);
  final salesAsync    = ref.watch(batchSalesRawProvider);
  final manSalesAsync = ref.watch(manualStockSalesRawProvider);

  if (batchesAsync is AsyncLoading ||
      manualAsync is AsyncLoading ||
      salesAsync is AsyncLoading ||
      manSalesAsync is AsyncLoading) {
    return const AsyncLoading();
  }
  if (batchesAsync is AsyncError) {
    return AsyncError<StockDashboardStats>(
        (batchesAsync as AsyncError).error,
        (batchesAsync as AsyncError).stackTrace);
  }
  if (manualAsync is AsyncError) {
    return AsyncError<StockDashboardStats>(
        (manualAsync as AsyncError).error,
        (manualAsync as AsyncError).stackTrace);
  }
  if (salesAsync is AsyncError) {
    return AsyncError<StockDashboardStats>(
        (salesAsync as AsyncError).error,
        (salesAsync as AsyncError).stackTrace);
  }
  if (manSalesAsync is AsyncError) {
    return AsyncError<StockDashboardStats>(
        (manSalesAsync as AsyncError).error,
        (manSalesAsync as AsyncError).stackTrace);
  }

  final batches  = batchesAsync.value ?? [];
  final manuals  = manualAsync.value ?? [];
  final sales    = salesAsync.value ?? {};
  final manSales = manSalesAsync.value ?? {};

  final List<UnifiedStockItem> all = [
    ...batches.map((b) => UnifiedStockItem.fromBatch(b,
        soldJodis: sales[b.masterBatchId] ?? {})),
    ...manuals.map((m) => UnifiedStockItem.fromManual(m,
        manualSoldJodis: manSales[m.id] ?? {})),
  ];

  // Only count items with available stock > 0
  final available = all.where((item) => item.totalJodis > 0).toList();

  // Group by design to count distinct designs (only those with stock)
  final designKeys = <String>{};
  for (final item in available) {
    designKeys.add(item.designId ?? item.designNumber);
  }

  double totalJodi = 0;
  double totalValue = 0;
  for (final item in available) {
    final qty = item.totalJodis;
    totalJodi += qty;
    final cost = item.costPerJodi;
    if (cost != null) totalValue += qty * cost;
  }

  return AsyncData(StockDashboardStats(
    totalDesigns: designKeys.length,
    totalJodi: totalJodi,
    totalInventoryValue: totalValue,
  ));
});

