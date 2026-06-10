/// Represents a single packaging allocation entry for a batch.
/// One batch can have multiple entries (one per packaging type used).
/// Stored in the `batch_packaging_entries` Supabase table.
class BatchPackagingEntryModel {
  final String id;
  final String masterBatchId;
  final String packagingTypeId;
  final String? packagingTypeName; // joined field, not stored
  final String? workerId;
  final String? workerName; // joined field, not stored

  /// Per-size jodi count of successfully packaged items.
  /// e.g. {"2.4": 5.0, "2.6": 3.0}
  final Map<String, double> sizeJodiPackaged;

  /// Per-size jodi count of rejected items (go to scrap).
  /// e.g. {"2.4": 1.0}
  final Map<String, double> sizeJodiRejected;

  final double totalJodisPackaged;
  final double totalJodisRejected;
  final DateTime packagingDate;
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;

  const BatchPackagingEntryModel({
    required this.id,
    required this.masterBatchId,
    required this.packagingTypeId,
    this.packagingTypeName,
    this.workerId,
    this.workerName,
    this.sizeJodiPackaged = const {},
    this.sizeJodiRejected = const {},
    required this.totalJodisPackaged,
    required this.totalJodisRejected,
    required this.packagingDate,
    this.notes,
    this.createdBy,
    required this.createdAt,
  });

  factory BatchPackagingEntryModel.fromMap(Map<String, dynamic> map) {
    return BatchPackagingEntryModel(
      id: map['id'] as String,
      masterBatchId: map['master_batch_id'] as String,
      packagingTypeId: map['packaging_type_id'] as String,
      packagingTypeName: map['packaging_type']?['name'] as String? ?? map['packaging_type_name'] as String?,
      workerId: map['worker_id'] as String?,
      workerName: map['worker']?['name'] as String? ?? map['worker_name'] as String?,
      sizeJodiPackaged: _parseDoubleMap(map['size_jodi_packaged']),
      sizeJodiRejected: _parseDoubleMap(map['size_jodi_rejected']),
      totalJodisPackaged: _toDouble(map['total_jodis_packaged']),
      totalJodisRejected: _toDouble(map['total_jodis_rejected']),
      packagingDate: _parseDate(map['packaging_date']),
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'master_batch_id': masterBatchId,
      'packaging_type_id': packagingTypeId,
      'worker_id': workerId,
      'size_jodi_packaged': sizeJodiPackaged,
      'size_jodi_rejected': sizeJodiRejected,
      'total_jodis_packaged': totalJodisPackaged,
      'total_jodis_rejected': totalJodisRejected,
      'packaging_date': packagingDate.toIso8601String().substring(0, 10),
      'notes': notes,
      'created_by': createdBy,
    };
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }

  static DateTime _parseDate(dynamic val) {
    if (val == null) return DateTime.now();
    if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
    return DateTime.now();
  }

  static Map<String, double> _parseDoubleMap(dynamic val) {
    if (val == null) return {};
    if (val is Map) {
      return val.map((k, v) => MapEntry(k.toString(), _toDouble(v)));
    }
    return {};
  }
}
