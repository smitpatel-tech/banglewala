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

  // Packaging Stage – multiple
  final List<StageEntry> packagingEntries;

  /// Cost per jodi calculated when batch completes (₹). Null until calculated.
  final double? costPerJodi;

  /// The metal purchase rate used for this batch (₹ per gram).
  final double? metalRatePerGram;

  const BatchTrackingModel({
    required this.masterBatchId,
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
  /// Short human-readable batch ID e.g. "#BTL-1A2B"
  String get batchLabel => '#BTL-${masterBatchId.substring(0, 4).toUpperCase()}';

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
    // Packaging completed -> inventory
    final completedPackaging = packagingEntries.where((e) => e.isCompleted);
    if (completedPackaging.isNotEmpty) return TrackingStage.inventory;
    if (packagingEntries.any((e) => e.isActive)) return TrackingStage.packaging;

    // Mena completed → use targetStage if set, else packaging
    final completedMena = menaEntries.where((e) => e.isCompleted);
    if (completedMena.isNotEmpty) {
      final ts = _stageFromString(completedMena.last.targetStage);
      return ts ?? TrackingStage.packaging;
    }
    if (menaEntries.any((e) => e.isActive)) return TrackingStage.mena;

    // Gold completed → use targetStage if set, else mena
    final completedGold = goldEntries.where((e) => e.isCompleted);
    if (completedGold.isNotEmpty) {
      final ts = _stageFromString(completedGold.last.targetStage);
      return ts ?? TrackingStage.mena;
    }
    if (goldEntries.any((e) => e.isActive)) return TrackingStage.gold;

    // Polish completed → use targetStage if set, else gold
    final completedPolish = polishEntries.where((e) => e.isCompleted);
    if (completedPolish.isNotEmpty) {
      final ts = _stageFromString(completedPolish.last.targetStage);
      return ts ?? TrackingStage.gold;
    }
    if (polishEntries.any((e) => e.isActive)) return TrackingStage.polish;

    // Raw completed → use targetStage if set, else polish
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

  bool get isFullyCompleted => currentStage == TrackingStage.inventory;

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
    return {};
  }
}
