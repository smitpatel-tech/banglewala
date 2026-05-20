class KarigarMetalGivenModel {
  final String id;
  final String workerId;
  final DateTime date;
  final double weightKg;
  final String? purchaseRefId;
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;

  const KarigarMetalGivenModel({
    required this.id,
    required this.workerId,
    required this.date,
    required this.weightKg,
    this.purchaseRefId,
    this.notes,
    this.createdBy,
    required this.createdAt,
  });

  factory KarigarMetalGivenModel.fromMap(Map<String, dynamic> map) {
    return KarigarMetalGivenModel(
      id: map['id'] as String,
      workerId: map['worker_id'] as String,
      date: DateTime.parse(map['date'] as String),
      weightKg: (map['weight_kg'] as num).toDouble(),
      purchaseRefId: map['purchase_ref_id'] as String?,
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(
          map['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'worker_id': workerId,
        'date': date.toIso8601String().substring(0, 10),
        'weight_kg': weightKg,
        if (purchaseRefId != null) 'purchase_ref_id': purchaseRefId,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        if (createdBy != null) 'created_by': createdBy,
      };
}
