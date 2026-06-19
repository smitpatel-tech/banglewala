import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/worker_model.dart';
import '../../dashboard/providers/tracking_providers.dart';
import '../models/mena_models.dart';
import '../repositories/mena_repository.dart';
import '../utils/mena_calculations.dart';
import '../../manufacturing/providers/metal_management_provider.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final menaRepositoryProvider = Provider<MenaRepository>((ref) {
  return MenaRepository(SupabaseService.client);
});

// ── Workers ───────────────────────────────────────────────────────────────────

final menaWorkersProvider = FutureProvider<List<WorkerModel>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchMenaWorkers(activeOnly: true);
});

final menaWorkerProvider =
    FutureProvider.family<WorkerModel?, String>((ref, id) async {
  return ref.watch(menaRepositoryProvider).fetchWorkerById(id);
});

// ── Batch Summaries ───────────────────────────────────────────────────────────

final menaBatchSummariesProvider =
    FutureProvider<List<MenaBatchSummary>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchBatchSummaries();
});

// ── Assignments ───────────────────────────────────────────────────────────────

final menaActiveAssignmentsProvider =
    FutureProvider<List<MenaTransactionModel>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchAssignments(status: 'active');
});

final menaCompletedAssignmentsProvider =
    FutureProvider<List<MenaTransactionModel>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchAssignments(status: 'completed');
});

final menaCancelledAssignmentsProvider =
    FutureProvider<List<MenaTransactionModel>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchAssignments(status: 'cancelled');
});

/// Active assignments for a specific karigar (used in receive-work dropdown).
final activeAssignmentsForWorkerProvider =
    FutureProvider.family<List<MenaTransactionModel>, String>(
        (ref, workerId) async {
  return ref
      .watch(menaRepositoryProvider)
      .fetchActiveAssignmentsForWorker(workerId);
});

/// All completed mena assignments with rejections (for Metal tab).
final menaRejectionsProvider =
    FutureProvider<List<MenaTransactionModel>>((ref) async {
  return ref.watch(menaRepositoryProvider).fetchMenaRejections();
});

// ── Hisab ─────────────────────────────────────────────────────────────────────

final menaHisabSummariesProvider =
    FutureProvider.family<List<MenaHisabSummary>, String>(
        (ref, hisabMonth) async {
  return ref.watch(menaRepositoryProvider).fetchHisabSummaries(hisabMonth);
});

typedef MenaHisabDetailKey = ({String workerId, String hisabMonth});

final menaHisabDetailProvider =
    FutureProvider.family<List<MenaTransactionModel>, MenaHisabDetailKey>(
        (ref, key) async {
  return ref.watch(menaRepositoryProvider).fetchWorkerHisabDetail(
        workerId: key.workerId,
        hisabMonth: key.hisabMonth,
      );
});

// ── Action Notifiers ──────────────────────────────────────────────────────────

/// Shared action state for mutations.
class MenaActionState {
  const MenaActionState({this.isLoading = false, this.error});
  final bool isLoading;
  final Object? error;
}

// ── Give Work Notifier ────────────────────────────────────────────────────────

class MenaGiveWorkNotifier extends Notifier<MenaActionState> {
  @override
  MenaActionState build() => const MenaActionState();

