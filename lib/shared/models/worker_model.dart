/// Worker model — mirrors the `workers` table.
class WorkerModel {
  final String id;
  final int? karigarId; // Auto-assigned by DB, unique, immutable
  final String name;
  final String? contact;
  final String? address;
  final String workerType; // 'raw_bangles' | 'polish' | 'gold' | 'mena'
  final double rate;
  final String status; // 'active' | 'fired' | 'vacation'
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const WorkerModel({
    required this.id,
    this.karigarId,
    required this.name,
    this.contact,
    this.address,
    required this.workerType,
    required this.rate,
    this.status = 'active',
    this.notes,
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Legacy getter — true if not fired
  bool get isActive => status != 'fired';

  bool get isPaidPerKg =>
      workerType == 'raw_bangles' ||
      workerType == 'polish' ||
      workerType == 'gold';

  bool get isPaidPerJodi => workerType == 'mena';

  String get stageLabel {
    switch (workerType) {
      case 'raw_bangles':
        return 'Raw Bangles';
      case 'polish':
        return 'Polish';
      case 'gold':
        return 'Gold';
      case 'mena':
        return 'Mena';
      default:
        return workerType;
    }
  }

  String get statusLabel {
    switch (status) {
      case 'active':
        return 'Active';
      case 'fired':
        return 'Fired';
      case 'vacation':
        return 'Vacation';
      default:
        return status;
    }
  }

  factory WorkerModel.fromMap(Map<String, dynamic> map) {
    return WorkerModel(
      id: map['id'] as String,
      karigarId: map['karigar_id'] as int?,
      name: map['name'] as String,
      contact: map['contact'] as String?,
      address: map['address'] as String?,
      workerType: map['worker_type'] as String,
      rate: (map['rate'] as num).toDouble(),
      status: (map['status'] as String?) ?? 'active',
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'name': name,
        'contact': contact,
        'address': address,
        'worker_type': workerType,
        'rate': rate,
        'status': status,
        'notes': notes,
        'created_by': createdBy,
      };

  Map<String, dynamic> toUpdateMap() => {
        'name': name,
        'contact': contact,
        'address': address,
        'rate': rate,
        'status': status,
        'notes': notes,
        'updated_at': DateTime.now().toIso8601String(),
      };
}
