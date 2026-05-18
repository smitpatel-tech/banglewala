import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../repositories/stage_transaction_repository.dart';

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

/// FutureProvider to fetch Raw Bangles transactions.
final rawBanglesTransactionsProvider = FutureProvider<List<StageTransactionModel>>((ref) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  // Fetching give transactions to show active batches
  return repository.fetchAll(stage: 'raw_bangles', limit: 50);
});

/// FutureProviderFamily to fetch transactions for a specific worker.
final workerTransactionsProvider = FutureProvider.family<List<StageTransactionModel>, String>((ref, workerId) async {
  final repository = ref.watch(stageTransactionRepositoryProvider);
  return repository.fetchByWorker(workerId);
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

  Future<bool> receiveWork(StageTransactionModel transaction) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(stageTransactionRepositoryProvider);
      await repository.receiveWork(transaction);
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
