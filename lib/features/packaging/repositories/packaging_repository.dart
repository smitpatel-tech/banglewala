import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/supabase_constants.dart';
import '../../../shared/models/worker_model.dart';
import '../models/packaging_type_model.dart';
import '../models/batch_packaging_entry_model.dart';

class PackagingRepository {
  PackagingRepository(this._client);

  final SupabaseClient _client;

  // ── Packaging Types ─────────────────────────────────────────────────────────

  Future<List<PackagingTypeModel>> fetchPackagingTypes({
    bool activeOnly = true,
  }) async {
    var query = _client
        .from(SupabaseConstants.packagingTypesTable)
        .select();
    if (activeOnly) {
      query = query.eq('is_active', true);
    }
    final data = await query.order('name');
    return (data as List<dynamic>)
        .map((e) => PackagingTypeModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<PackagingTypeModel> createPackagingType(PackagingTypeModel type) async {
    final response = await _client
        .from(SupabaseConstants.packagingTypesTable)
        .insert(type.toInsertMap())
        .select()
        .single();
    return PackagingTypeModel.fromMap(response);
  }

  Future<PackagingTypeModel> updatePackagingType(PackagingTypeModel type) async {
    final response = await _client
        .from(SupabaseConstants.packagingTypesTable)
        .update(type.toUpdateMap())
        .eq('id', type.id)
        .select()
        .single();
    return PackagingTypeModel.fromMap(response);
  }

  Future<void> deactivatePackagingType(String id) async {
    await _client
        .from(SupabaseConstants.packagingTypesTable)
        .update({'is_active': false, 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', id);
  }

  // ── Packaging Workers ───────────────────────────────────────────────────────

  /// Fetch workers that can do packaging work (worker_type = 'packaging').
  Future<List<WorkerModel>> fetchPackagingWorkers() async {
    final data = await _client
        .from(SupabaseConstants.workersTable)
        .select()
        .eq('worker_type', 'packaging')
        .order('name');
    return (data as List<dynamic>)
        .map((e) => WorkerModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  // ── Batch Packaging Entries ─────────────────────────────────────────────────

  /// Fetch all packaging entries for a given batch.
  Future<List<BatchPackagingEntryModel>> fetchEntriesForBatch(
    String masterBatchId,
  ) async {
    final data = await _client
        .from(SupabaseConstants.batchPackagingEntriesTable)
        .select('*, packaging_type:packaging_types(name)')
        .eq('master_batch_id', masterBatchId)
        .order('created_at');
    return (data as List<dynamic>)
        .map((e) => BatchPackagingEntryModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetch all packaging entries (for "Packed" list / history tab).
  Future<List<BatchPackagingEntryModel>> fetchAllEntries() async {
    final data = await _client
        .from(SupabaseConstants.batchPackagingEntriesTable)
        .select('*, packaging_type:packaging_types(name)')
        .order('created_at', ascending: false);
    return (data as List<dynamic>)
        .map((e) => BatchPackagingEntryModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Starts packaging using the start_packaging RPC
  Future<void> startPackaging({
    required String masterBatchId,
    required String sourceMenaId,
    required String? workerId,
    required String userId,
    required DateTime date,
    required List<BatchPackagingEntryModel> entries,
  }) async {
    final entriesJson = entries.map((e) => e.toInsertMap()).toList();
    await _client.rpc('start_packaging', params: {
      'p_master_batch_id': masterBatchId,
      'p_source_mena_id': sourceMenaId,
      'p_worker_id': workerId,
      'p_user_id': userId,
      'p_date': date.toIso8601String().substring(0, 10),
      'p_entries': entriesJson,
    });
  }

  /// Completes packaging using the complete_packaging RPC
  Future<void> completePackaging({
    required String packTxId,
    required double totalRejectionWeight,
    required Map<String, int> sizeRejectionJodi,
    required DateTime date,
    required List<Map<String, dynamic>> entriesData,
  }) async {
    await _client.rpc('complete_packaging', params: {
      'p_pack_tx_id': packTxId,
      'p_total_rejection_weight': totalRejectionWeight,
      'p_size_rejection_jodi': sizeRejectionJodi,
      'p_date': date.toIso8601String(),
      'p_entries': entriesData,
    });
  }

  /// Cancels an active packaging task and deletes its entries using cancel_packaging RPC
  Future<void> cancelPackaging({
    required String packTxId,
    required String userId,
    required List<String> entryIds,
  }) async {
    await _client.rpc('cancel_packaging', params: {
      'p_pack_tx_id': packTxId,
      'p_user_id': userId,
      'p_entry_ids': entryIds,
    });
  }

  /// Get total packaged + rejected jodis for a batch (sum across all entries).
  Future<Map<String, double>> fetchPackagingSummaryForBatch(
    String masterBatchId,
  ) async {
    final data = await _client
        .from(SupabaseConstants.batchPackagingEntriesTable)
        .select('total_jodis_packaged, total_jodis_rejected')
        .eq('master_batch_id', masterBatchId);

    double totalPackaged = 0;
    double totalRejected = 0;
    for (final row in (data as List<dynamic>)) {
      totalPackaged += _toDouble(row['total_jodis_packaged']);
      totalRejected += _toDouble(row['total_jodis_rejected']);
    }
    return {
      'total_packaged': totalPackaged,
      'total_rejected': totalRejected,
    };
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }

  /// Moves a batch to inventory by calling the move_batch_to_inventory RPC.
  /// This is called explicitly when the user clicks "Move to Stock" after
  /// partial packaging is complete.
  Future<void> moveToInventory(List<String> menaEntryIds) async {
    if (menaEntryIds.isEmpty) {
      throw Exception('No mena entries to update');
    }
    await _client.rpc('move_batch_to_inventory', params: {
      'p_mena_entry_ids': menaEntryIds,
    });
  }
}

