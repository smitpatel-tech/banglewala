import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../../dashboard/repositories/tracking_repository.dart';
import '../../inventory/providers/stock_providers.dart';
import '../repositories/packaging_repository.dart';
import '../../../core/services/supabase_service.dart';

final packagingRepositoryProvider = Provider<PackagingRepository>((ref) {
  return PackagingRepository(SupabaseService.client);
});

/// All batches (active + completed/moved-to-stock) that have packaging entries.
/// Used for the Cancelled sub-tab, since cancelled packaging txns still belong
/// to batches that may already be in inventory.
final allPackagingBatchesProvider = FutureProvider<List<BatchTrackingModel>>((ref) async {
  final repo = TrackingRepository(client: SupabaseService.client);
  // Fetch all (activeOnly: false) so we can see batches with cancelled packaging txns
  return repo.getBatches(activeOnly: false);
});

final unpackedBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final activeBatchesAsync = ref.watch(activeBatchesProvider);

  return activeBatchesAsync.whenData((batches) {
    return batches.where((batch) {
      // Must be in packaging stage and not fully moved to stock
      if (batch.currentStage != TrackingStage.packaging) return false;
      if (batch.isFullyCompleted) return false;
      
      // Keep it in Unpacked as long as there are still jodis left to pack!
      return batch.remainingUnpackedJodis > 0;
    }).toList();
  });
});

final activePackagingBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final activeBatchesAsync = ref.watch(activeBatchesProvider);

  return activeBatchesAsync.whenData((batches) {
    return batches
        .where((batch) => batch.currentStage == TrackingStage.packaging && batch.packagingEntries.any((e) => e.isActive))
        .toList();
  });
});

// ── Completed packaging batches (History) ───────────────────────────────────
/// Batches that have at least one completed packaging entry.
/// These automatically appear in the Inventory tab now.
final completedPackagingBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final activeBatchesAsync = ref.watch(activeBatchesProvider);

  return activeBatchesAsync.whenData((batches) {
    return batches
        .where((batch) => batch.packagingEntries.any((e) => e.isCompleted))
        .toList();
  });
});

// ── Cancelled packaging batches ────────────────────────────────────────────────
/// Batches that have at least one cancelled packaging stage_transaction.
/// Note: We use [allPackagingBatchesProvider] (not just active) because a
/// batch with cancelled packaging may have since been moved to inventory.
final cancelledPackagingBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final allAsync = ref.watch(allPackagingBatchesProvider);
  return allAsync.whenData((batches) {
    return batches
        .where((batch) =>
            batch.packagingEntries.any((e) => e.status == 'cancelled') &&
            // Only show if the batch doesn’t also have active or completed entries
            // (otherwise it belongs in the Active/Completed tab still)
            !batch.packagingEntries.any((e) => e.isActive || e.isCompleted))
        .toList();
  });
});

// ── Pack Batch Action ─────────────────────────────────────────────────────────

class PackagingActionState {
  const PackagingActionState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

// ── Move to Stock Notifier ────────────────────────────────────────────────────

class MoveToStockNotifier extends Notifier<PackagingActionState> {
  @override
  PackagingActionState build() => const PackagingActionState();

  Future<bool> moveToStock(BatchTrackingModel batch) async {
    state = const PackagingActionState(isLoading: true);
    try {
      final repo = ref.read(packagingRepositoryProvider);
      final menaIds = batch.menaEntries.map((e) => e.id).toList();
      await repo.moveToInventory(menaIds);

      // Now that the batch is officially in inventory, calculate the cost per jodi.
      try {
        await SupabaseService.client.rpc(
          'calculate_batch_cost',
          params: {'p_master_batch_id': batch.masterBatchId},
        );
      } catch (e) {
        // Non-fatal — cost calc failure should not block the inventory move.
        // ignore: avoid_print
        print('Cost calculation failed for batch ${batch.masterBatchId}: $e');
      }

      ref.invalidate(activeBatchesProvider);
      ref.invalidate(completedBatchesProvider);
      ref.invalidate(stockBatchesProvider);
      state = const PackagingActionState();
      return true;
    } catch (e) {
      state = PackagingActionState(error: e);
      return false;
    }
  }
}

final moveToStockProvider =
    NotifierProvider<MoveToStockNotifier, PackagingActionState>(
        MoveToStockNotifier.new);

// ── Cancel Packaging Notifier ─────────────────────────────────────────────────

class CancelPackagingNotifier extends Notifier<PackagingActionState> {
  @override
  PackagingActionState build() => const PackagingActionState();

  Future<bool> cancel(
    String packTxId,
    String userId,
    List<String> entryIds,
  ) async {
    state = const PackagingActionState(isLoading: true);
    try {
      await ref.read(packagingRepositoryProvider).cancelPackaging(
            packTxId: packTxId,
            userId: userId,
            entryIds: entryIds,
          );
      // Invalidate both active and all-batches so all tabs refresh
      ref.invalidate(activeBatchesProvider);
      ref.invalidate(allPackagingBatchesProvider);
      state = const PackagingActionState();
      return true;
    } catch (e) {
      state = PackagingActionState(error: e);
      return false;
    }
  }
}

final cancelPackagingProvider =
    NotifierProvider<CancelPackagingNotifier, PackagingActionState>(
        CancelPackagingNotifier.new);

