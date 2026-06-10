import 'package:flutter_riverpod/flutter_riverpod.dart';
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

// ── Unified stock item ─────────────────────────────────────────────────────────
/// Wraps either a factory batch or a manual stock entry so the UI
/// can render them in the same list.
class UnifiedStockItem {
  final BatchTrackingModel? batch;
  final ManualStockModel? manual;

  const UnifiedStockItem.fromBatch(this.batch) : manual = null;
  const UnifiedStockItem.fromManual(this.manual) : batch = null;

  bool get isManual => manual != null;

  String get designName =>
      batch?.designName ?? manual?.designName ?? 'Unknown';
  String get designNumber =>
      batch?.designNumber ?? manual?.designNumber ?? '—';
  String? get designPhotoUrl =>
      batch?.designImage ?? manual?.designPhotoUrl;

  DateTime get createdAt =>
      batch?.rawGivenDate ?? manual?.createdAt ?? DateTime(2000);

  Map<String, double> get sizesJodi {
    if (manual != null) return manual!.sizesJodi;
    // For factory batches: compute from mena received minus packaging rejections
    if (batch == null) return {};
    final Map<String, double> jodiMap = {};
    for (final entry in batch!.menaEntries) {
      entry.sizeJodiReceived.forEach((size, count) {
        jodiMap[size] = (jodiMap[size] ?? 0) + count;
      });
    }
    for (final entry in batch!.packagingEntries) {
      entry.sizeRejectionJodi.forEach((size, count) {
        if (jodiMap.containsKey(size)) {
          jodiMap[size] = jodiMap[size]! - count;
          if (jodiMap[size]! <= 0) jodiMap.remove(size);
        }
      });
    }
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
}

// ── Raw completed batches from DB ─────────────────────────────────────────────
final completedBatchesRawProvider =
    FutureProvider<List<BatchTrackingModel>>((ref) async {
  final repo = TrackingRepository();
  final all = await repo.getBatches(activeOnly: false);
  return all.where((b) => b.isFullyCompleted).toList();
});

// ── Raw manual stock entries from DB ──────────────────────────────────────────
final manualStockRawProvider =
    FutureProvider<List<ManualStockModel>>((ref) async {
  final repo = ref.read(manualStockRepositoryProvider);
  return repo.fetchAll();
});

// ── Filtered unified stock list ───────────────────────────────────────────────
final stockBatchesProvider =
    Provider<AsyncValue<List<UnifiedStockItem>>>((ref) {
  final batchesAsync = ref.watch(completedBatchesRawProvider);
  final manualAsync = ref.watch(manualStockRawProvider);
  final query = ref.watch(stockSearchQueryProvider).trim().toLowerCase();

  // If either is loading, show loading
  if (batchesAsync is AsyncLoading || manualAsync is AsyncLoading) {
    return const AsyncLoading();
  }

  // If either has an error, surface it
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

  final batches = batchesAsync.value ?? [];
  final manuals = manualAsync.value ?? [];

  // Combine into unified items
  final List<UnifiedStockItem> all = [
    ...batches.map((b) => UnifiedStockItem.fromBatch(b)),
    ...manuals.map((m) => UnifiedStockItem.fromManual(m)),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  if (query.isEmpty) return AsyncData(all);

  return AsyncData(all.where((item) {
    final name = item.designName.toLowerCase();
    final number = item.designNumber.toLowerCase();
    final label = (item.batchLabel ?? '').toLowerCase();
    return name.contains(query) ||
        number.contains(query) ||
        label.contains(query);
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
