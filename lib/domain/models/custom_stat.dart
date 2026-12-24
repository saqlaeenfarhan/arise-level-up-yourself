class CustomStat {
  const CustomStat({
    required this.id,
    required this.name,
    required this.code,
    required this.iconKey,
    required this.colorHex,
    required this.description,
    required this.totalXp,
    required this.sortOrder,
    required this.isArchived,
    required this.createdAt,
  });

  final String id;
  final String name;

  /// Short 3-4 character stat code (e.g., COD, STR, VIT, INT).
  final String code;
  final String iconKey;
  final int colorHex;
  final String description;
  final int totalXp;
  final int sortOrder;
  final bool isArchived;
  final DateTime createdAt;

  CustomStat copyWith({
    String? id,
    String? name,
    String? code,
    String? iconKey,
    int? colorHex,
    String? description,
    int? totalXp,
    int? sortOrder,
    bool? isArchived,
    DateTime? createdAt,
  }) {
    return CustomStat(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      description: description ?? this.description,
      totalXp: totalXp ?? this.totalXp,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'icon_key': iconKey,
      'color_hex': colorHex,
      'description': description,
      'total_xp': totalXp,
      'sort_order': sortOrder,
      'is_archived': isArchived ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CustomStat.fromMap(Map<String, dynamic> map) {
    return CustomStat(
      id: map['id'] as String,
      name: map['name'] as String,
      code: (map['code'] as String?) ?? 'STA',
      iconKey: (map['icon_key'] as String?) ?? 'bolt',
      colorHex: (map['color_hex'] as num?)?.toInt() ?? 0xFF00E5FF,
      description: (map['description'] as String?) ?? '',
      totalXp: (map['total_xp'] as num?)?.toInt() ?? 0,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isArchived: (map['is_archived'] as num?)?.toInt() == 1,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
