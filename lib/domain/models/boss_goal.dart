import 'quest.dart';

enum BossRank {
  e('E-RANK', 0xFF94A3B8),
  d('D-RANK', 0xFF38BDF8),
  c('C-RANK', 0xFF00F5A0),
  b('B-RANK', 0xFFFACC15),
  a('A-RANK', 0xFFFF7A00),
  s('S-RANK', 0xFFFF2A5F);

  const BossRank(this.label, this.colorHex);
  final String label;
  final int colorHex;

  static BossRank fromName(String? value) {
    return BossRank.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BossRank.c,
    );
  }
}

class BossStep {
  const BossStep({
    required this.id,
    required this.bossId,
    required this.title,
    required this.isCompleted,
    required this.sortOrder,
  });

  final String id;
  final String bossId;
  final String title;
  final bool isCompleted;
  final int sortOrder;

  BossStep copyWith({
    String? id,
    String? bossId,
    String? title,
    bool? isCompleted,
    int? sortOrder,
  }) {
    return BossStep(
      id: id ?? this.id,
      bossId: bossId ?? this.bossId,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'boss_id': bossId,
      'title': title,
      'is_completed': isCompleted ? 1 : 0,
      'sort_order': sortOrder,
    };
  }

  factory BossStep.fromMap(Map<String, dynamic> map) {
    return BossStep(
      id: map['id'] as String,
      bossId: map['boss_id'] as String,
      title: map['title'] as String,
      isCompleted: (map['is_completed'] as num?)?.toInt() == 1,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class BossGoal {
  const BossGoal({
    required this.id,
    required this.title,
    required this.description,
    required this.rank,
    required this.isCompleted,
    required this.createdAt,
    required this.statRewards,
    required this.steps,
    this.deadlineAt,
    this.completedAt,
  });

  final String id;
  final String title;
  final String description;
  final BossRank rank;
  final DateTime? deadlineAt;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime createdAt;
  final List<QuestStatReward> statRewards;
  final List<BossStep> steps;

  int get totalXp =>
      statRewards.fold<int>(0, (sum, r) => sum + r.xpAmount);

  double get stepProgress {
    if (steps.isEmpty) return isCompleted ? 1.0 : 0.0;
    final done = steps.where((s) => s.isCompleted).length;
    return done / steps.length;
  }

  int get completedStepsCount => steps.where((s) => s.isCompleted).length;

  BossGoal copyWith({
    String? id,
    String? title,
    String? description,
    BossRank? rank,
    DateTime? deadlineAt,
    bool clearDeadline = false,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
    List<QuestStatReward>? statRewards,
    List<BossStep>? steps,
  }) {
    return BossGoal(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      rank: rank ?? this.rank,
      deadlineAt: clearDeadline ? null : (deadlineAt ?? this.deadlineAt),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
      statRewards: statRewards ?? this.statRewards,
      steps: steps ?? this.steps,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'rank_tier': rank.name,
      'deadline_at': deadlineAt?.toIso8601String(),
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory BossGoal.fromMap(
    Map<String, dynamic> map, {
    List<QuestStatReward> statRewards = const [],
    List<BossStep> steps = const [],
  }) {
    return BossGoal(
      id: map['id'] as String,
      title: map['title'] as String,
      description: (map['description'] as String?) ?? '',
      rank: BossRank.fromName(map['rank_tier'] as String?),
      deadlineAt: map['deadline_at'] != null
          ? DateTime.tryParse(map['deadline_at'] as String)
          : null,
      isCompleted: (map['is_completed'] as num?)?.toInt() == 1,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'] as String)
          : null,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      statRewards: statRewards,
      steps: steps,
    );
  }
}
