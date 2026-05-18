import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../../shared/models/worker_model.dart';

class WorkersRepository {
  WorkersRepository(this._client);

  final SupabaseClient _client;

  /// Fetch all active workers, ordered by name.
  Future<List<WorkerModel>> fetchWorkers({bool activeOnly = true}) async {
    var query = _client
        .from(SupabaseConstants.workersTable)
        .select();

    if (activeOnly) {
      query = query.eq('is_active', true);
    }

    final data = await query.order('name');
    return (data as List<dynamic>)
        .map((e) => WorkerModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetch workers filtered by type (stage).
  Future<List<WorkerModel>> fetchWorkersByType(String workerType) async {
    final data = await _client
        .from(SupabaseConstants.workersTable)
        .select()
        .eq('worker_type', workerType)
        .eq('is_active', true)
        .order('name');

    return (data as List<dynamic>)
        .map((e) => WorkerModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetch a single worker by ID.
  Future<WorkerModel?> fetchWorkerById(String id) async {
    final data = await _client
        .from(SupabaseConstants.workersTable)
        .select()
        .eq('id', id)
        .maybeSingle();

    if (data == null) return null;
    return WorkerModel.fromMap(data);
  }

  /// Insert a new worker. Returns the created record.
  Future<WorkerModel> createWorker(WorkerModel worker) async {
    final response = await _client
        .from(SupabaseConstants.workersTable)
        .insert(worker.toInsertMap())
        .select()
        .single();

    return WorkerModel.fromMap(response);
  }

  /// Update an existing worker.
  Future<WorkerModel> updateWorker(WorkerModel worker) async {
    final response = await _client
        .from(SupabaseConstants.workersTable)
        .update(worker.toUpdateMap())
        .eq('id', worker.id)
        .select()
        .single();

    return WorkerModel.fromMap(response);
  }

  /// Soft-delete by setting is_active = false.
  Future<void> deactivateWorker(String id) async {
    await _client.from(SupabaseConstants.workersTable).update({
      'is_active': false,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }
}
