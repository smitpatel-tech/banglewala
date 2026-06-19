import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/worker_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../models/gold_models.dart';
import '../repositories/gold_repository.dart';
import '../utils/gold_calculations.dart';
import '../../mena/providers/mena_providers.dart';
import '../../manufacturing/providers/metal_management_provider.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final goldRepositoryProvider = Provider<GoldRepository>((ref) {
  return GoldRepository(SupabaseService.client);
});

// ── Workers ───────────────────────────────────────────────────────────────────

final goldWorkersProvider = FutureProvider<List<WorkerModel>>((ref) async {
  return ref.watch(goldRepositoryProvider).fetchGoldWorkers(activeOnly: true);
});

final goldWorkerProvider =
    FutureProvider.family<WorkerModel?, String>((ref, id) async {
  return ref.watch(goldRepositoryProvider).fetchWorkerById(id);
});

// ── Batch Summaries ───────────────────────────────────────────────────────────

final goldBatchSummariesProvider =
    FutureProvider<List<GoldBatchSummary>>((ref) async {
  return ref.watch(goldRepositoryProvider).fetchBatchSummaries();
});

// ── Assignments ───────────────────────────────────────────────────────────────

final goldActiveAssignmentsProvider =
    FutureProvider<List<GoldTransactionModel>>((ref) async {
  return ref.watch(goldRepositoryProvider).fetchAssignments(status: 'active');
});

final goldCompletedAssignmentsProvider =
    FutureProvider<List<GoldTransactionModel>>((ref) async {
  return ref.watch(goldRepositoryProvider).fetchAssignments(status: 'completed');
});

final goldCancelledAssignmentsProvider =
    FutureProvider<List<GoldTransactionModel>>((ref) async {
  return ref.watch(goldRepositoryProvider).fetchAssignments(status: 'cancelled');
});

/// Active assignments for a specific karigar (used in receive-work dropdown).
final goldActiveAssignmentsForWorkerProvider =
    FutureProvider.family<List<GoldTransactionModel>, String>(
        (ref, workerId) async {
  return ref
      .watch(goldRepositoryProvider)
      .fetchActiveAssignmentsForWorker(workerId);
});

// ── Hisab ─────────────────────────────────────────────────────────────────────

final goldHisabSummariesProvider =
    FutureProvider.family<List<GoldHisabSummary>, String>(
        (ref, hisabMonth) async {
  return ref.watch(goldRepositoryProvider).fetchHisabSummaries(hisabMonth);
});

typedef GoldHisabDetailKey = ({String workerId, String hisabMonth});

final goldHisabDetailProvider =
    FutureProvider.family<List<GoldTransactionModel>, GoldHisabDetailKey>(
        (ref, key) async {
  return ref.watch(goldRepositoryProvider).fetchWorkerHisabDetail(
        workerId: key.workerId,
        hisabMonth: key.hisabMonth,
      );
});

// ── Action Notifiers ──────────────────────────────────────────────────────────

/// Shared action state for mutations.
class GoldActionState {
  const GoldActionState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

// ── Give Work Notifier ────────────────────────────────────────────────────────

class GoldGiveWorkNotifier extends Notifier<GoldActionState> {
  @override
  GoldActionState build() => const GoldActionState();

  Future<bool> giveWork(GoldTransactionModel tx) async {
    state = const GoldActionState(isLoading: true);
    try {
      await ref.read(goldRepositoryProvider).giveWork(tx);
      _invalidateAll();
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }

  void _invalidateAll() {
    ref.invalidate(goldBatchSummariesProvider);
    ref.invalidate(goldActiveAssignmentsProvider);
    ref.invalidate(goldActiveAssignmentsForWorkerProvider);
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
  }
}

final goldGiveWorkProvider =
    NotifierProvider<GoldGiveWorkNotifier, GoldActionState>(
        GoldGiveWorkNotifier.new);

// ── Receive Work Notifier ─────────────────────────────────────────────────────

class GoldReceiveWorkNotifier extends Notifier<GoldActionState> {
  @override
  GoldActionState build() => const GoldActionState();

