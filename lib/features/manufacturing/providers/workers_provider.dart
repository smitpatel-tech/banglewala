import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/worker_model.dart';
import '../repositories/workers_repository.dart';

// ---------------------------------------------------------------------------
// Repository Provider
// ---------------------------------------------------------------------------

final workersRepositoryProvider = Provider<WorkersRepository>((ref) {
  return WorkersRepository(SupabaseService.client);
});

// ---------------------------------------------------------------------------
// Read Providers
// ---------------------------------------------------------------------------

/// Fetches all active workers.
final workersProvider = FutureProvider<List<WorkerModel>>((ref) async {
  final repository = ref.watch(workersRepositoryProvider);
  return repository.fetchWorkers(activeOnly: true);
});

/// Fetches a single worker by ID.
final workerProvider = FutureProvider.family<WorkerModel?, String>((ref, id) async {
  final repository = ref.watch(workersRepositoryProvider);
  return repository.fetchWorkerById(id);
});

/// Fetches workers filtered by a specific stage.
final workersByStageProvider =
    FutureProvider.family<List<WorkerModel>, String>((ref, stage) async {
  final repository = ref.watch(workersRepositoryProvider);
  return repository.fetchWorkersByType(stage);
});

// ---------------------------------------------------------------------------
// Action State
// ---------------------------------------------------------------------------

/// Holds the state of a worker mutation (create / update / deactivate).
class WorkerActionState {
  const WorkerActionState({
    this.isLoading = false,
    this.error,
  });

  final bool isLoading;
  final Object? error;
}

// ---------------------------------------------------------------------------
// Notifier (Riverpod 2.0)
// ---------------------------------------------------------------------------

class WorkerActionNotifier extends Notifier<WorkerActionState> {
  @override
  WorkerActionState build() => const WorkerActionState();

  WorkersRepository get _repository => ref.read(workersRepositoryProvider);

  Future<bool> createWorker(WorkerModel worker) async {
    state = const WorkerActionState(isLoading: true);
    try {
      await _repository.createWorker(worker);
      state = const WorkerActionState();
      return true;
    } catch (e) {
      state = WorkerActionState(error: e);
      return false;
    }
  }

  Future<bool> updateWorker(WorkerModel worker) async {
    state = const WorkerActionState(isLoading: true);
    try {
      await _repository.updateWorker(worker);
      state = const WorkerActionState();
      return true;
    } catch (e) {
      state = WorkerActionState(error: e);
      return false;
    }
  }

  Future<bool> deactivateWorker(String id) async {
    state = const WorkerActionState(isLoading: true);
    try {
      await _repository.deactivateWorker(id);
      state = const WorkerActionState();
      return true;
    } catch (e) {
      state = WorkerActionState(error: e);
      return false;
    }
  }
}

final workerActionProvider =
    NotifierProvider<WorkerActionNotifier, WorkerActionState>(
  WorkerActionNotifier.new,
);
