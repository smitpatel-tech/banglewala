import 'dart:convert';
import '../../packaging/models/batch_packaging_entry_model.dart';

// A single stage entry in the batch tree
class StageEntry {
  final String id;
  final String? workerId;
  final String? workerName;
  final String status; // 'active' | 'completed' | 'cancelled'
  final double? weightGiven;
  final double? weightReceived;
  final double? rejectionWeightGrams;
  final DateTime? givenDate;
  final DateTime? receiveDate;
  /// Jodis given TO the karigar per size (set at give time).
  final Map<String, double> sizeJodiGiven;
  /// Jodis returned BY the karigar per size (set at receive time, may be empty).
  final Map<String, double> sizeJodiReceived;
  /// Weights given TO the karigar per size.
  final Map<String, double> sizeWeightsGiven;
  /// Weights returned BY the karigar per size.
  final Map<String, double> sizeWeightsReceived;
  /// Rejection jodis returned BY the karigar per size.
  final Map<String, double> sizeRejectionJodi;
  /// The stage this batch should flow to next (set when work is received).
  final String? targetStage;

  const StageEntry({
    required this.id,
    this.workerId,
    this.workerName,
    required this.status,
    this.weightGiven,
    this.weightReceived,
    this.rejectionWeightGrams,
    this.givenDate,
    this.receiveDate,
    this.sizeJodiGiven = const {},
    this.sizeJodiReceived = const {},
    this.sizeWeightsGiven = const {},
    this.sizeWeightsReceived = const {},
    this.sizeRejectionJodi = const {},
    this.targetStage,
  });

  bool get isCompleted => status == 'completed';
  bool get isActive => status == 'active';

  double? get weightLoss {
    if (weightGiven != null && weightReceived != null) {
      return weightGiven! - weightReceived! - (rejectionWeightGrams ?? 0);
    }
    return null;
  }

  /// Best available per-size jodi map: prefers given (always populated),
  /// falls back to received if given is somehow empty.
  Map<String, double> get effectiveSizeJodis =>
      sizeJodiGiven.isNotEmpty ? sizeJodiGiven : sizeJodiReceived;

  /// Best available per-size weight map.
  Map<String, double> get effectiveSizeWeights =>
      sizeWeightsGiven.isNotEmpty ? sizeWeightsGiven : sizeWeightsReceived;
}

enum TrackingStage {
  raw,
  polish,
  gold,
  mena,
  packaging,
  inventory,
}

class BatchTrackingModel {
  final String masterBatchId;
  final String? batchNumber;
  final String? designId;
  final String? designName;
  final String? designImage;
  final String? designNumber;

  // Raw Stage (always exactly one)
  final String? rawWorkerId;
  final String? rawWorkerName;
  final String? rawStatus;
  final double? rawWeightGiven;
  final double? rawWeightReceived;
  final double? rawRejectionWeightGrams;
  final DateTime? rawGivenDate;
  final DateTime? rawReceiveDate;
  /// The target stage set when raw work was received (for stage skipping).
  final String? rawTargetStage;

  // Polish Stage – can be multiple (splits)
  final List<StageEntry> polishEntries;

  // Gold Stage – multiple
  final List<StageEntry> goldEntries;

  // Mena Stage – multiple
  final List<StageEntry> menaEntries;

  // Packaging Stage – multiple (stage_transactions)
  final List<StageEntry> packagingEntries;

  // All actual packaging entries (from batch_packaging_entries table)
  final List<BatchPackagingEntryModel> allPackagingEntries;

  /// Cost per jodi calculated when batch completes (₹). Null until calculated.
  final double? costPerJodi;

  /// The metal purchase rate used for this batch (₹ per gram).
  final double? metalRatePerGram;

  const BatchTrackingModel({
    required this.masterBatchId,
    this.batchNumber,
    this.designId,
    this.designName,
    this.designImage,
    this.designNumber,
    this.rawWorkerId,
    this.rawWorkerName,
    this.rawStatus,
    this.rawWeightGiven,
    this.rawWeightReceived,
    this.rawRejectionWeightGrams,
    this.rawGivenDate,
    this.rawReceiveDate,
    this.rawTargetStage,
    this.polishEntries = const [],
    this.goldEntries = const [],
    this.menaEntries = const [],
    this.packagingEntries = const [],
    this.allPackagingEntries = const [],
    this.costPerJodi,
    this.metalRatePerGram,
  });

  // ── Convenience getters for single-branch access (first entry) ────────────

