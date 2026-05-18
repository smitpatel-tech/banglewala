/// StageTransaction model — mirrors the `stage_transactions` table.
class StageTransactionModel {
  final String id;
  final String workerId;
  final String? workerName; // joined field
  final String transactionType; // 'give' | 'receive'
  final String stage; // 'raw_bangles' | 'polish' | 'gold' | 'mena'
  final String? designId;
  final double? weightGiven; // grams
  final double? weightReceived; // grams
  final int? jodiGiven;
  final int? jodiReceived;
  final double? rate;
  final double? amountPayable;
  final bool isPaid;
  final String? notes;
  final String? createdBy;
  final DateTime transactionDate;
  final DateTime createdAt;

  const StageTransactionModel({
    required this.id,
    required this.workerId,
    this.workerName,
    required this.transactionType,
    required this.stage,
    this.designId,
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
  });

  bool get isGive => transactionType == 'give';
  bool get isReceive => transactionType == 'receive';

  bool get isPaidPerJodi => stage == 'mena';
  bool get isPaidPerKg => stage == 'raw_bangles' || stage == 'polish' || stage == 'gold';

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

  factory StageTransactionModel.fromMap(Map<String, dynamic> map) {
    return StageTransactionModel(
      id: map['id'] as String,
      workerId: map['worker_id'] as String,
      workerName: map['workers'] != null
          ? (map['workers'] as Map<String, dynamic>)['name'] as String?
          : null,
      transactionType: map['transaction_type'] as String,
      stage: map['stage'] as String,
      designId: map['design_id'] as String?,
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
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'worker_id': workerId,
        'transaction_type': transactionType,
        'stage': stage,
        'design_id': designId,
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
      };
}