  Future<bool> receiveWork({
    required String giveTxId,
    required String workerId,
    required double receivedWeightGrams,
    required int rejectionBangles,
    required double rejectionWeightGrams,
    required Map<String, int> sizeRejectionJodi,
    required Map<String, int> sizeRejectionBangles,
    required double rate,
    required double amountPayable,
    required DateTime receiveDate,
    required String? notes,
    required String userId,
    required String? targetStage,
  }) async {
    state = const GoldActionState(isLoading: true);
    try {
      final hisabMonth = toHisabMonth(receiveDate);
      await ref.read(goldRepositoryProvider).receiveWork(
            giveTxId: giveTxId,
            receivedWeightGrams: receivedWeightGrams,
            rejectionBangles: rejectionBangles,
            rejectionWeightGrams: rejectionWeightGrams,
            sizeRejectionJodi: sizeRejectionJodi,
            sizeRejectionBangles: sizeRejectionBangles,
            rate: rate,
            amountPayable: amountPayable,
            receiveDate: receiveDate,
            hisabMonth: hisabMonth,
            notes: notes,
            userId: userId,
            targetStage: targetStage,
          );
      _invalidateAll(workerId, hisabMonth);
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }

  void _invalidateAll(String workerId, String hisabMonth) {
    ref.invalidate(goldBatchSummariesProvider);
    ref.invalidate(goldActiveAssignmentsProvider);
    ref.invalidate(goldCompletedAssignmentsProvider);
    ref.invalidate(goldActiveAssignmentsForWorkerProvider(workerId));
    ref.invalidate(goldHisabSummariesProvider(hisabMonth));
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
    ref.invalidate(menaBatchSummariesProvider);
    ref.invalidate(scrapLogsProvider);
  }
}

final goldReceiveWorkProvider =
    NotifierProvider<GoldReceiveWorkNotifier, GoldActionState>(
        GoldReceiveWorkNotifier.new);

// ── Cancel Assignment Notifier ────────────────────────────────────────────────

class GoldCancelNotifier extends Notifier<GoldActionState> {
  @override
  GoldActionState build() => const GoldActionState();

  Future<bool> cancel(String giveTxId, String userId) async {
    state = const GoldActionState(isLoading: true);
    try {
      await ref
          .read(goldRepositoryProvider)
          .cancelAssignment(giveTxId, userId);
      ref.invalidate(goldActiveAssignmentsProvider);
      ref.invalidate(goldCancelledAssignmentsProvider);
      ref.invalidate(goldBatchSummariesProvider);
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }
}

final goldCancelProvider =
    NotifierProvider<GoldCancelNotifier, GoldActionState>(
        GoldCancelNotifier.new);

// ── Worker Action Notifier ────────────────────────────────────────────────────

class GoldWorkerActionNotifier extends Notifier<GoldActionState> {
  @override
  GoldActionState build() => const GoldActionState();

  Future<bool> createWorker(WorkerModel worker) async {
    state = const GoldActionState(isLoading: true);
    try {
      await ref.read(goldRepositoryProvider).createGoldWorker(worker);
      ref.invalidate(goldWorkersProvider);
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }

  Future<bool> updateWorker(WorkerModel worker) async {
    state = const GoldActionState(isLoading: true);
    try {
      await ref.read(goldRepositoryProvider).updateGoldWorker(worker);
      ref.invalidate(goldWorkersProvider);
      ref.invalidate(goldWorkerProvider(worker.id));
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }
}

final goldWorkerActionProvider =
    NotifierProvider<GoldWorkerActionNotifier, GoldActionState>(
        GoldWorkerActionNotifier.new);

// ── Settle Month Notifier ─────────────────────────────────────────────────────

class GoldSettleNotifier extends Notifier<GoldActionState> {
  @override
  GoldActionState build() => const GoldActionState();

  Future<bool> settle({
    required String workerId,
    required String hisabMonth,
    required double amountPaid,
    required String? paymentMode,
    required String? reference,
    required String userId,
  }) async {
    state = const GoldActionState(isLoading: true);
    try {
      await ref.read(goldRepositoryProvider).settleMonth(
            workerId: workerId,
            hisabMonth: hisabMonth,
            amountPaid: amountPaid,
            paymentMode: paymentMode,
            reference: reference,
            userId: userId,
          );
      ref.invalidate(goldHisabSummariesProvider(hisabMonth));
      ref.invalidate(goldHisabDetailProvider(
          (workerId: workerId, hisabMonth: hisabMonth)));
      state = const GoldActionState();
      return true;
    } catch (e) {
      state = GoldActionState(error: e);
      return false;
    }
  }
}

final goldSettleProvider =
    NotifierProvider<GoldSettleNotifier, GoldActionState>(
        GoldSettleNotifier.new);