  String? get polishWorkerName => polishEntries.isNotEmpty ? polishEntries.first.workerName : null;
  String? get polishStatus => polishEntries.isNotEmpty ? polishEntries.first.status : null;
  double? get polishWeightGiven => polishEntries.isNotEmpty ? polishEntries.first.weightGiven : null;
  double? get polishWeightReceived => polishEntries.isNotEmpty ? polishEntries.first.weightReceived : null;

  String? get goldWorkerName => goldEntries.isNotEmpty ? goldEntries.first.workerName : null;
  String? get goldStatus => goldEntries.isNotEmpty ? goldEntries.first.status : null;
  double? get goldWeightGiven => goldEntries.isNotEmpty ? goldEntries.first.weightGiven : null;

  String? get menaWorkerName => menaEntries.isNotEmpty ? menaEntries.first.workerName : null;
  String? get menaStatus => menaEntries.isNotEmpty ? menaEntries.first.status : null;
  double? get menaWeightGiven => menaEntries.isNotEmpty ? menaEntries.first.weightGiven : null;

  String? get packagingWorkerName => packagingEntries.isNotEmpty ? packagingEntries.first.workerName : null;
  String? get packagingStatus => packagingEntries.isNotEmpty ? packagingEntries.first.status : null;

  // ── Derived display label ─────────────────────────────────────────────────
  /// Short human-readable batch ID e.g. "BLT-001" or fallback to truncated UUID
  String get batchLabel => batchNumber ?? '#BTL-${masterBatchId.substring(0, 4).toUpperCase()}';

  /// The date the batch was moved to inventory (mena stage receive date).
  DateTime? get menaReceiveDate {
    final completed = menaEntries.where((e) => e.receiveDate != null);
    if (completed.isEmpty) return null;
    return completed
        .map((e) => e.receiveDate!)
        .reduce((a, b) => a.isAfter(b) ? a : b);
  }

  // ── Current stage detection ───────────────────────────────────────────────
  /// Converts a DB stage string like 'gold' to [TrackingStage].
  static TrackingStage? _stageFromString(String? s) {
    switch (s) {
      case 'raw_bangles': return TrackingStage.raw;
      case 'polish':      return TrackingStage.polish;
      case 'gold':        return TrackingStage.gold;
      case 'mena':        return TrackingStage.mena;
      case 'packaging':   return TrackingStage.packaging;
      case 'inventory':   return TrackingStage.inventory;
      default:            return null;
    }
  }

  TrackingStage get currentStage {
    if (isFullyCompleted) return TrackingStage.inventory;

    // ── Packaging stage ───────────────────────────────────────────────────────
    // A batch is in "inventory" only if ALL mena entries have targetStage = 'inventory'.
    // This is set by the "Move to Stock" action (move_batch_to_inventory RPC).
    // Completed packaging alone does NOT move the batch — the user must confirm.
    final hasCompletedPacking = packagingEntries.any((e) => e.isCompleted);
    final hasActivePacking = packagingEntries.any((e) => e.isActive);
    final movedToInventory = menaEntries.isNotEmpty &&
        menaEntries.every((e) => e.targetStage == 'inventory');

    if (movedToInventory) return TrackingStage.inventory;
    if (hasCompletedPacking || hasActivePacking) return TrackingStage.packaging;

    // ── Mena completed → use targetStage if set, else packaging ──────────────
    final completedMena = menaEntries.where((e) => e.isCompleted);
    if (completedMena.isNotEmpty) {
      final ts = _stageFromString(completedMena.last.targetStage);
      // 'inventory' is blocked here — only reachable via move_batch_to_inventory
      if (ts == TrackingStage.inventory) return TrackingStage.packaging;
      return ts ?? TrackingStage.packaging;
    }
    if (menaEntries.any((e) => e.isActive)) return TrackingStage.mena;

    // ── Gold completed → use targetStage if set, else mena ───────────────────
    final completedGold = goldEntries.where((e) => e.isCompleted);
    if (completedGold.isNotEmpty) {
      final ts = _stageFromString(completedGold.last.targetStage);
      return ts ?? TrackingStage.mena;
    }
    if (goldEntries.any((e) => e.isActive)) return TrackingStage.gold;

    // ── Polish completed → use targetStage if set, else gold ─────────────────
    final completedPolish = polishEntries.where((e) => e.isCompleted);
    if (completedPolish.isNotEmpty) {
      final ts = _stageFromString(completedPolish.last.targetStage);
      return ts ?? TrackingStage.gold;
    }
    if (polishEntries.any((e) => e.isActive)) return TrackingStage.polish;

    // ── Raw completed → use targetStage if set, else polish ──────────────────
    if (rawStatus == 'completed') {
      final ts = _stageFromString(rawTargetStage);
      return ts ?? TrackingStage.polish;
    }
    return TrackingStage.raw;
  }

