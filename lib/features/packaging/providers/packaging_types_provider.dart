import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/supabase_service.dart';
import '../../inventory/providers/stock_providers.dart';
import '../../../shared/models/worker_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../models/packaging_type_model.dart';
import '../models/batch_packaging_entry_model.dart';
import '../repositories/packaging_repository.dart';
import 'packaging_providers.dart';

// ── Repository Provider ──────────────────────────────────────────────────────

final packagingRepositoryProvider = Provider<PackagingRepository>((ref) {
  return PackagingRepository(SupabaseService.client);
});

// ── Read Providers ───────────────────────────────────────────────────────────

/// All active packaging types (Box, Loose, etc.)
final packagingTypesProvider =
    FutureProvider<List<PackagingTypeModel>>((ref) async {
  final repo = ref.watch(packagingRepositoryProvider);
  return repo.fetchPackagingTypes(activeOnly: true);
});

/// All packaging workers (worker_type = 'packaging')
final packagingWorkersProvider =
    FutureProvider<List<WorkerModel>>((ref) async {
  final repo = ref.watch(packagingRepositoryProvider);
  return repo.fetchPackagingWorkers();
});

/// Packaging entries already created for a specific batch.
final batchPackagingEntriesProvider =
    FutureProvider.family<List<BatchPackagingEntryModel>, String>(
  (ref, masterBatchId) async {
    final repo = ref.watch(packagingRepositoryProvider);
    return repo.fetchEntriesForBatch(masterBatchId);
  },
);

// ── Packaging Types Action Notifier ─────────────────────────────────────────

class PackagingTypeActionState {
  const PackagingTypeActionState({
    this.isLoading = false,
    this.error,
  });
  final bool isLoading;
  final Object? error;
}

class PackagingTypeActionNotifier
    extends Notifier<PackagingTypeActionState> {
  @override
  PackagingTypeActionState build() => const PackagingTypeActionState();

  PackagingRepository get _repo => ref.read(packagingRepositoryProvider);

  Future<bool> createType(PackagingTypeModel type) async {
    state = const PackagingTypeActionState(isLoading: true);
    try {
      await _repo.createPackagingType(type);
      // Invalidate list so it reloads
      ref.invalidate(packagingTypesProvider);
      state = const PackagingTypeActionState();
      return true;
    } catch (e) {
      state = PackagingTypeActionState(error: e);
      return false;
    }
  }

  Future<bool> updateType(PackagingTypeModel type) async {
    state = const PackagingTypeActionState(isLoading: true);
    try {
      await _repo.updatePackagingType(type);
      ref.invalidate(packagingTypesProvider);
      state = const PackagingTypeActionState();
      return true;
    } catch (e) {
      state = PackagingTypeActionState(error: e);
      return false;
    }
  }

  Future<bool> deactivateType(String id) async {
    state = const PackagingTypeActionState(isLoading: true);
    try {
      await _repo.deactivatePackagingType(id);
      ref.invalidate(packagingTypesProvider);
      state = const PackagingTypeActionState();
      return true;
    } catch (e) {
      state = PackagingTypeActionState(error: e);
      return false;
    }
  }
}

final packagingTypeActionProvider =
    NotifierProvider<PackagingTypeActionNotifier, PackagingTypeActionState>(
  PackagingTypeActionNotifier.new,
);

// ── Pack Batch Action Notifier ───────────────────────────────────────────────

class PackBatchActionState {
  const PackBatchActionState({
    this.isLoading = false,
    this.error,
  });
  final bool isLoading;
  final Object? error;
}

class PackBatchActionNotifier extends Notifier<PackBatchActionState> {
  @override
  PackBatchActionState build() => const PackBatchActionState();

  PackagingRepository get _repo => ref.read(packagingRepositoryProvider);

  Future<bool> startPackaging({
    required String masterBatchId,
    required String sourceMenaId,
    required String? workerId,
    required String userId,
    required DateTime date,
    required List<BatchPackagingEntryModel> entries,
  }) async {
    state = const PackBatchActionState(isLoading: true);
    try {
      await _repo.startPackaging(
        masterBatchId: masterBatchId,
        sourceMenaId: sourceMenaId,
        workerId: workerId,
        userId: userId,
        date: date,
        entries: entries,
      );
      // Invalidate the root tracking provider so all tabs reflect the change
      ref.invalidate(batchPackagingEntriesProvider(masterBatchId));
      ref.invalidate(activeBatchesProvider);
      state = const PackBatchActionState();
      return true;
    } catch (e) {
      state = PackBatchActionState(error: e);
      return false;
    }
  }

  Future<bool> completePackaging({
    required String masterBatchId,
    required String packTxId,
    required double totalRejectionWeight,
    required Map<String, int> sizeRejectionJodi,
    required DateTime date,
    required List<Map<String, dynamic>> entriesData,
  }) async {
    state = const PackBatchActionState(isLoading: true);
    try {
      await _repo.completePackaging(
        packTxId: packTxId,
        totalRejectionWeight: totalRejectionWeight,
        sizeRejectionJodi: sizeRejectionJodi,
        date: date,
        entriesData: entriesData,
      );

      // Calculate manufacturing cost per jodi now that the batch is in inventory
      try {
        await SupabaseService.client.rpc(
          'calculate_batch_cost',
          params: {'p_master_batch_id': masterBatchId},
        );
      } catch (e) {
        // Non-fatal — cost calculation failure should not block inventory entry
        // ignore: avoid_print
        print('Cost calculation failed for batch $masterBatchId: $e');
      }

      ref.invalidate(batchPackagingEntriesProvider(masterBatchId));
      ref.invalidate(activeBatchesProvider);
      ref.invalidate(completedBatchesRawProvider);
      ref.invalidate(completedBatchesProvider);
      state = const PackBatchActionState();
      return true;
    } catch (e) {
      state = PackBatchActionState(error: e);
      return false;
    }
  }
}

final packBatchActionProvider =
    NotifierProvider<PackBatchActionNotifier, PackBatchActionState>(
  PackBatchActionNotifier.new,
);

// ── Move to Inventory Action ─────────────────────────────────────────────────

class MoveToInventoryState {
  const MoveToInventoryState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

class MoveToInventoryNotifier extends Notifier<MoveToInventoryState> {
  @override
  MoveToInventoryState build() => const MoveToInventoryState();

  PackagingRepository get _repo => ref.read(packagingRepositoryProvider);

  Future<bool> move(List<String> menaEntryIds) async {
    state = const MoveToInventoryState(isLoading: true);
    try {
      await _repo.moveToInventory(menaEntryIds);
      // Refresh the batches list
      ref.invalidate(unpackedBatchesProvider);
      state = const MoveToInventoryState();
      return true;
    } catch (e) {
      state = MoveToInventoryState(error: e);
      return false;
    }
  }
}

final moveToInventoryProvider =
    NotifierProvider<MoveToInventoryNotifier, MoveToInventoryState>(
  MoveToInventoryNotifier.new,
);
