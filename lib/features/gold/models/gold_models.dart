import 'dart:convert';
import 'package:flutter/material.dart';

// ─── Batch Status ─────────────────────────────────────────────────────────────

enum GoldBatchStatus { ungolded, partiallyAssigned, fullyAssigned, completed }

extension GoldBatchStatusExt on GoldBatchStatus {
  String get label {
    switch (this) {
      case GoldBatchStatus.ungolded:          return 'Ungolded';
      case GoldBatchStatus.partiallyAssigned: return 'Partially Assigned';
      case GoldBatchStatus.fullyAssigned:     return 'Fully Assigned';
      case GoldBatchStatus.completed:         return 'Completed';
    }
  }

  Color get color {
    switch (this) {
      case GoldBatchStatus.ungolded:          return const Color(0xFF6B7280);
      case GoldBatchStatus.partiallyAssigned: return const Color(0xFFF59E0B);
      case GoldBatchStatus.fullyAssigned:     return const Color(0xFF3B82F6);
      case GoldBatchStatus.completed:         return const Color(0xFF10B981);
    }
  }
}

// ─── GoldTransactionModel ─────────────────────────────────────────────────────

/// Mirrors a `stage_transactions` row where stage = 'gold'.
class GoldTransactionModel {
  final String id;
  final String workerId;
  final String? workerName;
  final String transactionType; // 'give'
  final String stage;           // always 'gold'
  final String? designId;
  final String? designName;
  final String? designNumber;
  final String? designImage;
  final String status; // 'active' | 'completed' | 'cancelled'

  // Weight (stored in grams in DB)
  final double weightGiven;
  final double? weightReceived;

  // Per-size breakdown (grams)
  final Map<String, double> sizeWeightsGiven;
  final Map<String, double> sizeJodiGiven; // Jodi count given per size
  final Map<String, double> sizeWeightsReceived;

  // Sets & carry
  final double setsGiven;
  final double? setsReceived;
  final int carryBanglesGiven;
  final int? carryBanglesReceived;

  // Rejection (legacy total count)
  final int rejectionBanglesCount;
  final double rejectionWeightGrams;

  // Per-size rejection breakdown
  final Map<String, int> sizeRejectionJodi;
  final Map<String, int> sizeRejectionBangles;

  // Payment — Gold rate is per KG
  final double rate; // per kg
  final double? amountPayable;
  final bool isPaid;
  final bool isSettled;

  // Dates
  final DateTime assignedDate;
  final DateTime? receivedDate;

  // Traceability
  final String? sourceBatchId; // polish stage_transaction.id
  final String? hisabMonth;    // 'YYYY-MM'
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;
  final String? sourceWorkerName;

  const GoldTransactionModel({
    required this.id,
    required this.workerId,
    this.workerName,
    this.transactionType = 'give',
    this.stage = 'gold',
    this.designId,
    this.designName,
    this.designNumber,
    this.designImage,
    required this.status,
    this.weightGiven = 0,
    this.weightReceived,
    this.sizeWeightsGiven = const {},
    this.sizeJodiGiven = const {},
    this.sizeWeightsReceived = const {},
    this.setsGiven = 0,
    this.setsReceived,
    this.carryBanglesGiven = 0,
    this.carryBanglesReceived,
    this.rejectionBanglesCount = 0,
    this.rejectionWeightGrams = 0,
    this.sizeRejectionJodi = const {},
    this.sizeRejectionBangles = const {},
    required this.rate,
    this.amountPayable,
    this.isPaid = false,
    this.isSettled = false,
    required this.assignedDate,
    this.receivedDate,
    this.sourceBatchId,
    this.hisabMonth,
    this.notes,
    this.createdBy,
    required this.createdAt,
    this.sourceWorkerName,
  });

