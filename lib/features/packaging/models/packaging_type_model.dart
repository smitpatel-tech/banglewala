/// Represents a packaging type (e.g. Box, Loose, etc.)
/// Stored in the `packaging_types` Supabase table.
class PackagingTypeModel {
  final String id;
  final String name;
  final double pricePerJodi;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PackagingTypeModel({
    required this.id,
    required this.name,
    required this.pricePerJodi,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PackagingTypeModel.fromMap(Map<String, dynamic> map) {
    return PackagingTypeModel(
      id: map['id'] as String,
      name: map['name'] as String,
      pricePerJodi: _toDouble(map['price_per_jodi']),
      isActive: (map['is_active'] as bool?) ?? true,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'name': name,
        'price_per_jodi': pricePerJodi,
        'is_active': isActive,
      };

  Map<String, dynamic> toUpdateMap() => {
        'name': name,
        'price_per_jodi': pricePerJodi,
        'is_active': isActive,
        'updated_at': DateTime.now().toIso8601String(),
      };

  PackagingTypeModel copyWith({
    String? name,
    double? pricePerJodi,
    bool? isActive,
  }) {
    return PackagingTypeModel(
      id: id,
      name: name ?? this.name,
      pricePerJodi: pricePerJodi ?? this.pricePerJodi,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }
}
