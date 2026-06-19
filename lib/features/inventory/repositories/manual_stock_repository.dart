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

  /// Deduct jodis from a factory batch stock by recording a batch_sale.
  Future<void> deductBatchStock({
    required String masterBatchId,
    required String invoiceId,
    required String size,
    required double jodiCount,
    required String userId,
  }) async {
    await _client.rpc('deduct_batch_stock', params: {
      'p_master_batch_id': masterBatchId,
      'p_invoice_id': invoiceId,
      'p_size': size,
      'p_jodi_count': jodiCount,
      'p_user_id': userId,
    });
  }

  /// Record a manual stock sale non-destructively.
  /// The sale is linked to [invoiceId] via ON DELETE CASCADE so that
  /// deleting the invoice automatically restores the stock.
  Future<void> recordManualStockSale({
    required String manualStockId,
    required String invoiceId,
    required String size,
    required double jodiCount,
    required String userId,
  }) async {
    await _client.rpc('record_manual_stock_sale', params: {
      'p_manual_stock_id': manualStockId,
      'p_invoice_id': invoiceId,
      'p_size': size,
      'p_jodi_count': jodiCount,
      'p_user_id': userId,
    });
  }

  /// Fetch all batch_sales records, keyed by master_batch_id.
  /// Returns a map: { masterBatchId → { size → totalSoldJodis } }
  Future<Map<String, Map<String, double>>> fetchBatchSales() async {
    final data = await _client
        .from('batch_sales')
        .select('master_batch_id, size, jodi_count');

    final result = <String, Map<String, double>>{};
    for (final row in data as List<dynamic>) {
      final batchId = row['master_batch_id'] as String;
      final size    = row['size'] as String;
      final qty     = (row['jodi_count'] as num).toDouble();
      result.putIfAbsent(batchId, () => {});
      result[batchId]![size] = (result[batchId]![size] ?? 0) + qty;
    }
    return result;
  }

  /// Fetch all manual_stock_sales records, keyed by manual_stock_id.
  /// Returns a map: { manualStockId → { size → totalSoldJodis } }
  Future<Map<String, Map<String, double>>> fetchManualStockSales() async {
    final data = await _client
        .from('manual_stock_sales')
        .select('manual_stock_id, size, jodi_count');

    final result = <String, Map<String, double>>{};
    for (final row in data as List<dynamic>) {
      final stockId = row['manual_stock_id'] as String;
      final size    = row['size'] as String;
      final qty     = (row['jodi_count'] as num).toDouble();
      result.putIfAbsent(stockId, () => {});
      result[stockId]![size] = (result[stockId]![size] ?? 0) + qty;
    }
    return result;
  }
}

final manualStockRepositoryProvider = Provider<ManualStockRepository>((ref) {
  return ManualStockRepository(Supabase.instance.client);
});