  GoldTransactionModel copyWith({
    String? id,
    String? workerId,
    String? workerName,
    String? transactionType,
    String? stage,
    String? designId,
    String? designName,
    String? designNumber,
    String? designImage,
    String? status,
    double? weightGiven,
    double? weightReceived,
    Map<String, double>? sizeWeightsGiven,
    Map<String, double>? sizeJodiGiven,
    Map<String, double>? sizeWeightsReceived,
    double? setsGiven,
    double? setsReceived,
    int? carryBanglesGiven,
    int? carryBanglesReceived,
    int? rejectionBanglesCount,
    double? rejectionWeightGrams,
    Map<String, int>? sizeRejectionJodi,
    Map<String, int>? sizeRejectionBangles,
    double? rate,
    double? amountPayable,
    bool? isPaid,
    bool? isSettled,
    DateTime? assignedDate,
    DateTime? receivedDate,
    String? sourceBatchId,
    String? hisabMonth,
    String? notes,
    String? createdBy,
    DateTime? createdAt,
    String? sourceWorkerName,
  }) {
    return GoldTransactionModel(
      id: id ?? this.id,
      workerId: workerId ?? this.workerId,
      workerName: workerName ?? this.workerName,
      transactionType: transactionType ?? this.transactionType,
      stage: stage ?? this.stage,
      designId: designId ?? this.designId,
      designName: designName ?? this.designName,
      designNumber: designNumber ?? this.designNumber,
      designImage: designImage ?? this.designImage,
      status: status ?? this.status,
      weightGiven: weightGiven ?? this.weightGiven,
      weightReceived: weightReceived ?? this.weightReceived,
      sizeWeightsGiven: sizeWeightsGiven ?? this.sizeWeightsGiven,
      sizeJodiGiven: sizeJodiGiven ?? this.sizeJodiGiven,
      sizeWeightsReceived: sizeWeightsReceived ?? this.sizeWeightsReceived,
      setsGiven: setsGiven ?? this.setsGiven,
      setsReceived: setsReceived ?? this.setsReceived,
      carryBanglesGiven: carryBanglesGiven ?? this.carryBanglesGiven,
      carryBanglesReceived: carryBanglesReceived ?? this.carryBanglesReceived,
      rejectionBanglesCount: rejectionBanglesCount ?? this.rejectionBanglesCount,
      rejectionWeightGrams: rejectionWeightGrams ?? this.rejectionWeightGrams,
      sizeRejectionJodi: sizeRejectionJodi ?? this.sizeRejectionJodi,
      sizeRejectionBangles: sizeRejectionBangles ?? this.sizeRejectionBangles,
      rate: rate ?? this.rate,
      amountPayable: amountPayable ?? this.amountPayable,
      isPaid: isPaid ?? this.isPaid,
      isSettled: isSettled ?? this.isSettled,
      assignedDate: assignedDate ?? this.assignedDate,
      receivedDate: receivedDate ?? this.receivedDate,
      sourceBatchId: sourceBatchId ?? this.sourceBatchId,
      hisabMonth: hisabMonth ?? this.hisabMonth,
      notes: notes ?? this.notes,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      sourceWorkerName: sourceWorkerName ?? this.sourceWorkerName,
    );
  }

  bool get isActive    => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  double? get weightGain {
    if (weightGiven != 0 && weightReceived != null) {
      return weightReceived! - weightGiven;
    }
    return null;
  }

  /// Expected received weight after gold: weight + 90g per kg = weight * 1.09
  double get expectedReceivedWeight => weightGiven * 1.09;

  factory GoldTransactionModel.fromMap(Map<String, dynamic> map) {
    final designsMap = map['designs'] as Map<String, dynamic>?;
    final workersMap = map['workers'] as Map<String, dynamic>?;

    return GoldTransactionModel(
      id:               map['id'] as String,
      workerId:         map['worker_id'] as String,
      workerName:       workersMap?['name'] as String?,
      transactionType:  (map['transaction_type'] as String?) ?? 'give',
      stage:            (map['stage'] as String?) ?? 'gold',
      designId:         map['design_id'] as String?,
      designName:       designsMap?['name_en'] as String?,
      designNumber:     designsMap?['design_number'] as String?,
      designImage:      designsMap?['photo_url'] as String?,
      status:           (map['status'] as String?) ?? 'active',
      weightGiven:      _toDouble(map['weight_given']) ?? 0,
      weightReceived:   _toDouble(map['weight_received']),
      sizeWeightsGiven: _parseJsonMap(map['size_weights_given']),
      sizeJodiGiven:    _parseDoubleMap(map['size_jodi_given']),
      sizeWeightsReceived: _parseJsonMap(map['size_weights_received']),
      setsGiven:        _toDouble(map['sets_given']) ?? 0,
      setsReceived:     map['sets_received'] != null
          ? double.tryParse(map['sets_received'].toString())
          : null,
      carryBanglesGiven:    (map['carry_bangles_given'] as int?) ?? 0,
      carryBanglesReceived: map['carry_bangles_received'] as int?,
      rejectionBanglesCount: (map['rejection_bangles_count'] as int?) ?? 0,
      rejectionWeightGrams:  _toDouble(map['rejection_weight_grams']) ?? 0,
      sizeRejectionJodi:    _parseIntMap(map['size_rejection_jodi']),
      sizeRejectionBangles: _parseIntMap(map['size_rejection_bangles']),
      rate:             _toDouble(map['rate']) ?? 0,
      amountPayable:    _toDouble(map['amount_payable']),
      isPaid:           (map['is_paid'] as bool?) ?? false,
      isSettled:        (map['is_settled'] as bool?) ?? false,
      assignedDate:     DateTime.parse(map['transaction_date'] as String),
      receivedDate:     map['receive_date'] != null
          ? DateTime.parse(map['receive_date'] as String)
          : null,
      sourceBatchId:    map['source_batch_id'] as String?,
      hisabMonth:       map['hisab_month'] as String?,
      notes:            map['notes'] as String?,
      createdBy:        map['created_by'] as String?,
      createdAt:        DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
    'worker_id':           workerId,
    'transaction_type':    'give',
    'stage':               'gold',
    'design_id':           designId,
    'source_batch_id':     sourceBatchId,
    'status':              'active',
    'weight_given':        weightGiven,
    'sets_given':          setsGiven,
    'rate':                rate,
    'notes':               notes,
    'created_by':          createdBy,
    'transaction_date':    assignedDate.toIso8601String(),
    'hisab_month':         hisabMonth,
    if (sizeWeightsGiven.isNotEmpty) 'size_weights_given': sizeWeightsGiven,
    if (sizeJodiGiven.isNotEmpty)    'size_jodi_given': sizeJodiGiven,
  };

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    return double.tryParse(v.toString());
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
}

// ─── GoldBatchSummary ─────────────────────────────────────────────────────────

/// Aggregated view of a polished-bangles batch from the perspective of the Gold section.
/// Source is the completed polish transaction. Weights from polish stage are 4% less than raw.
class GoldBatchSummary {
  final String batchId;
  final String batchLabel;        // '#GLD-XXXX'
  final String? designId;
  final String? designName;
  final String? designNumber;
  final String? designImage;
  final DateTime receivedIntoGoldAt;

