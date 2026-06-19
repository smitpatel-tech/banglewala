import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/worker_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../../manufacturing/providers/metal_management_provider.dart';
import '../models/polish_models.dart';
import '../repositories/polish_repository.dart';
import '../utils/polish_calculations.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final polishRepositoryProvider = Provider<PolishRepository>((ref) {
  return PolishRepository(SupabaseService.client);
});

// ── Workers ───────────────────────────────────────────────────────────────────

final polishWorkersProvider = FutureProvider<List<WorkerModel>>((ref) async {
  return ref.watch(polishRepositoryProvider).fetchPolishWorkers(activeOnly: true);
});

final polishWorkerProvider =
    FutureProvider.family<WorkerModel?, String>((ref, id) async {
  return ref.watch(polishRepositoryProvider).fetchWorkerById(id);
});

// ── Batch Summaries ───────────────────────────────────────────────────────────

final polishBatchSummariesProvider =
    FutureProvider<List<PolishBatchSummary>>((ref) async {
  return ref.watch(polishRepositoryProvider).fetchBatchSummaries();
});

// ── Assignments ───────────────────────────────────────────────────────────────

final polishActiveAssignmentsProvider =
    FutureProvider<List<PolishTransactionModel>>((ref) async {
  return ref.watch(polishRepositoryProvider).fetchAssignments(status: 'active');
});

final polishCompletedAssignmentsProvider =
    FutureProvider<List<PolishTransactionModel>>((ref) async {
  return ref.watch(polishRepositoryProvider).fetchAssignments(status: 'completed');
});

final polishCancelledAssignmentsProvider =
    FutureProvider<List<PolishTransactionModel>>((ref) async {
  return ref.watch(polishRepositoryProvider).fetchAssignments(status: 'cancelled');
});

/// Active assignments for a specific karigar (used in receive-work dropdown).
final activeAssignmentsForWorkerProvider =
    FutureProvider.family<List<PolishTransactionModel>, String>(
        (ref, workerId) async {
  return ref
      .watch(polishRepositoryProvider)
      .fetchActiveAssignmentsForWorker(workerId);
});

/// All completed polish assignments with rejections (for Metal tab).
final polishRejectionsProvider =
    FutureProvider<List<PolishTransactionModel>>((ref) async {
  final filterMonth = ref.watch(metalPurchaseFilterMonthProvider);
  return ref.watch(polishRepositoryProvider).fetchPolishRejections(filterMonth: filterMonth);
});

// ── Hisab ─────────────────────────────────────────────────────────────────────

final polishHisabSummariesProvider =
    FutureProvider.family<List<PolishHisabSummary>, String>(
        (ref, hisabMonth) async {
  return ref.watch(polishRepositoryProvider).fetchHisabSummaries(hisabMonth);
});

typedef PolishHisabDetailKey = ({String workerId, String hisabMonth});

final polishHisabDetailProvider =
    FutureProvider.family<List<PolishTransactionModel>, PolishHisabDetailKey>(
        (ref, key) async {
  return ref.watch(polishRepositoryProvider).fetchWorkerHisabDetail(
        workerId: key.workerId,
        hisabMonth: key.hisabMonth,
      );
});

// ── Action Notifiers ──────────────────────────────────────────────────────────

/// Shared action state for mutations.
class PolishActionState {
  const PolishActionState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

// ── Give Work Notifier ────────────────────────────────────────────────────────

class PolishGiveWorkNotifier extends Notifier<PolishActionState> {
  @override
  PolishActionState build() => const PolishActionState();

  Future<bool> giveWork(PolishTransactionModel tx) async {
    state = const PolishActionState(isLoading: true);
    try {
      await ref.read(polishRepositoryProvider).giveWork(tx);
      _invalidateAll();
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }

  void _invalidateAll() {
    ref.invalidate(polishBatchSummariesProvider);
    ref.invalidate(polishActiveAssignmentsProvider);
    ref.invalidate(activeAssignmentsForWorkerProvider);
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
  }
}

final polishGiveWorkProvider =
    NotifierProvider<PolishGiveWorkNotifier, PolishActionState>(
        PolishGiveWorkNotifier.new);

// ── Receive Work Notifier ─────────────────────────────────────────────────────

class PolishReceiveWorkNotifier extends Notifier<PolishActionState> {
  @override
  PolishActionState build() => const PolishActionState();

