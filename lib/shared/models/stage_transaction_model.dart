/// StageTransaction model — mirrors the `stage_transactions` table.
class StageTransactionModel {
  final String id;
  final String? batchNumber;
  final String workerId;
  final String? workerName; // joined field
  final String transactionType; // 'give' | 'receive'
  final String stage; // 'raw_bangles' | 'polish' | 'gold' | 'mena'
  final String? designId;
  final String? designName; // joined field
  final String? designNumber; // joined field
  final String? designImage; // joined field
  final String status; // 'active', 'completed', 'cancelled'
  final double? weightGiven; // grams
  final double? weightReceived; // grams
  final int? jodiGiven;
  final int? jodiReceived;
  final double? rate;
  final double? amountPayable;
  final bool isPaid;
  final String? notes;
  final DateTime? receiveDate;
  final String? createdBy;
  final DateTime transactionDate;
  final DateTime createdAt;
  /// Per-size given weights in grams, e.g. {"2/2": 450.0, "2/4": 620.0}
  final Map<String, double> sizeWeightsGiven;
  /// Per-size received weights in grams
  final Map<String, double> sizeWeightsReceived;
  /// Per-size Jodi counts given, e.g. {"2/2": 120.5, "2/4": 85}
  final Map<String, double> sizeJodiGiven;
  /// Per-size Jodi counts received
  final Map<String, double> sizeJodiReceived;
  /// Raw metal purchase rate in ₹ per gram (only set for raw_bangles stage)
  final double? metalRatePerGram;


  const StageTransactionModel({
    required this.id,
    this.batchNumber,
    required this.workerId,
    this.workerName,
    required this.transactionType,
    required this.stage,
    this.designId,
    this.designName,
    this.designNumber,
    this.designImage,
    required this.status,
    this.weightGiven,
    this.weightReceived,
    this.jodiGiven,
    this.jodiReceived,
    this.rate,
    this.amountPayable,
    this.isPaid = false,
    this.notes,
    this.createdBy,
    required this.transactionDate,
    required this.createdAt,
    this.receiveDate,
    this.sizeWeightsGiven = const {},
    this.sizeWeightsReceived = const {},
    this.sizeJodiGiven = const {},
    this.sizeJodiReceived = const {},
    this.metalRatePerGram,
  });

  bool get isGive => transactionType == 'give';
  bool get isReceive => transactionType == 'receive';

  bool get isPaidPerJodi => stage == 'mena';
  bool get isPaidPerKg => stage == 'raw_bangles' || stage == 'polish' || stage == 'gold';

  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  /// Weight difference (loss) when received weight < given weight
  double? get weightLoss {
    if (weightGiven != null && weightReceived != null) {
      return weightGiven! - weightReceived!;
    }
    return null;
  }

  String get stageLabel {
    switch (stage) {
      case 'raw_bangles':
        return 'Raw Bangles';
      case 'polish':
        return 'Polish';
      case 'gold':
        return 'Gold';
      case 'mena':
        return 'Mena';
      default:
        return stage;
    }
  }

  String get batchLabel => batchNumber ?? '#BTL-${id.substring(0, 4).toUpperCase()}';

  factory StageTransactionModel.fromMap(Map<String, dynamic> map) {
    final designsMap = map['designs'] as Map<String, dynamic>?;

    return StageTransactionModel(
      id: map['id'] as String,
      batchNumber: map['batch_number'] as String?,
      workerId: map['worker_id'] as String,
      workerName: map['workers'] != null
          ? (map['workers'] as Map<String, dynamic>)['name'] as String?
          : null,
      transactionType: map['transaction_type'] as String,
      stage: map['stage'] as String,
      designId: map['design_id'] as String?,
      designName: designsMap?['name_en'] as String?,
      designNumber: designsMap?['design_number'] as String?,
      designImage: designsMap?['photo_url'] as String?,
      status: map['status'] as String? ?? 'active',
      weightGiven: map['weight_given'] != null
          ? (map['weight_given'] as num).toDouble()
          : null,
      weightReceived: map['weight_received'] != null
          ? (map['weight_received'] as num).toDouble()
          : null,
      jodiGiven:
          map['jodi_given'] != null ? map['jodi_given'] as int : null,
      jodiReceived: map['jodi_received'] != null
          ? map['jodi_received'] as int
          : null,
      rate: map['rate'] != null ? (map['rate'] as num).toDouble() : null,
      amountPayable: map['amount_payable'] != null
          ? (map['amount_payable'] as num).toDouble()
          : null,
      isPaid: (map['is_paid'] as bool?) ?? false,
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      transactionDate: DateTime.parse(map['transaction_date'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      receiveDate: map['receive_date'] != null
          ? DateTime.parse(map['receive_date'] as String)
          : null,
      sizeWeightsGiven: _parseWeightMap(map['size_weights_given']),
      sizeWeightsReceived: _parseWeightMap(map['size_weights_received']),
      sizeJodiGiven: _parseWeightMap(map['size_jodi_given']),
      sizeJodiReceived: _parseWeightMap(map['size_jodi_received']),
      metalRatePerGram: map['metal_rate_per_gram'] != null
          ? (map['metal_rate_per_gram'] as num).toDouble()
          : null,
    );
  }

  static Map<String, double> _parseWeightMap(dynamic raw) {
    if (raw == null) return {};
    final map = raw as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(k, double.parse(v.toString())));
  }

  Map<String, dynamic> toInsertMap() => {
        'worker_id': workerId,
        // batch_number is auto-generated by DB sequence for new raw bangles batches
        'transaction_type': transactionType,
        'stage': stage,
        'design_id': designId,
        'status': status,
        'weight_given': weightGiven,
        'weight_received': weightReceived,
        'jodi_given': jodiGiven,
        'jodi_received': jodiReceived,
        'rate': rate,
        'amount_payable': amountPayable,
        'is_paid': isPaid,
        'notes': notes,
        'created_by': createdBy,
        'transaction_date': transactionDate.toIso8601String(),
        if (receiveDate != null) 'receive_date': receiveDate!.toIso8601String(),
        if (sizeWeightsGiven.isNotEmpty) 'size_weights_given': sizeWeightsGiven,
        if (sizeWeightsReceived.isNotEmpty) 'size_weights_received': sizeWeightsReceived,
        if (sizeJodiGiven.isNotEmpty) 'size_jodi_given': sizeJodiGiven,
        if (sizeJodiReceived.isNotEmpty) 'size_jodi_received': sizeJodiReceived,
        if (metalRatePerGram != null) 'metal_rate_per_gram': metalRatePerGram,
      };
}
