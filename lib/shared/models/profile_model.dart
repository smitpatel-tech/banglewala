/// Profile model — mirrors the `profiles` table in Supabase.
class ProfileModel {
  final String id;
  final String fullName;
  final String role; // 'owner' | 'manager'
  final String languagePref; // 'en' | 'gu'
  final DateTime createdAt;

  const ProfileModel({
    required this.id,
    required this.fullName,
    required this.role,
    required this.languagePref,
    required this.createdAt,
  });

  bool get isOwner => role == 'owner';
  bool get isManager => role == 'manager';

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    return ProfileModel(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
      role: map['role'] as String,
      languagePref: (map['language_pref'] as String?) ?? 'en',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'full_name': fullName,
        'role': role,
        'language_pref': languagePref,
        'created_at': createdAt.toIso8601String(),
      };

  ProfileModel copyWith({
    String? fullName,
    String? role,
    String? languagePref,
  }) {
    return ProfileModel(
      id: id,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      languagePref: languagePref ?? this.languagePref,
      createdAt: createdAt,
    );
  }
}
