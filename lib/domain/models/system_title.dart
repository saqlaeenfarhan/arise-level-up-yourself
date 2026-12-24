class SystemTitle {
  const SystemTitle({
    required this.id,
    required this.title,
    required this.description,
    required this.isCustom,
    required this.unlockedAt,
  });

  final String id;
  final String title;
  final String description;
  final bool isCustom;
  final DateTime unlockedAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'is_custom': isCustom ? 1 : 0,
      'unlocked_at': unlockedAt.toIso8601String(),
    };
  }

  factory SystemTitle.fromMap(Map<String, dynamic> map) {
    return SystemTitle(
      id: map['id'] as String,
      title: map['title'] as String,
      description: (map['description'] as String?) ?? '',
      isCustom: (map['is_custom'] as num?)?.toInt() == 1,
      unlockedAt: DateTime.tryParse((map['unlocked_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
