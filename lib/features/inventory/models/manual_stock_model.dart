import 'package:supabase_flutter/supabase_flutter.dart';

/// Represents a manually added stock entry (not from the factory pipeline).
class ManualStockModel {
  final String id;
  final String designId;
  final String designName;
  final String designNumber;
  final String? designPhotoUrl;

  /// Size → number of jodis, e.g. {"2/2": 10, "2/4": 20}
  final Map<String, double> sizesJodi;

  final double? avgPricePerJodi;

  /// Physical storage section: A, B, C, or D (optional).
  final String? section;

  final String? notes;
  final DateTime createdAt;
  final String? createdBy;

  const ManualStockModel({
    required this.id,
    required this.designId,
    required this.designName,
    required this.designNumber,
    this.designPhotoUrl,
    required this.sizesJodi,
    this.avgPricePerJodi,
    this.section,
    this.notes,
    required this.createdAt,
    this.createdBy,
  });

  double get totalJodis =>
      sizesJodi.values.fold(0.0, (sum, v) => sum + v);

  factory ManualStockModel.fromMap(Map<String, dynamic> map) {
    // design is joined: manual_stock_entries!inner(designs!inner(...))
    final design = map['design'] as Map<String, dynamic>?;

    final rawSizes = map['sizes_jodi'] as Map<String, dynamic>? ?? {};
    final sizesJodi = rawSizes.map(
      (k, v) => MapEntry(k, double.tryParse(v.toString()) ?? 0.0),
    );

    return ManualStockModel(
      id: map['id'] as String,
      designId: map['design_id'] as String,
      designName: design?['name_en'] as String? ?? 'Unknown',
      designNumber: design?['design_number'] as String? ?? '—',
      designPhotoUrl: design?['photo_url'] as String?,
      sizesJodi: sizesJodi,
      avgPricePerJodi: map['avg_price_per_jodi'] != null
          ? double.tryParse(map['avg_price_per_jodi'].toString())
          : null,
      section: map['section'] as String?,
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      createdBy: map['created_by'] as String?,
    );
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'design_id': designId,
      'sizes_jodi': sizesJodi.map((k, v) => MapEntry(k, v)),
      if (avgPricePerJodi != null) 'avg_price_per_jodi': avgPricePerJodi,
      if (section != null) 'section': section,
      if (notes != null && notes!.isNotEmpty) 'notes': notes,
      'created_by': Supabase.instance.client.auth.currentUser?.id,
    };
  }
}
