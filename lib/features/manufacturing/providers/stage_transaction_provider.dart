import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../repositories/stage_transaction_repository.dart';
import '../../inventory/providers/stock_providers.dart';

/// Provider for the StageTransactionRepository.
final stageTransactionRepositoryProvider = Provider<StageTransactionRepository>((ref) {
  return StageTransactionRepository(SupabaseService.client);
});

/// FutureProvider to fetch recent transactions.
final recentTransactionsProvider = FutureProvider<List<StageTransactionModel>>((ref) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchAll(limit: 50);
});

/// FutureProvider to fetch dashboard stats.
final manufacturingDashboardStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchDashboardStats();
});

/// FutureProvider to fetch ACTIVE Raw Bangles transactions.
final rawBanglesTransactionsProvider = FutureProvider<List<StageTransactionModel>>((ref) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  // Fetching active transactions for the stage
  return repository.fetchAll(stage: 'raw_bangles', status: 'active', limit: 500); // 500 should be enough for active batches
});

/// FutureProviderFamily to fetch transactions for a specific worker.
final workerTransactionsProvider = FutureProvider.family<List<StageTransactionModel>, String>((ref, workerId) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchByWorker(workerId);
});

/// FutureProviderFamily to fetch active (pending) tasks for a specific worker.
/// Used to populate the "Select Batch" dropdown in Receive Work form.
final activeWorkerTasksProvider = FutureProvider.family<List<StageTransactionModel>, String>((ref, workerId) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchActiveTasks(workerId);
});

/// Notifier to handle giving/receiving work.
class StageTransactionActionNotifier extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    return const AsyncValue.data(null);
  }

  Future<bool> giveWork(StageTransactionModel transaction) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(stageTransactionRepositoryProvider);
      await repository.giveWork(transaction);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> receiveWork({
    required String transactionId,
    required String workerId,
    required double? weightReceived,
    required int? jodiReceived,
    required double? rate,
    required double? amountPayable,
    required String? notes,
    required DateTime receiveDate,
    String? stage, // pass the stage of the transaction being received
    String? masterBatchId, // pass the root raw_bangles transaction id
    Map<String, double> sizeWeightsReceived = const {},
    Map<String, double> sizeJodiReceived = const {},
  }) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(stageTransactionRepositoryProvider);
      await repository.receiveWork(
        transactionId: transactionId,
        weightReceived: weightReceived,
        jodiReceived: jodiReceived,
        rate: rate,
        amountPayable: amountPayable,
        notes: notes,
        receiveDate: receiveDate,
        sizeWeightsReceived: sizeWeightsReceived,
        sizeJodiReceived: sizeJodiReceived,
      );

      // When packaging stage is completed, the batch enters inventory.
      // Calculate the manufacturing cost per jodi now.
      if (stage == 'packaging' && masterBatchId != null) {
        try {
          await SupabaseService.client.rpc(
            'calculate_batch_cost',
            params: {'p_master_batch_id': masterBatchId},
          );
        } catch (e) {
          // Non-fatal — cost calculation failure should not block inventory
          // ignore: avoid_print
          print('Cost calculation failed for $masterBatchId: $e');
        }
      }

      // Refresh all affected providers
      ref.invalidate(activeWorkerTasksProvider(workerId));
      ref.invalidate(rawBanglesTransactionsProvider);
      ref.invalidate(recentTransactionsProvider);
      ref.invalidate(manufacturingDashboardStatsProvider);
      ref.invalidate(activeBatchesProvider);
      ref.invalidate(completedBatchesProvider);
      ref.invalidate(completedBatchesRawProvider); // refresh inventory
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

/// Provider for the StageTransactionActionNotifier.
final stageTransactionActionProvider =
    NotifierProvider<StageTransactionActionNotifier, AsyncValue<void>>(
  StageTransactionActionNotifier.new,
);

/// Record type for the hisab provider key
typedef HisabKey = ({String workerId, int year, int month});

/// FutureProvider family to fetch Hisab data for a karigar for a given month.
final hisabProvider = FutureProvider.family<List<StageTransactionModel>, HisabKey>((ref, key) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchHisab(
    workerId: key.workerId,
    year: key.year,
    month: key.month,
  );
});
