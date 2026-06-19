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
        .select('*, workers(name), designs(name_en, design_number, photo_url)')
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
    String? status,
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 100,
    int offset = 0,
  }) async {
    var query = _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name), designs(name_en, design_number, photo_url)');

    if (stage != null) query = query.eq('stage', stage);
    if (transactionType != null) {
      query = query.eq('transaction_type', transactionType);
    }
    if (status != null) {
      query = query.eq('status', status);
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
        .select('*, workers(name), designs(name_en, design_number, photo_url)')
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
        .select('*, workers(name), designs(name_en, design_number, photo_url)')
        .single();

    return StageTransactionModel.fromMap(response);
  }

  /// Fetch active (pending) give tasks for a specific worker — tasks where
  /// weight_received is still null (not yet received).
  Future<List<StageTransactionModel>> fetchActiveTasks(String workerId) async {
    final data = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name), designs(name_en, design_number, photo_url)')
        .eq('worker_id', workerId)
        .eq('transaction_type', 'give')
        .eq('status', 'active')
        .isFilter('weight_received', null)
        .order('transaction_date', ascending: false);

    return (data as List<dynamic>)
        .map((e) => StageTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Record a Receive Work transaction by UPDATING the existing give row.
  /// Preserves transaction_date (give date) and writes receive_date separately.
  Future<StageTransactionModel> receiveWork({
    required String transactionId,
    required double? weightReceived,
    required int? jodiReceived,
    required double? rate,
    required double? amountPayable,
    required String? notes,
    required DateTime receiveDate,
    Map<String, double> sizeWeightsReceived = const {},
    Map<String, double> sizeJodiReceived = const {},
  }) async {
    final updateData = <String, dynamic>{
      'status': 'completed',
      'weight_received': weightReceived,
      'jodi_received': jodiReceived,
      'rate': rate,
      'amount_payable': amountPayable,
      'notes': notes,
      'receive_date': receiveDate.toIso8601String(),
    };
    if (sizeWeightsReceived.isNotEmpty) {
      updateData['size_weights_received'] = sizeWeightsReceived;
    }
    if (sizeJodiReceived.isNotEmpty) {
      updateData['size_jodi_received'] = sizeJodiReceived;
    }

    final response = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .update(updateData)
        .eq('id', transactionId)
        .select('*, workers(name), designs(name_en, design_number, photo_url), size_weights_given, size_weights_received')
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

    // Fetch this month's receive (completed) transactions
    final receives = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('stage, weight_received, jodi_received, amount_payable, is_paid')
        .eq('status', 'completed')
        .gte('receive_date', startOfMonth.toIso8601String());

    double totalPayable = 0;
    double totalPaid = 0;

    for (final r in receives as List<dynamic>) {
      final amt = (r['amount_payable'] as num?)?.toDouble() ?? 0;
      totalPayable += amt;
      // BUG FIX: was incorrectly adding to totalPayable instead of totalPaid
      if (r['is_paid'] == true) totalPaid += amt;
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

  /// Fetch completed (received) transactions for a specific karigar and month
  /// for the Hisab booklet. Returns all transactions where receive_date falls
  /// within the given [year] and [month].
  Future<List<StageTransactionModel>> fetchHisab({
    required String workerId,
    required int year,
    required int month,
  }) async {
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month + 1, 1);

    final data = await _client
        .from(SupabaseConstants.stageTransactionsTable)
        .select('*, workers(name), designs(name_en, design_number, photo_url)')
        .eq('worker_id', workerId)
        .eq('status', 'completed')
        .gte('receive_date', startDate.toIso8601String())
        .lt('receive_date', endDate.toIso8601String())
        .order('receive_date', ascending: true);

    return (data as List<dynamic>)
        .map((e) => StageTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }
}