  /// Stages that were explicitly skipped for this batch.
  Set<TrackingStage> get skippedStages {
    final skipped = <TrackingStage>{};
    final cur = currentStage;
    
    // Check Raw Target Stage
    if (rawTargetStage != null && rawStatus == 'completed') {
       final ts = _stageFromString(rawTargetStage);
       if (ts != null && ts.index > TrackingStage.polish.index) {
          skipped.add(TrackingStage.polish);
       }
       if (ts != null && ts.index > TrackingStage.gold.index) {
          skipped.add(TrackingStage.gold);
       }
    }

    // Check Polish Target Stage
    final completedPolish = polishEntries.where((e) => e.isCompleted);
    if (completedPolish.isNotEmpty) {
       final ts = _stageFromString(completedPolish.last.targetStage);
       if (ts != null && ts.index > TrackingStage.gold.index) {
          skipped.add(TrackingStage.gold);
       }
       if (ts != null && ts.index > TrackingStage.mena.index) {
          skipped.add(TrackingStage.mena);
       }
    }
    
    // Check Gold Target Stage
    final completedGold = goldEntries.where((e) => e.isCompleted);
    if (completedGold.isNotEmpty) {
       final ts = _stageFromString(completedGold.last.targetStage);
       if (ts != null && ts.index > TrackingStage.mena.index) {
          skipped.add(TrackingStage.mena);
       }
    }

    // Fallback: If batch is past a stage but has no entries, it was skipped
    if (cur.index > TrackingStage.polish.index && polishEntries.isEmpty) {
      skipped.add(TrackingStage.polish);
    }
    if (cur.index > TrackingStage.gold.index && goldEntries.isEmpty) {
      skipped.add(TrackingStage.gold);
    }
    if (cur.index > TrackingStage.mena.index && menaEntries.isEmpty) {
      skipped.add(TrackingStage.mena);
    }
    return skipped;
  }

  /// True when the batch has been fully packed and no jodis remain.
  bool get isFullyCompleted {
    if (menaEntries.isEmpty) return false;
    
    // Legacy support: if mena target stage is explicitly inventory
    if (menaEntries.every((e) => e.targetStage == 'inventory')) return true;

    // Modern auto-stock logic: 
    // If all jodis have been assigned to packaging, AND there are no 
    // active packaging runs (all are finished).
    final allPacked = remainingUnpackedJodis <= 0;
    final hasNoActivePackaging = !packagingEntries.any((e) => e.isActive);
    final hasCompletedPackaging = packagingEntries.any((e) => e.isCompleted);
    
    return allPacked && hasNoActivePackaging && hasCompletedPackaging;
  }

  /// True when packaging has been completed but the batch has NOT yet been
  /// moved to inventory (i.e. waiting for user to click "Move to Stock").
  bool get isPackagingCompleteAwaitingStock =>
      packagingEntries.any((e) => e.isCompleted) &&
      !isFullyCompleted;

  /// Returns the number of jodis available in the mena stage.
  double get totalMenaJodisReceived {
    if (menaEntries.isEmpty) return 0.0;
    return menaEntries.last.effectiveSizeJodis.values.fold(0.0, (a, b) => a + b);
  }

  /// Returns the number of jodis that have ALREADY been allocated to a 
  /// packaging worker (across both active and completed runs).
  double get totalJodisPackaged {
    return allPackagingEntries.fold(0.0, (s, e) => s + e.totalJodisPackaged);
  }

  /// Returns the number of jodis that are still available for packaging.
  double get remainingUnpackedJodis {
    return totalMenaJodisReceived - totalJodisPackaged;
  }

