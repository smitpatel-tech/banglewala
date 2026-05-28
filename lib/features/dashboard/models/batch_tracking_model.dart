// A single stage entry in the batch tree
class StageEntry {
  final String id;
  final String? workerId;
  final String? workerName;
  final String status; // 'active' | 'completed' | 'cancelled'
  final double? weightGiven;
  final double? weightReceived;
  final DateTime? givenDate;
  final DateTime? receiveDate;
  final Map<String, double> sizeJodiReceived;
  final Map<String, double> sizeWeightsReceived;

  const StageEntry({
    required this.id,
    this.workerId,
    this.workerName,
    required this.status,
    this.weightGiven,
    this.weightReceived,
    this.givenDate,
    this.receiveDate,
    this.sizeJodiReceived = const {},
    this.sizeWeightsReceived = const {},
  });

  bool get isCompleted => status == 'completed';
  bool get isActive => status == 'active';

  double? get weightLoss {
    if (weightGiven != null && weightReceived != null) {
      return weightGiven! - weightReceived!;
    }
    return null;
  }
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
  final DateTime? rawGivenDate;
  final DateTime? rawReceiveDate;

  // Polish Stage – can be multiple (splits)
  final List<StageEntry> polishEntries;

  // Gold Stage – multiple
  final List<StageEntry> goldEntries;

  // Mena Stage – multiple
  final List<StageEntry> menaEntries;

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
    this.rawGivenDate,
    this.rawReceiveDate,
    this.polishEntries = const [],
    this.goldEntries = const [],
    this.menaEntries = const [],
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

  // ── Derived display label ─────────────────────────────────────────────────
  /// Short human-readable batch ID e.g. "#BTL-1A2B"
  String get batchLabel => '#BTL-${masterBatchId.substring(0, 4).toUpperCase()}';

  // ── Current stage detection ───────────────────────────────────────────────
  TrackingStage get currentStage {
    // Mena
    if (menaEntries.any((e) => e.isCompleted)) return TrackingStage.packaging;
    if (menaEntries.any((e) => e.isActive)) return TrackingStage.mena;

    // Gold
    if (goldEntries.any((e) => e.isCompleted)) return TrackingStage.mena;
    if (goldEntries.any((e) => e.isActive)) return TrackingStage.gold;

    // Polish
    if (polishEntries.any((e) => e.isCompleted)) return TrackingStage.gold;
    if (polishEntries.any((e) => e.isActive)) return TrackingStage.polish;

    // Raw
    if (rawStatus == 'completed') return TrackingStage.polish;
    return TrackingStage.raw;
  }

  bool get isFullyCompleted => currentStage == TrackingStage.inventory;

  // ── Total weights ─────────────────────────────────────────────────────────
  double get totalPolishWeightGiven =>
      polishEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));

  double get totalGoldWeightGiven =>
      goldEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));

  double get totalMenaWeightGiven =>
      menaEntries.fold(0, (s, e) => s + (e.weightGiven ?? 0));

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
      case TrackingStage.raw: return rawWeightReceived ?? rawWeightGiven;
      case TrackingStage.polish: return totalPolishWeightGiven;
      case TrackingStage.gold: return totalGoldWeightGiven;
      case TrackingStage.mena: return totalMenaWeightGiven;
      case TrackingStage.packaging:
      case TrackingStage.inventory:
        final recv = menaEntries.fold<double>(0, (s, e) => s + (e.weightReceived ?? 0));
        return recv > 0 ? recv : totalMenaWeightGiven;
    }
  }

  // ── Factory: group flat rows from the view into a tree ───────────────────
  static BatchTrackingModel fromRows(List<Map<String, dynamic>> rows) {
    assert(rows.isNotEmpty);
    final first = rows.first;

    // Parse raw (same for all rows)
    final masterBatchId = first['master_batch_id'] as String;

    // Deduplicate polish / gold / mena entries by their id
    final polishMap = <String, StageEntry>{};
    final goldMap = <String, StageEntry>{};
    final menaMap = <String, StageEntry>{};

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
          givenDate: _parseDate(row['polish_given_date']),
          receiveDate: _parseDate(row['polish_receive_date']),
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
          givenDate: _parseDate(row['gold_given_date']),
          receiveDate: _parseDate(row['gold_receive_date']),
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
          givenDate: _parseDate(row['mena_given_date']),
          receiveDate: _parseDate(row['mena_receive_date']),
          sizeJodiReceived: _parseWeightMap(row['mena_size_jodi_received']),
          sizeWeightsReceived: _parseWeightMap(row['mena_size_weights_received']),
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
      rawGivenDate: _parseDate(first['raw_given_date']),
      rawReceiveDate: _parseDate(first['raw_receive_date']),
      polishEntries: polishMap.values.toList(),
      goldEntries: goldMap.values.toList(),
      menaEntries: menaMap.values.toList(),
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
