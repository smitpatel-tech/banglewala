class DesignModel {
  final String id;
  final String designNumber;
  final String nameEn;
  final String? nameGu;
  final String? photoUrl;
  final String? category;
  final double? weightGm;
  final List<String> availableSizes;
  final int? setSize;
  final bool isActive;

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
  });

  factory DesignModel.fromJson(Map<String, dynamic> json) {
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
    };
  }
}
