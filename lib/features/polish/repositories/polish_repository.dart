import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../../shared/models/worker_model.dart';
import '../models/polish_models.dart';

class PolishRepository {
  PolishRepository(this._client);
  final SupabaseClient _client;

  static const _stTbl = SupabaseConstants.stageTransactionsTable;
  static const _wrkTbl = SupabaseConstants.workersTable;
  static const _msTbl = SupabaseConstants.monthlySettlementsTable;

  static const _txJoin =
      '*, workers(name), designs(name_en, design_number, photo_url)';

  // ── Workers ───────────────────────────────────────────────────────────────

  Future<List<WorkerModel>> fetchPolishWorkers({bool activeOnly = true}) async {
    var q = _client.from(_wrkTbl).select().eq('worker_type', 'polish');
    if (activeOnly) q = q.neq('status', 'fired');
    final data = await q.order('name');
    return (data as List<dynamic>)
        .map((e) => WorkerModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<WorkerModel?> fetchWorkerById(String id) async {
    final data = await _client
        .from(_wrkTbl)
        .select()
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return WorkerModel.fromMap(data);
  }

  Future<void> createPolishWorker(WorkerModel worker) async {
    final map = worker.toInsertMap();
    map['worker_type'] = 'polish';
    await _client.from(_wrkTbl).insert(map);
  }

  Future<void> updatePolishWorker(WorkerModel worker) async {
    await _client
        .from(_wrkTbl)
        .update(worker.toUpdateMap())
        .eq('id', worker.id);
  }

  // ── Unpolished Batch Summaries ─────────────────────────────────────────────

  /// Fetch all completed raw-bangles batches and aggregate polish assignment
  /// progress for each, returning a [PolishBatchSummary] per batch.
  Future<List<PolishBatchSummary>> fetchBatchSummaries() async {
    // 1. All completed give-transactions targeting polish
    final rawData = await _client
        .from(_stTbl)
        .select('*, designs(name_en, design_number, photo_url, size_weights), size_jodi_received')
        .or('target_stage.eq.polish,and(target_stage.is.null,stage.eq.raw_bangles)')
        .eq('transaction_type', 'give')
        .eq('status', 'completed')
        .order('receive_date', ascending: false);

    if ((rawData as List).isEmpty) return [];
    final rawList = rawData as List<dynamic>;

    final batchIds = rawList.map((r) => r['id'] as String).toList();

    // 2. All polish assignments referencing those batches
    final assignData = await _client
        .from(_stTbl)
        .select(
          'source_batch_id, size_weights_given, size_weights_received, size_jodi_given, weight_received, rejection_weight_grams, status',
        )
        .eq('stage', 'polish')
        .eq('transaction_type', 'give')
        .inFilter('source_batch_id', batchIds);

    // Index assignments by source_batch_id
    final assignMap = <String, List<Map<String, dynamic>>>{};
    for (final a in assignData as List) {
      final src = a['source_batch_id'] as String?;
      if (src != null) {
        assignMap.putIfAbsent(src, () => []).add(a as Map<String, dynamic>);
      }
    }

    return rawList.map<PolishBatchSummary>((r) {
      final id = r['id'] as String;
      final designs = r['designs'] as Map<String, dynamic>?;
      var srcWeights = _parseJsonMap(r['size_weights_received']);
      var srcJodis = _parseDoubleMap(r['size_jodi_received']);
      // Net weight entering Polish = what was received from raw karigar minus any rejection (scrap)
      final weightReceived  = _toDouble(r['weight_received']) ?? 0;
      final rejectionWeight = _toDouble(r['rejection_weight_grams']) ?? 0;
      final totalW = (weightReceived - rejectionWeight).clamp(0.0, double.infinity);

      // Fallback if size_weights_received is not populated by the previous stage
      if (srcWeights.isEmpty) {
        final rawGivenWeights = _parseJsonMap(r['size_weights_given']);
        srcWeights = Map.from(rawGivenWeights);
        
        final designSizeWeights = _parseJsonMap(designs?['size_weights']);
        final rejectedJodis = _parseIntMap(r['size_rejection_jodi']);
        final rejectedBangles = _parseIntMap(r['size_rejection_bangles']);
        
        // Subtract rejection weight precisely from the affected sizes
        for (final size in srcWeights.keys.toList()) {
          final rJ = (rejectedJodis[size] ?? 0).toDouble();
          final rB = (rejectedBangles[size] ?? 0).toDouble();
          final unitWt = designSizeWeights[size] ?? 0.0;
          
          if (unitWt > 0 && (rJ > 0 || rB > 0)) {
            final rejectedWt = (rJ * unitWt) + (rB * (unitWt / 2));
            srcWeights[size] = (srcWeights[size]! - rejectedWt).clamp(0.0, double.infinity);
          }
        }

        // Scale any remaining discrepancy to ensure full values match totalW
        final srcSum = srcWeights.values.fold(0.0, (a, b) => a + b);
        if (srcSum > 0 && totalW > 0 && (srcSum - totalW).abs() > 1.0) {
          final ratio = totalW / srcSum;
          for (final k in srcWeights.keys) {
            srcWeights[k] = srcWeights[k]! * ratio;
          }
        }
      } else {
        // Scale to ensure full values match totalW
        final srcSum = srcWeights.values.fold(0.0, (a, b) => a + b);
        if (srcSum > 0 && totalW > 0 && (srcSum - totalW).abs() > 1.0) {
          final ratio = totalW / srcSum;
          for (final k in srcWeights.keys) {
            srcWeights[k] = srcWeights[k]! * ratio;
          }
        }
      }

      // Fallback if size_jodi_received is not populated
      if (srcJodis.isEmpty) {
        final givenJodis = _parseDoubleMap(r['size_jodi_given']);
        final rejectedJodis = _parseIntMap(r['size_rejection_jodi']);
        final rejectedBangles = _parseIntMap(r['size_rejection_bangles']);
        for (final size in givenJodis.keys) {
          final g = givenJodis[size] ?? 0.0;
          final rJ = (rejectedJodis[size] ?? 0).toDouble();
          final rB = (rejectedBangles[size] ?? 0).toDouble();
          srcJodis[size] = (g - rJ - (rB / 2)).clamp(0.0, double.infinity);
        }
      }

      // Aggregate assigned & received per size from polish assignments
      final assigned = <String, double>{};
      final received = <String, double>{};
      final jodis = <String, double>{}; // sum of sizeJodiGiven per size
      double totReceived = 0;
      double totRejected = 0;
      for (final a in assignMap[id] ?? []) {
        final gMap = _parseJsonMap(a['size_weights_given']);
        final rMap = _parseJsonMap(a['size_weights_received']);
        final jMap = _parseDoubleMap(a['size_jodi_given']);
        final st = a['status'] as String? ?? 'active';
        if (st != 'cancelled') {
          for (final e in gMap.entries) {
            assigned[e.key] = (assigned[e.key] ?? 0) + e.value;
          }
          for (final e in jMap.entries) {
            jodis[e.key] = (jodis[e.key] ?? 0) + e.value;
          }
        }
        if (st == 'completed') {
          totReceived += _toDouble(a['weight_received']) ?? 0;
          totRejected += _toDouble(a['rejection_weight_grams']) ?? 0;
          for (final e in rMap.entries) {
            received[e.key] = (received[e.key] ?? 0) + e.value;
          }
        }
      }

      return PolishBatchSummary(
        batchId: id,
        batchLabel: r['batch_number'] as String? ?? '#BTL-${id.substring(0, 4).toUpperCase()}',
        designId: r['design_id'] as String?,
        designName: designs?['name_en'] as String?,
        designNumber: designs?['design_number'] as String?,
        designImage: designs?['photo_url'] as String?,
        receivedIntoPolishAt: DateTime.parse(r['transaction_date'] as String),
        totalWeightGrams: totalW,
        sourceSizeWeights: srcWeights,
        sourceSizeJodis: srcJodis,
        assignedSizeWeights: assigned,
        receivedSizeWeights: received,
        assignedSizeJodis: jodis,
        totalReceivedGrams: totReceived,
        totalRejectedGrams: totRejected,
        estimatedSets: 0, // enriched by caller using design data
      );
    }).toList();
  }

  // ── Polish Assignments ─────────────────────────────────────────────────────

  Future<List<PolishTransactionModel>> fetchAssignments({
    String? status, // null = all
    int limit = 100,
  }) async {
    var q = _client
        .from(_stTbl)
        .select(_txJoin)
        .eq('stage', 'polish')
        .eq('transaction_type', 'give');
    if (status != null) q = q.eq('status', status);
    final data = await q
        .order('transaction_date', ascending: false)
        .limit(limit);
    return (data as List<dynamic>)
        .map((e) => PolishTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PolishTransactionModel>> fetchActiveAssignmentsForWorker(
    String workerId,
  ) async {
    final data = await _client
        .from(_stTbl)
        .select(_txJoin)
        .eq('stage', 'polish')
        .eq('transaction_type', 'give')
        .eq('worker_id', workerId)
        .eq('status', 'active')
        .order('transaction_date', ascending: false);
    return (data as List<dynamic>)
        .map((e) => PolishTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Give work — inserts a new polish assignment row.
  Future<PolishTransactionModel> giveWork(PolishTransactionModel tx) async {
    final response = await _client
        .from(_stTbl)
        .insert(tx.toInsertMap())
        .select(_txJoin)
        .single();
    return PolishTransactionModel.fromMap(response);
  }

  /// Receive work — calls the atomic RPC that handles rejection weight return.
  Future<Map<String, dynamic>> receiveWork({
    required String giveTxId,
    required double receivedWeightGrams,
    required double setsReceived,
    required int rejectionBangles,
    required double rejectionWeightGrams,
    required Map<String, int> sizeRejectionJodi,
    required Map<String, int> sizeRejectionBangles,
    required double rate,
    required double amountPayable,
    required DateTime receiveDate,
    required String hisabMonth,
    required String? notes,
    required String userId,
  }) async {
    final result = await _client.rpc(
      'receive_polish_work',
      params: {
        'p_give_tx_id': giveTxId,
        'p_received_weight_g': receivedWeightGrams,
        'p_sets_received': setsReceived,
        'p_carry_received': 0,
        'p_rejection_bangles': rejectionBangles,
        'p_rejection_weight_g': rejectionWeightGrams,
        'p_rate': rate,
        'p_amount_payable': amountPayable,
        'p_receive_date': receiveDate.toIso8601String(),
        'p_hisab_month': hisabMonth,
        'p_notes': notes,
        'p_user_id': userId,
        'p_size_rejection_jodi': sizeRejectionJodi,
        'p_size_rejection_bangles': sizeRejectionBangles,
      },
    );

    return result as Map<String, dynamic>;
  }

  /// Cancel assignment (owner only) — delegates to RPC for safety.
  Future<void> cancelAssignment(String giveTxId, String userId) async {
    await _client.rpc(
      'cancel_polish_assignment',
      params: {'p_give_tx_id': giveTxId, 'p_user_id': userId},
    );
  }

  // ── Hisab ──────────────────────────────────────────────────────────────────

  /// Fetch hisab summaries for ALL polish workers in a given month.
  Future<List<PolishHisabSummary>> fetchHisabSummaries(
    String hisabMonth,
  ) async {
    // All completed (not cancelled) polish transactions for this month
    final txData = await _client
        .from(_stTbl)
        .select(
          'worker_id, sets_received, carry_bangles_received, amount_payable, '
          'workers(name, contact, rate)',
        )
        .eq('stage', 'polish')
        .eq('transaction_type', 'give')
        .eq('status', 'completed')
        .eq('hisab_month', hisabMonth);

    // Monthly settlements payments for this month (polish stage)
    final settlData = await _client
        .from(_msTbl)
        .select('worker_id, balance_paid, is_settled')
        .eq('stage', 'polish')
        .eq('month_year', hisabMonth);

    // Index settlement by worker_id
    final settlMap = <String, Map<String, dynamic>>{};
    for (final s in settlData as List) {
      settlMap[s['worker_id'] as String] = s as Map<String, dynamic>;
    }

    // Aggregate by worker
    final agg = <String, Map<String, dynamic>>{};
    for (final tx in txData as List) {
      final wId = tx['worker_id'] as String;
      final wMap = tx['workers'] as Map<String, dynamic>?;
      agg.putIfAbsent(
        wId,
        () => {
          'worker_id': wId,
          'worker_name': wMap?['name'] ?? '',
          'contact': wMap?['contact'],
          'rate': _toDouble(wMap?['rate']) ?? 0,
          'total_sets': 0.0,
          'total_carry': 0,
          'total_earned': 0.0,
        },
      );
      agg[wId]!['total_sets'] =
          (agg[wId]!['total_sets'] as double) +
          (_toDouble(tx['sets_received']) ?? 0);
      agg[wId]!['total_carry'] =
          (agg[wId]!['total_carry'] as int) +
          ((tx['carry_bangles_received'] as int?) ?? 0);
      agg[wId]!['total_earned'] =
          (agg[wId]!['total_earned'] as double) +
          (_toDouble(tx['amount_payable']) ?? 0);
    }

    return agg.values.map((a) {
      final wId = a['worker_id'] as String;
      final setmt = settlMap[wId];
      return PolishHisabSummary(
        workerId: wId,
        workerName: a['worker_name'] as String,
        contact: a['contact'] as String?,
        defaultRate: a['rate'] as double,
        totalSets: a['total_sets'] as double,
        totalCarry: a['total_carry'] as int,
        totalEarned: a['total_earned'] as double,
        totalPaid: _toDouble(setmt?['balance_paid']) ?? 0,
        isSettled: (setmt?['is_settled'] as bool?) ?? false,
        hisabMonth: hisabMonth,
      );
    }).toList()..sort((a, b) => a.workerName.compareTo(b.workerName));
  }

  /// Fetch all completed transactions for one worker in one month (detail view).
  Future<List<PolishTransactionModel>> fetchWorkerHisabDetail({
    required String workerId,
    required String hisabMonth,
  }) async {
    final data = await _client
        .from(_stTbl)
        .select(_txJoin)
        .eq('stage', 'polish')
        .eq('transaction_type', 'give')
        .eq('worker_id', workerId)
        .eq('status', 'completed')
        .eq('hisab_month', hisabMonth)
        .order('receive_date', ascending: true);
    return (data as List<dynamic>)
        .map((e) => PolishTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Settle a month for a worker (owner only).
  Future<void> settleMonth({
    required String workerId,
    required String hisabMonth,
    required double amountPaid,
    required String? paymentMode,
    required String? reference,
    required String userId,
  }) async {
    await _client.rpc(
      'settle_polish_month',
      params: {
        'p_worker_id': workerId,
        'p_hisab_month': hisabMonth,
        'p_amount_paid': amountPaid,
        'p_payment_mode': paymentMode,
        'p_reference': reference,
        'p_user_id': userId,
      },
    );
  }

  // ── Polish Rejections (for Metal Tab) ──────────────────────────────────────

  /// Fetch all completed polish assignments that have rejection data,
  /// ordered by receive date descending. Used for the Metal Rejections tab.
  Future<List<PolishTransactionModel>> fetchPolishRejections({DateTime? filterMonth}) async {
    var query = _client
        .from(_stTbl)
        .select('$_txJoin, size_rejection_jodi, size_rejection_bangles')
        .eq('stage', 'polish')
        .eq('transaction_type', 'give')
        .eq('status', 'completed')
        .gt('rejection_weight_grams', 0);

    if (filterMonth != null) {
      final start = DateTime(filterMonth.year, filterMonth.month, 1);
      final end = DateTime(filterMonth.year, filterMonth.month + 1, 1);
      query = query
          .gte('receive_date', start.toIso8601String())
          .lt('receive_date', end.toIso8601String());
    }

    final data = await query.order('receive_date', ascending: false);

    final list = (data as List<dynamic>)
        .map((e) => PolishTransactionModel.fromMap(e as Map<String, dynamic>))
        .toList();

    // 2-step fetch for sourceWorkerName
    final sourceBatchIds = list
        .map((e) => e.sourceBatchId)
        .whereType<String>()
        .toSet()
        .toList();
    if (sourceBatchIds.isNotEmpty) {
      final sourceData = await _client
          .from(_stTbl)
          .select('id, workers(name)')
          .inFilter('id', sourceBatchIds);

      final sourceWorkerMap = {
        for (final row in sourceData as List<dynamic>)
          row['id'] as String:
              (row['workers'] as Map<String, dynamic>?)?['name'] as String?,
      };

      for (int i = 0; i < list.length; i++) {
        if (list[i].sourceBatchId != null) {
          list[i] = list[i].copyWith(
            sourceWorkerName: sourceWorkerMap[list[i].sourceBatchId],
          );
        }
      }
    }

    return list;
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    return double.tryParse(v.toString());
  }

  static Map<String, double> _parseJsonMap(dynamic raw) {
    if (raw == null) return {};
    Map<String, dynamic> map;
    if (raw is String) {
      try {
        map = Map<String, dynamic>.from(jsonDecode(raw));
      } catch (_) {
        return {};
      }
    } else {
      map = raw as Map<String, dynamic>;
    }
    return map.map((k, v) => MapEntry(k, double.parse(v.toString())));
  }

  static Map<String, double> _parseDoubleMap(dynamic raw) {
    if (raw == null) return {};
    Map<String, dynamic> map;
    if (raw is String) {
      try {
        map = Map<String, dynamic>.from(jsonDecode(raw));
      } catch (_) {
        return {};
      }
    } else {
      map = raw as Map<String, dynamic>;
    }
    return map.map((k, v) => MapEntry(k, double.tryParse(v.toString()) ?? 0.0));
  }

  static Map<String, int> _parseIntMap(dynamic raw) {
    if (raw == null) return {};
    Map<String, dynamic> map;
    if (raw is String) {
      try {
        map = Map<String, dynamic>.from(jsonDecode(raw));
      } catch (_) {
        return {};
      }
    } else {
      map = raw as Map<String, dynamic>;
    }
    return map.map((k, v) => MapEntry(k, int.tryParse(v.toString()) ?? 0));
  }
}