  Future<bool> giveWork(MenaTransactionModel tx) async {
    state = const MenaActionState(isLoading: true);
    try {
      await ref.read(menaRepositoryProvider).giveWork(tx);
      _invalidateAll();
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }

  void _invalidateAll() {
    ref.invalidate(menaBatchSummariesProvider);
    ref.invalidate(menaActiveAssignmentsProvider);
    ref.invalidate(activeAssignmentsForWorkerProvider);
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
  }
}

final menaGiveWorkProvider =
    NotifierProvider<MenaGiveWorkNotifier, MenaActionState>(
        MenaGiveWorkNotifier.new);

// ── Receive Work Notifier ─────────────────────────────────────────────────────

class MenaReceiveWorkNotifier extends Notifier<MenaActionState> {
  @override
  MenaActionState build() => const MenaActionState();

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
    required String? targetStage,
  }) async {
    state = const MenaActionState(isLoading: true);
    try {
      final hisabMonth = toHisabMonth(receiveDate);
      await ref.read(menaRepositoryProvider).receiveWork(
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
            targetStage: targetStage,
          );
      _invalidateAll(workerId, hisabMonth);
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }

  void _invalidateAll(String workerId, String hisabMonth) {
    ref.invalidate(menaBatchSummariesProvider);
    ref.invalidate(menaActiveAssignmentsProvider);
    ref.invalidate(menaCompletedAssignmentsProvider);
    ref.invalidate(activeAssignmentsForWorkerProvider(workerId));
    ref.invalidate(menaHisabSummariesProvider(hisabMonth));
    ref.invalidate(activeBatchesProvider);
    ref.invalidate(completedBatchesProvider);
    ref.invalidate(scrapLogsProvider);
  }
}

final menaReceiveWorkProvider =
    NotifierProvider<MenaReceiveWorkNotifier, MenaActionState>(
        MenaReceiveWorkNotifier.new);

// ── Cancel Assignment Notifier ────────────────────────────────────────────────

class MenaCancelNotifier extends Notifier<MenaActionState> {
  @override
  MenaActionState build() => const MenaActionState();

  Future<bool> cancel(String giveTxId, String userId) async {
    state = const MenaActionState(isLoading: true);
    try {
      await ref
          .read(menaRepositoryProvider)
          .cancelAssignment(giveTxId, userId);
      ref.invalidate(menaActiveAssignmentsProvider);
      ref.invalidate(menaCancelledAssignmentsProvider);
      ref.invalidate(menaBatchSummariesProvider);
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }
}

final menaCancelProvider =
    NotifierProvider<MenaCancelNotifier, MenaActionState>(
        MenaCancelNotifier.new);

// ── Worker Action Notifier ────────────────────────────────────────────────────

class MenaWorkerActionNotifier extends Notifier<MenaActionState> {
  @override
  MenaActionState build() => const MenaActionState();

  Future<bool> createWorker(WorkerModel worker) async {
    state = const MenaActionState(isLoading: true);
    try {
      await ref.read(menaRepositoryProvider).createMenaWorker(worker);
      ref.invalidate(menaWorkersProvider);
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }

  Future<bool> updateWorker(WorkerModel worker) async {
    state = const MenaActionState(isLoading: true);
    try {
      await ref.read(menaRepositoryProvider).updateMenaWorker(worker);
      ref.invalidate(menaWorkersProvider);
      ref.invalidate(menaWorkerProvider(worker.id));
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }
}

final menaWorkerActionProvider =
    NotifierProvider<MenaWorkerActionNotifier, MenaActionState>(
        MenaWorkerActionNotifier.new);

// ── Settle Month Notifier ─────────────────────────────────────────────────────

class MenaSettleNotifier extends Notifier<MenaActionState> {
  @override
  MenaActionState build() => const MenaActionState();

  Future<bool> settle({
    required String workerId,
    required String hisabMonth,
    required double amountPaid,
    required String? paymentMode,
    required String? reference,
    required String userId,
  }) async {
    state = const MenaActionState(isLoading: true);
    try {
      await ref.read(menaRepositoryProvider).settleMonth(
            workerId: workerId,
            hisabMonth: hisabMonth,
            amountPaid: amountPaid,
            paymentMode: paymentMode,
            reference: reference,
            userId: userId,
          );
      ref.invalidate(menaHisabSummariesProvider(hisabMonth));
      ref.invalidate(menaHisabDetailProvider(
          (workerId: workerId, hisabMonth: hisabMonth)));
      state = const MenaActionState();
      return true;
    } catch (e) {
      state = MenaActionState(error: e);
      return false;
    }
  }
}

final menaSettleProvider =
    NotifierProvider<MenaSettleNotifier, MenaActionState>(
        MenaSettleNotifier.new);
