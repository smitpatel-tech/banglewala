class ScrapLogModel {
  final String id;
  final DateTime date;
  final String sourceStage; // 'polish', 'gold'
  final String? designId;
  final String? designName;
  final String? designNumber;
  final String? designImage;
  final double weightKg;
  final int jodiCount;
  final String? notes;
  final String? createdBy;
  final DateTime createdAt;

  const ScrapLogModel({
    required this.id,
    required this.date,
    required this.sourceStage,
    this.designId,
    this.designName,
    this.designNumber,
    this.designImage,
    required this.weightKg,
    required this.jodiCount,
    this.notes,
    this.createdBy,
    required this.createdAt,
  });

  factory ScrapLogModel.fromMap(Map<String, dynamic> map) {
    final designsMap = map['designs'] as Map<String, dynamic>?;

    return ScrapLogModel(
      id: map['id'] as String,
      date: DateTime.parse(map['date'] as String),
      sourceStage: map['source_stage'] as String,
      designId: map['design_id'] as String?,
      designName: designsMap?['name_en'] as String?,
      designNumber: designsMap?['design_number'] as String?,
      designImage: designsMap?['photo_url'] as String?,
      weightKg: double.parse(map['weight_kg'].toString()),
      jodiCount: map['jodi_count'] as int? ?? 0,
      notes: map['notes'] as String?,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
