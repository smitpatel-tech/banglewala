import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../../shared/models/stage_transaction_model.dart';

class StageTransactionRepository {
  StageTransactionRepository(this._client);

  final SupabaseClient _client;

  /// Fetch all transactions for a worker, joined with worker name.
  Future<List<StageTransactionModel>> fetchByWorker(
    String workerId, {
    int limit = 50,
  }) async {
    final data = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name)')
        .eq('worker_id', workerId)
        .order('transaction_date', ascending: false)
        .limit(limit);

    return (data as List<dynamic>)
        .map((e) => StageTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetch all transactions (paginated), with worker name joined.
  Future<List<StageTransactionModel>> fetchAll({
    String? stage,
    String? transactionType,
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 100,
    int offset = 0,
  }) async {
    var query = _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name)');

    if (stage != null) query = query.eq('stage', stage);
    if (transactionType != null) {
      query = query.eq('transaction_type', transactionType);
    }
    if (fromDate != null) {
      query = query.gte('transaction_date', fromDate.toIso8601String());
    }
    if (toDate != null) {
      query = query.lte('transaction_date', toDate.toIso8601String());
    }

    final data = await query
        .order('transaction_date', ascending: false)
        .range(offset, offset + limit - 1);
    return (data as List<dynamic>)
        .map((e) => StageTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetch unpaid transactions for a specific worker.
  Future<List<StageTransactionModel>> fetchUnpaid(String workerId) async {
    final data = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name)')
        .eq('worker_id', workerId)
        .eq('transaction_type', 'receive')
        .eq('is_paid', false)
        .order('transaction_date', ascending: false);

    return (data as List<dynamic>)
        .map((e) => StageTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Record a Give Work transaction.
  Future<StageTransactionModel> giveWork(
      StageTransactionModel transaction) async {
    final response = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .insert(transaction.toInsertMap())
        .select('*, workers(name)')
        .single();

    return StageTransactionModel.fromMap(response);
  }

  /// Record a Receive Work transaction.
  Future<StageTransactionModel> receiveWork(
      StageTransactionModel transaction) async {
    final response = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .insert(transaction.toInsertMap())
        .select('*, workers(name)')
        .single();

    return StageTransactionModel.fromMap(response);
  }

  /// Mark transactions as paid.
  Future<void> markAsPaid(List<String> transactionIds) async {
    await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .update({'is_paid': true})
        .inFilter('id', transactionIds);
  }

  /// Get summary stats for the manufacturing dashboard.
  Future<Map<String, dynamic>> fetchDashboardStats() async {
    final today = DateTime.now();
    final startOfMonth = DateTime(today.year, today.month, 1);

    // Fetch this month's give transactions grouped by stage
    final gives = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('stage, weight_given, jodi_given')
        .eq('transaction_type', 'give')
        .gte('transaction_date', startOfMonth.toIso8601String());

    // Fetch this month's receive transactions
    final receives = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('stage, weight_received, jodi_received, amount_payable, is_paid')
        .eq('transaction_type', 'receive')
        .gte('transaction_date', startOfMonth.toIso8601String());

    double totalPayable = 0;
    double totalPaid = 0;

    for (final r in receives as List<dynamic>) {
      final amt = (r['amount_payable'] as num?)?.toDouble() ?? 0;
      totalPayable += amt;
      if (r['is_paid'] == true) totalPayable += amt;
    }

    // Unpaid amount
    final unpaid = totalPayable - totalPaid;

    return {
      'givesThisMonth': (gives as List<dynamic>).length,
      'receivesThisMonth': (receives).length,
      'totalPayableThisMonth': totalPayable,
      'unpaidAmount': unpaid,
    };
  }
}