  // ── Total weights ─────────────────────────────────────────────────────────
  double get totalPolishWeightGiven =>
      polishEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));
  
  double get totalPolishRejectionWeight =>
      polishEntries.fold(0, (s, e) => s + (e.rejectionWeightGrams ?? 0));

  double get totalGoldWeightGiven =>
      goldEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));

  double get totalGoldRejectionWeight =>
      goldEntries.fold(0, (s, e) => s + (e.rejectionWeightGrams ?? 0));

  double get totalMenaWeightGiven =>
      menaEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));

  double get totalMenaRejectionWeight =>
      menaEntries.fold(0, (s, e) => s + (e.rejectionWeightGrams ?? 0));

  double get totalPackagingRejectionWeight =>
      packagingEntries.fold(0, (s, e) => s + (e.rejectionWeightGrams ?? 0));

  // ── Current worker / weight for Dashboard card ────────────────────────────
  String? get currentWorkerName {
    switch (currentStage) {
      case TrackingStage.raw: return rawWorkerName;
      case TrackingStage.polish:
        final active = polishEntries.where((e) => e.isActive);
        if (active.length == 1) return active.first.workerName;
        if (active.length > 1) return '${active.length} workers';
        return polishEntries.isNotEmpty ? polishEntries.last.workerName : null;
      case TrackingStage.gold:
        final active = goldEntries.where((e) => e.isActive);
        if (active.length == 1) return active.first.workerName;
        if (active.length > 1) return '${active.length} workers';
        return goldEntries.isNotEmpty ? goldEntries.last.workerName : null;
      case TrackingStage.mena:
        final active = menaEntries.where((e) => e.isActive);
        if (active.length == 1) return active.first.workerName;
        if (active.length > 1) return '${active.length} workers';
        return menaEntries.isNotEmpty ? menaEntries.last.workerName : null;
      case TrackingStage.packaging:
      case TrackingStage.inventory:
        return null;
    }
  }

  double? get currentWeight {
    switch (currentStage) {
      case TrackingStage.raw: return rawWeightGiven; // Rejection already omitted in rawWeightReceived
      case TrackingStage.polish: return totalPolishWeightGiven - totalPolishRejectionWeight;
      case TrackingStage.gold: return totalGoldWeightGiven - totalGoldRejectionWeight;
      case TrackingStage.mena: return totalMenaWeightGiven - totalMenaRejectionWeight;
      case TrackingStage.packaging:
      case TrackingStage.inventory:
        final recv = menaEntries.fold<double>(0, (s, e) => s + (e.weightReceived ?? 0));
        return recv > 0 ? recv : totalMenaWeightGiven - totalMenaRejectionWeight;
    }
  }

  double get totalScrap {
    double scrap = rawRejectionWeightGrams ?? 0.0;
    scrap += polishEntries.fold(0.0, (s, e) => s + (e.rejectionWeightGrams ?? 0));
    scrap += goldEntries.fold(0.0, (s, e) => s + (e.rejectionWeightGrams ?? 0));
    scrap += menaEntries.fold(0.0, (s, e) => s + (e.rejectionWeightGrams ?? 0));
    return scrap;
  }

  // ── Factory: group flat rows from the view into a tree ───────────────────
  static BatchTrackingModel fromRows(List<Map<String, dynamic>> rows) {
    assert(rows.isNotEmpty);
    final first = rows.first;
    
    // Parse raw (same for all rows)
    final masterBatchId = first['master_batch_id'] as String;
    final polishMap = <String, StageEntry>{};
    final goldMap = <String, StageEntry>{};
    final menaMap = <String, StageEntry>{};
    final packagingMap = <String, StageEntry>{};

    for (final row in rows) {
      final pId = row['polish_batch_id'] as String?;
      if (pId != null && !polishMap.containsKey(pId)) {
        polishMap[pId] = StageEntry(
          id: pId,
          workerId: row['polish_worker_id'] as String?,
          workerName: row['polish_worker_name'] as String?,
          status: (row['polish_status'] as String?) ?? 'active',
          weightGiven: _toDouble(row['polish_weight_given']),
          weightReceived: _toDouble(row['polish_weight_received']),
          rejectionWeightGrams: _toDouble(row['polish_rejection_weight']),
          givenDate: _parseDate(row['polish_given_date']),
          receiveDate: _parseDate(row['polish_receive_date']),
          targetStage: row['polish_target_stage'] as String?,
        );
      }

      final gId = row['gold_batch_id'] as String?;
      if (gId != null && !goldMap.containsKey(gId)) {
        goldMap[gId] = StageEntry(
          id: gId,
          workerId: row['gold_worker_id'] as String?,
          workerName: row['gold_worker_name'] as String?,
          status: (row['gold_status'] as String?) ?? 'active',
          weightGiven: _toDouble(row['gold_weight_given']),
          weightReceived: _toDouble(row['gold_weight_received']),
          rejectionWeightGrams: _toDouble(row['gold_rejection_weight']),
          givenDate: _parseDate(row['gold_given_date']),
          receiveDate: _parseDate(row['gold_receive_date']),
          targetStage: row['gold_target_stage'] as String?,
        );
      }

      final mId = row['mena_batch_id'] as String?;
      if (mId != null && !menaMap.containsKey(mId)) {
        menaMap[mId] = StageEntry(
          id: mId,
          workerId: row['mena_worker_id'] as String?,
          workerName: row['mena_worker_name'] as String?,
          status: (row['mena_status'] as String?) ?? 'active',
          weightGiven: _toDouble(row['mena_weight_given']),
          weightReceived: _toDouble(row['mena_weight_received']),
          rejectionWeightGrams: _toDouble(row['mena_rejection_weight']),
          givenDate: _parseDate(row['mena_given_date']),
          receiveDate: _parseDate(row['mena_receive_date']),
          sizeJodiGiven:       _parseWeightMap(row['mena_size_jodi_given']),
          sizeJodiReceived:    _parseWeightMap(row['mena_size_jodi_received']),
          sizeWeightsGiven:    _parseWeightMap(row['mena_size_weights_given']),
          sizeWeightsReceived: _parseWeightMap(row['mena_size_weights_received']),
          targetStage: row['mena_target_stage'] as String?,
        );
      }

      final packId = row['pack_batch_id'] as String?;
      if (packId != null && !packagingMap.containsKey(packId)) {
        packagingMap[packId] = StageEntry(
          id: packId,
          workerId: row['pack_worker_id'] as String?,
          workerName: row['pack_worker_name'] as String?,
          status: (row['pack_status'] as String?) ?? 'active',
          rejectionWeightGrams: _toDouble(row['pack_rejection_weight_grams']),
          sizeRejectionJodi: _parseWeightMap(row['pack_size_rejection_jodi']),
          givenDate: _parseDate(row['pack_given_date']),
          receiveDate: _parseDate(row['pack_receive_date']),
        );
      }
    }

    return BatchTrackingModel(
      masterBatchId: masterBatchId,
      batchNumber: first['batch_number'] as String?,
      designId: first['design_id'] as String?,
      designName: first['design_name'] as String?,
      designImage: first['design_image'] as String?,
      designNumber: first['design_number'] as String?,
      rawWorkerId: first['raw_worker_id'] as String?,
      rawWorkerName: first['raw_worker_name'] as String?,
      rawStatus: first['raw_status'] as String?,
      rawWeightGiven: _toDouble(first['raw_weight_given']),
      rawWeightReceived: _toDouble(first['raw_weight_received']),
      rawRejectionWeightGrams: _toDouble(first['raw_rejection_weight']),
      rawGivenDate: _parseDate(first['raw_given_date']),
      rawReceiveDate: _parseDate(first['raw_receive_date']),
      rawTargetStage: first['raw_target_stage'] as String?,
      polishEntries: polishMap.values.toList(),
      goldEntries: goldMap.values.toList(),
      menaEntries: menaMap.values.toList(),
      packagingEntries: packagingMap.values.toList(),
      allPackagingEntries: _parsePackagingEntries(first['all_packaging_entries']),
      costPerJodi: _toDouble(first['cost_per_jodi']),
      metalRatePerGram: _toDouble(first['raw_metal_rate_per_gram']),
    );
  }

  static double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return double.tryParse(val.toString());
  }

  static DateTime? _parseDate(dynamic val) {
    if (val == null) return null;
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

  static Map<String, double> _parseWeightMap(dynamic val) {
    if (val == null) return {};
    if (val is Map) {
      return val.map((k, v) => MapEntry(k.toString(), _toDouble(v) ?? 0.0));
    }
    if (val is String) {
      try {
        final map = jsonDecode(val) as Map;
        return map.map((k, v) => MapEntry(k.toString(), _toDouble(v) ?? 0.0));
      } catch (_) {}
    }
    return {};
  }

  static List<BatchPackagingEntryModel> _parsePackagingEntries(dynamic val) {
    if (val == null) return [];
    try {
      List<dynamic> list;
      if (val is String) {
        list = jsonDecode(val) as List<dynamic>;
      } else if (val is List) {
        list = val;
      } else {
        return [];
      }

      return list.map((item) {
        final map = item as Map<String, dynamic>;
        return BatchPackagingEntryModel(
          id: map['id'] as String,
          masterBatchId: '', // Not needed for remaining calc
          packagingTypeId: map['packaging_type_id'] as String,
          packagingTypeName: map['packaging_type_name'] as String?,
          workerId: map['worker_id'] as String?,
          workerName: map['worker_name'] as String?,
          sizeJodiPackaged: _parseWeightMap(map['size_jodi_packaged']),
          sizeJodiRejected: _parseWeightMap(map['size_jodi_rejected']),
          totalJodisPackaged: _toDouble(map['total_jodis_packaged']) ?? 0.0,
          totalJodisRejected: _toDouble(map['total_jodis_rejected']) ?? 0.0,
          packagingDate: _parseDate(map['packaging_date']) ?? DateTime.now(),
          createdAt: DateTime.now(),
        );
      }).toList();
    } catch (e) {
      // ignore: avoid_print
      print('Error parsing all_packaging_entries: $e');
      return [];
    }
  }
}
