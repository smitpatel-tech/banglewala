import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bangle_erp/shared/models/metal_purchase_model.dart';
import 'package:bangle_erp/shared/models/karigar_metal_given_model.dart';
import 'package:bangle_erp/shared/models/metal_ledger_model.dart';
import 'package:bangle_erp/shared/models/scrap_log_model.dart';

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

  Future<List<Map<String, dynamic>>> getIssuesForPurchase(String purchaseId) async {
    final response = await _supabase
        .from('karigar_metal_given')
        .select('*, workers(name)')
        .eq('purchase_ref_id', purchaseId)
        .order('date', ascending: false);

    return List<Map<String, dynamic>>.from(response as List);
  }

  Future<void> issueMetalToKarigar(KarigarMetalGivenModel issueRecord) async {
    await _supabase.rpc('issue_metal_to_karigar', params: {
      'p_id': issueRecord.id,
      'p_worker_id': issueRecord.workerId,
      'p_date': issueRecord.date.toIso8601String().substring(0, 10),
      'p_weight_kg': issueRecord.weightKg,
      'p_purchase_ref_id': issueRecord.purchaseRefId,
      'p_notes': issueRecord.notes,
      'p_created_by': issueRecord.createdBy,
    });
  }

  Future<List<MetalLedgerEntry>> getKarigarMetalLedger(String workerId) async {
    // 1. Fetch metal issued to karigar (Credits)
    final issuesResponse = await _supabase
        .from('karigar_metal_given')
        .select()
        .eq('worker_id', workerId);

    // 2. Fetch raw bangles work given (Debits) - excluding cancelled tasks
    final workGivenResponse = await _supabase
        .from('stage_transactions')
        .select('id, transaction_date, weight_given, notes, designs(design_number, name_en)')
        .eq('worker_id', workerId)
        .eq('stage', 'raw_bangles')
        .eq('transaction_type', 'give')
        .neq('status', 'cancelled');

    final List<MetalLedgerEntry> ledger = [];

    // Parse issues
    for (final issue in (issuesResponse as List)) {
      ledger.add(MetalLedgerEntry(
        id: issue['id'] as String,
        date: DateTime.parse(issue['date'] as String),
        weightKg: double.parse(issue['weight_kg'].toString()),
        isCredit: true,
        description: 'Metal Issued',
        notes: issue['notes'] as String?,
      ));
    }

    // Parse debits (from work given)
    for (final work in (workGivenResponse as List)) {
      final designNumber = work['designs']?['design_number'] as String?;
      final designName = work['designs']?['name_en'] as String?;
      final designStr = [designNumber, designName].where((s) => s != null && s.isNotEmpty).join(' - ');
      final desc = designStr.isNotEmpty ? 'Batch Given ($designStr)' : 'Batch Given';

      ledger.add(MetalLedgerEntry(
        id: work['id'] as String,
        date: DateTime.parse(work['transaction_date'] as String),
        weightKg: ((work['weight_given'] as num?)?.toDouble() ?? 0.0) / 1000.0, // convert grams to kg
        isCredit: false,
        description: desc,
        notes: work['notes'] as String?,
      ));
    }

    // Sort by date descending
    ledger.sort((a, b) => b.date.compareTo(a.date));

    return ledger;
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

  Future<List<ScrapLogModel>> fetchScrapLogs() async {
    final response = await _supabase
        .from('scrap_log')
        .select('*, designs(name_en, design_number, photo_url)')
        .order('date', ascending: false);
    return (response as List)
        .map((e) => ScrapLogModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }
}
