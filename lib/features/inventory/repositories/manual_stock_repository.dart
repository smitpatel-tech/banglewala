import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/supabase_constants.dart';
import '../models/manual_stock_model.dart';

class ManualStockRepository {
  ManualStockRepository(this._client);
  final SupabaseClient _client;

  /// Fetch all manual stock entries, newest first, joining design info.
  Future<List<ManualStockModel>> fetchAll() async {
    final data = await _client
        .from(SupabaseConstants.manualStockEntriesTable)
        .select('*, design:designs(id, name_en, design_number, photo_url)')
        .order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => ManualStockModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Insert a new manual stock entry and return the created record.
  Future<ManualStockModel> insert(ManualStockModel entry) async {
    final response = await _client
        .from(SupabaseConstants.manualStockEntriesTable)
        .insert(entry.toInsertMap())
        .select('*, design:designs(id, name_en, design_number, photo_url)')
        .single();

    return ManualStockModel.fromMap(response);
  }

  /// Delete a manual stock entry by id.
  Future<void> delete(String id) async {
    await _client
        .from(SupabaseConstants.manualStockEntriesTable)
        .delete()
        .eq('id', id);
  }

  /// Deduct [qty] jodis from a specific [size] in a manual stock entry.
  /// Uses a Postgres RPC so the update is atomic and safe from race conditions.
  Future<void> deductStock({
    required String id,
    required String size,
    required double qty,
  }) async {
    await _client.rpc('deduct_manual_stock', params: {
      'p_entry_id': id,
      'p_size': size,
      'p_qty': qty,
    });
  }
}

final manualStockRepositoryProvider = Provider<ManualStockRepository>((ref) {
  return ManualStockRepository(Supabase.instance.client);
});