  Future<bool> receiveWork({
    required String giveTxId,
    required String workerId,
    required double receivedWeightGrams,
    required double setsReceived,
    required int rejectionBangles,
    required double rejectionWeightGrams,
    required Map<String, int> sizeRejectionJodi,
    required Map<String, int> sizeRejectionBangles,
    required double rate,
    required double amountPayable,
    required DateTime receiveDate,
    required String? notes,
    required String userId,
  }) async {
    state = const PolishActionState(isLoading: true);
    try {
      final hisabMonth = toHisabMonth(receiveDate);
      await ref.read(polishRepositoryProvider).receiveWork(
            giveTxId: giveTxId,
            receivedWeightGrams: receivedWeightGrams,
            setsReceived: setsReceived,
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
          );
      _invalidateAll(workerId, hisabMonth);
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }

  void _invalidateAll(String workerId, String hisabMonth) {
    ref.invalidate(polishBatchSummariesProvider);
    ref.invalidate(polishActiveAssignmentsProvider);
    ref.invalidate(polishCompletedAssignmentsProvider);
    ref.invalidate(activeAssignmentsForWorkerProvider(workerId));
    ref.invalidate(polishHisabSummariesProvider(hisabMonth));
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
  }
}

final polishReceiveWorkProvider =
    NotifierProvider<PolishReceiveWorkNotifier, PolishActionState>(
        PolishReceiveWorkNotifier.new);

// ── Cancel Assignment Notifier ────────────────────────────────────────────────

class PolishCancelNotifier extends Notifier<PolishActionState> {
  @override
  PolishActionState build() => const PolishActionState();

  Future<bool> cancel(String giveTxId, String userId) async {
    state = const PolishActionState(isLoading: true);
    try {
      await ref
          .read(polishRepositoryProvider)
          .cancelAssignment(giveTxId, userId);
      ref.invalidate(polishActiveAssignmentsProvider);
      ref.invalidate(polishCancelledAssignmentsProvider);
      ref.invalidate(polishBatchSummariesProvider);
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }
}

final polishCancelProvider =
    NotifierProvider<PolishCancelNotifier, PolishActionState>(
        PolishCancelNotifier.new);

// ── Worker Action Notifier ────────────────────────────────────────────────────

class PolishWorkerActionNotifier extends Notifier<PolishActionState> {
  @override
  PolishActionState build() => const PolishActionState();

  Future<bool> createWorker(WorkerModel worker) async {
    state = const PolishActionState(isLoading: true);
    try {
      await ref.read(polishRepositoryProvider).createPolishWorker(worker);
      ref.invalidate(polishWorkersProvider);
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }

  Future<bool> updateWorker(WorkerModel worker) async {
    state = const PolishActionState(isLoading: true);
    try {
      await ref.read(polishRepositoryProvider).updatePolishWorker(worker);
      ref.invalidate(polishWorkersProvider);
      ref.invalidate(polishWorkerProvider(worker.id));
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }
}

final polishWorkerActionProvider =
    NotifierProvider<PolishWorkerActionNotifier, PolishActionState>(
        PolishWorkerActionNotifier.new);

// ── Settle Month Notifier ─────────────────────────────────────────────────────

class PolishSettleNotifier extends Notifier<PolishActionState> {
  @override
  PolishActionState build() => const PolishActionState();

  Future<bool> settle({
    required String workerId,
    required String hisabMonth,
    required double amountPaid,
    required String? paymentMode,
    required String? reference,
    required String userId,
  }) async {
    state = const PolishActionState(isLoading: true);
    try {
      await ref.read(polishRepositoryProvider).settleMonth(
            workerId: workerId,
            hisabMonth: hisabMonth,
            amountPaid: amountPaid,
            paymentMode: paymentMode,
            reference: reference,
            userId: userId,
          );
      ref.invalidate(polishHisabSummariesProvider(hisabMonth));
      ref.invalidate(polishHisabDetailProvider(
          (workerId: workerId, hisabMonth: hisabMonth)));
      state = const PolishActionState();
      return true;
    } catch (e) {
      state = PolishActionState(error: e);
      return false;
    }
  }
}

final polishSettleProvider =
    NotifierProvider<PolishSettleNotifier, PolishActionState>(
        PolishSettleNotifier.new);