  /// Total weight from the polish receive transaction (grams). Already 4% less than raw.
  final double totalWeightGrams;

  /// Per-size breakdown from the polish transaction (grams).
  final Map<String, double> sourceSizeWeights;

  /// Per-size Jodi totals from the source polish transaction.
  final Map<String, double> sourceSizeJodis;

  /// Per-size totals assigned to gold karigars so far (grams).
  final Map<String, double> assignedSizeWeights;

  /// Per-size totals received back from gold karigars (grams).
  final Map<String, double> receivedSizeWeights;

  /// Per-size Jodi totals assigned to gold karigars.
  final Map<String, double> assignedSizeJodis;

  /// Total weight received from gold assignments (grams).
  final double totalReceivedGrams;

  /// Total weight rejected from gold assignments (grams).
  final double totalRejectedGrams;

  const GoldBatchSummary({
    required this.batchId,
    required this.batchLabel,
    this.designId,
    this.designName,
    this.designNumber,
    this.designImage,
    required this.receivedIntoGoldAt,
    required this.totalWeightGrams,
    this.sourceSizeWeights = const {},
    this.sourceSizeJodis = const {},
    this.assignedSizeWeights = const {},
    this.receivedSizeWeights = const {},
    this.assignedSizeJodis = const {},
    this.totalReceivedGrams = 0,
    this.totalRejectedGrams = 0,
  });

  /// Remaining weight per size = source - assigned (not adding back received,
  /// since received weight belongs to completed work, not available stock).
  /// All sizes seen in this batch (either from source or assigned).
  Set<String> get allSizeKeys =>
      {...sourceSizeWeights.keys, ...assignedSizeWeights.keys};

  /// Remaining weight per size = source - assigned.
  Map<String, double> get remainingSizeWeights {
    final result = <String, double>{};
    for (final size in allSizeKeys) {
      final src      = sourceSizeWeights[size] ?? 0;
      final assigned = assignedSizeWeights[size] ?? 0;
      result[size] = (src - assigned).clamp(0.0, double.infinity);
    }
    return result;
  }

  /// Remaining Jodis per size = source - assigned.
  Map<String, double> get remainingSizeJodis {
    final result = <String, double>{};
    final keys = {...sourceSizeJodis.keys, ...assignedSizeJodis.keys};
    for (final size in keys) {
      final src      = sourceSizeJodis[size] ?? 0;
      final assigned = assignedSizeJodis[size] ?? 0;
      result[size] = (src - assigned).clamp(0.0, double.infinity);
    }
    return result;
  }

  double get totalAssignedGrams =>
      assignedSizeWeights.values.fold(0, (a, b) => a + b);

  /// Remaining = source - assigned. Does NOT add back received weight to avoid
  /// the bug where completed batches remain visible in the ungolded tab.
  double get totalRemainingGrams =>
      (totalWeightGrams - totalAssignedGrams)
          .clamp(0.0, double.infinity);

  GoldBatchStatus get batchStatus {
    if (totalAssignedGrams <= 0) return GoldBatchStatus.ungolded;
    if (totalRemainingGrams < 1 && (totalReceivedGrams + totalRejectedGrams) >= totalWeightGrams * 0.85) {
      return GoldBatchStatus.completed;
    }
    if (totalRemainingGrams < 1) return GoldBatchStatus.fullyAssigned;
    return GoldBatchStatus.partiallyAssigned;
  }
}

// ─── Gold Hisab Summary ───────────────────────────────────────────────────────

/// Per-worker hisab summary for a given month (Gold stage).
/// Payment is calculated as: (received weight in kg) × rate per kg
class GoldHisabSummary {
  final String workerId;
  final String workerName;
  final String? contact;
  final double defaultRate; // per kg
  final double totalWeightKg;
  final double totalEarned;
  final double totalPaid;
  final bool isSettled;
  final String hisabMonth;

  const GoldHisabSummary({
    required this.workerId,
    required this.workerName,
    this.contact,
    required this.defaultRate,
    required this.totalWeightKg,
    required this.totalEarned,
    required this.totalPaid,
    required this.isSettled,
    required this.hisabMonth,
  });

  double get remainingBalance => totalEarned - totalPaid;
}
