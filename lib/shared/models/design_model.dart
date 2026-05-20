/// All bangle sizes supported by the system.
const kAllBangleSizes = ['2/2', '2/4', '2/6', '2/8', '2/10'];

class DesignModel {
  final String id;
  final String designNumber;
  final String nameEn;
  final String? nameGu;
  final String? photoUrl;
  final String? category;
  final double? weightGm; // kept for backwards-compat / fallback
  final List<String> availableSizes;
  final int? setSize;
  final bool isActive;
  /// Per-size unit weight in grams, e.g. {"2/2": 4.2, "2/4": 5.1}
  final Map<String, double> sizeWeights;

  DesignModel({
    required this.id,
    required this.designNumber,
    required this.nameEn,
    this.nameGu,
    this.photoUrl,
    this.category,
    this.weightGm,
    this.availableSizes = const [],
    this.setSize,
    this.isActive = true,
    this.sizeWeights = const {},
  });

  factory DesignModel.fromJson(Map<String, dynamic> json) {
    Map<String, double> parsedSizeWeights = {};
    if (json['size_weights'] != null) {
      final raw = json['size_weights'] as Map<String, dynamic>;
      parsedSizeWeights = raw.map((k, v) => MapEntry(k, double.parse(v.toString())));
    }

    return DesignModel(
      id: json['id'] as String,
      designNumber: json['design_number'] as String,
      nameEn: json['name_en'] as String,
      nameGu: json['name_gu'] as String?,
      photoUrl: json['photo_url'] as String?,
      category: json['category'] as String?,
      weightGm: json['weight_gm'] != null ? double.parse(json['weight_gm'].toString()) : null,
      availableSizes: json['available_sizes'] != null
          ? List<String>.from(json['available_sizes'] as List)
          : [],
      setSize: json['set_size'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      sizeWeights: parsedSizeWeights,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'design_number': designNumber,
      'name_en': nameEn,
      'name_gu': nameGu,
      'photo_url': photoUrl,
      'category': category,
      'weight_gm': weightGm,
      'available_sizes': availableSizes,
      'set_size': setSize,
      'is_active': isActive,
      'size_weights': sizeWeights.isEmpty ? null : sizeWeights,
    };
  }

  /// Returns the unit weight for a given size, falling back to weightGm or 0.
  double weightForSize(String size) {
    return sizeWeights[size] ?? weightGm ?? 0.0;
  }
}
