/// MetalPurchaseModel — mirrors the `metal_purchases` table in Supabase.
///
/// DB columns:
///   id, date (DATE), supplier_name, metal_type, weight_kg, rate_per_kg,
///   total_cost (generated), bill_number, notes, created_by, created_at, updated_at
class MetalPurchaseModel {
  final String id;
  final DateTime date;
  final String supplierName;
  final String metalType; // e.g. 'silver' | 'gold' | 'brass' | 'other'
  final double weightKg;
  final double availableWeightKg;
  final double ratePerKg;
  final double? totalCost; // GENERATED column — read-only
  final String? billNumber;
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;

  const MetalPurchaseModel({
    required this.id,
    required this.date,
    required this.supplierName,
    required this.metalType,
    required this.weightKg,
    required this.availableWeightKg,
    required this.ratePerKg,
    this.totalCost,
    this.billNumber,
    this.notes,
    this.createdBy,
    required this.createdAt,
  });

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  double get computedTotal => totalCost ?? weightKg * ratePerKg;

  String get metalLabel {
    switch (metalType) {
      case 'silver':
        return 'Silver';
      case 'gold':
        return 'Gold';
      case 'brass':
        return 'Brass';
      default:
        return metalType[0].toUpperCase() + metalType.substring(1);
    }
  }

  // ---------------------------------------------------------------------------
  // Serialization
  // ---------------------------------------------------------------------------

  factory MetalPurchaseModel.fromMap(Map<String, dynamic> map) {
    return MetalPurchaseModel(
      id: map['id'] as String,
      date: DateTime.parse(map['date'] as String),
      supplierName: map['supplier_name'] as String? ?? '',
      metalType: map['metal_type'] as String,
      weightKg: (map['weight_kg'] as num).toDouble(),
      availableWeightKg: map['available_weight_kg'] != null 
          ? (map['available_weight_kg'] as num).toDouble() 
          : (map['weight_kg'] as num).toDouble(),
      ratePerKg: (map['rate_per_kg'] as num).toDouble(),
      totalCost: map['total_cost'] != null
          ? (map['total_cost'] as num).toDouble()
          : null,
      billNumber: map['bill_number'] as String?,
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(
          map['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  /// Map for INSERT — omit generated columns.
  Map<String, dynamic> toInsertMap() => {
        'date': date.toIso8601String().substring(0, 10), // DATE format
        'supplier_name': supplierName,
        'metal_type': metalType,
        'weight_kg': weightKg,
        'available_weight_kg': availableWeightKg,
        'rate_per_kg': ratePerKg,
        if (billNumber != null) 'bill_number': billNumber,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        if (createdBy != null) 'created_by': createdBy,
      };
}
