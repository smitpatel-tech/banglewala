import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bangle_erp/shared/models/metal_purchase_model.dart';
import 'package:bangle_erp/shared/models/karigar_metal_given_model.dart';

class MetalManagementRepository {
  final SupabaseClient _supabase;

  MetalManagementRepository({required SupabaseClient supabase})
      : _supabase = supabase;

  Future<void> addMetalPurchase(MetalPurchaseModel purchase) async {
    await _supabase.from('metal_purchases').insert(purchase.toInsertMap());
  }

  Future<List<MetalPurchaseModel>> getMetalPurchases() async {
    final response = await _supabase
        .from('metal_purchases')
        .select()
        .order('date', ascending: false);

    return (response as List)
        .map((e) => MetalPurchaseModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> issueMetalToKarigar(KarigarMetalGivenModel issueRecord) async {
    await _supabase
        .from('karigar_metal_given')
        .insert(issueRecord.toInsertMap());
  }

  Future<List<KarigarMetalGivenModel>> getKarigarMetalLedger(String workerId) async {
    final response = await _supabase
        .from('karigar_metal_given')
        .select()
        .eq('worker_id', workerId)
        .order('date', ascending: false);

    return (response as List)
        .map((e) => KarigarMetalGivenModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<double> fetchKarigarMetalBalance(String workerId) async {
    final response = await _supabase.rpc(
      'get_karigar_metal_balance',
      params: {'p_worker_id': workerId},
    );
    return double.tryParse(response.toString()) ?? 0.0;
  }

  /// Fetches total grams of metal currently IN PROCESSING (give work done, not yet received).
  Future<double> fetchKarigarMetalInProcessing(String workerId) async {
    final response = await _supabase
        .from('stage_transactions')
        .select('weight_given')
        .eq('worker_id', workerId)
        .eq('stage', 'raw_bangles')
        .eq('transaction_type', 'give');

    double totalGrams = 0.0;
    for (final row in response as List) {
      totalGrams += (row['weight_given'] as num?)?.toDouble() ?? 0.0;
    }
    return totalGrams / 1000.0; // convert to kg
  }

  /// Cancels a "give" stage transaction by marking its status as 'cancelled'.
  /// This causes the metal to reappear in the karigar's available balance automatically
  /// (once the SQL function get_karigar_metal_balance is updated to ignore cancelled rows).
  Future<void> cancelGiveWork(String transactionId) async {
    await _supabase
        .from('stage_transactions')
        .update({'status': 'cancelled'})
        .eq('id', transactionId);
  }
}
