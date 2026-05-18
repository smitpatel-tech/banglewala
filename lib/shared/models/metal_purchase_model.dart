/// MetalPurchaseModel — mirrors the `metal_purchases` table.
class MetalPurchaseModel {
  final String id;
  final String metalType; // 'silver' | 'gold' | 'brass' | 'other'
  final double weightKg;
  final double pricePerKg;
  final double totalAmount;
  final String? supplierName;
  final String? invoiceNumber;
  final String? notes;
  final String? createdBy;
  final DateTime purchaseDate;
  final DateTime createdAt;

  const MetalPurchaseModel({
    required this.id,
    required this.metalType,
    required this.weightKg,
    required this.pricePerKg,
    required this.totalAmount,
    this.supplierName,
    this.invoiceNumber,
    this.notes,
    this.createdBy,
    required this.purchaseDate,
    required this.createdAt,
  });

  String get metalLabel {
    switch (metalType) {
      case 'silver':
        return 'Silver';
      case 'gold':
        return 'Gold';
      case 'brass':
        return 'Brass';
      default:
        return metalType;
    }
  }

  factory MetalPurchaseModel.fromMap(Map<String, dynamic> map) {
    return MetalPurchaseModel(
      id: map['id'] as String,
      metalType: map['metal_type'] as String,
      weightKg: (map['weight_kg'] as num).toDouble(),
      pricePerKg: (map['price_per_kg'] as num).toDouble(),
      totalAmount: (map['total_amount'] as num).toDouble(),
      supplierName: map['supplier_name'] as String?,
      invoiceNumber: map['invoice_number'] as String?,
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      purchaseDate: DateTime.parse(map['purchase_date'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'metal_type': metalType,
        'weight_kg': weightKg,
        'price_per_kg': pricePerKg,
        'total_amount': totalAmount,
        'supplier_name': supplierName,
        'invoice_number': invoiceNumber,
        'notes': notes,
        'created_by': createdBy,
        'purchase_date': purchaseDate.toIso8601String(),
      };
}
