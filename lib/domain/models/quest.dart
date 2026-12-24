import 'dart:convert';

import 'date_utils.dart';

enum QuestTrackingType {
  check,
  counter,
  timer;

  static QuestTrackingType fromName(String? value) {
    return QuestTrackingType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => QuestTrackingType.check,
    );
  }
}

enum QuestScheduleType {
  daily,
  weekdays,
  weeklyTarget;

  static QuestScheduleType fromName(String? value) {
    return QuestScheduleType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => QuestScheduleType.daily,
    );
  }
}

class QuestStatReward {
  const QuestStatReward({
    required this.statId,
    required this.xpAmount,
  });

  final String statId;
  final int xpAmount;

  QuestStatReward copyWith({String? statId, int? xpAmount}) {
    return QuestStatReward(
      statId: statId ?? this.statId,
      xpAmount: xpAmount ?? this.xpAmount,
    );
  }

  Map<String, dynamic> toMap(String questId) {
    return {
      'quest_id': questId,
      'stat_id': statId,
      'xp_amount': xpAmount,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'stat_id': statId,
      'xp_amount': xpAmount,
    };
  }

  factory QuestStatReward.fromMap(Map<String, dynamic> map) {
    return QuestStatReward(
      statId: map['stat_id'] as String,
      xpAmount: (map['xp_amount'] as num).toInt(),
    );
  }
}

class Quest {
  const Quest({
    required this.id,
    required this.title,
    required this.description,
    required this.trackingType,
    required this.targetValue,
    required this.unitLabel,
    required this.scheduleType,
    required this.weekdaysMask,
    required this.weeklyTarget,
    required this.windowDays,
    required this.minThreshold,
    required this.graceDays,
    required this.penaltyTitle,
    required this.penaltyXp,
    required this.statRewards,
    required this.isArchived,
    required this.sortOrder,
    required this.createdAt,
    this.reminderMinutes,
    this.windowResetAt,
  });

  final String id;
  final String title;
  final String description;
  final QuestTrackingType trackingType;

  /// For `check`: 1. For `counter`: e.g. 100. For `timer`: target minutes (e.g. 45).
  final int targetValue;
  final String unitLabel;
  final QuestScheduleType scheduleType;

  /// Bitmask for `weekdays` schedule (bit 0 = Mon .. bit 6 = Sun).
  final int weekdaysMask;

  /// Number of completions per week for `weeklyTarget` schedule (1..7).
  final int weeklyTarget;

  /// Per-quest rolling window length in days.
  final int windowDays;

  /// Per-quest minimum consistency ratio (0.40 .. 0.95).
  final double minThreshold;

  /// Ramp-up grace scheduled days before FAILED can trigger.
  final int graceDays;

  /// Custom Solo Leveling Penalty/Recovery challenge description.
  final String penaltyTitle;
  final int penaltyXp;

  /// Multi-stat XP allocation for this quest.
  final List<QuestStatReward> statRewards;

  /// Optional per-quest daily reminder time (minutes since midnight).
  final int? reminderMinutes;

  /// Timestamp of last Penalty Recovery or Manual Window Reset.
  final DateTime? windowResetAt;

  final bool isArchived;
  final int sortOrder;
  final DateTime createdAt;

  int get totalBaseXp =>
      statRewards.fold<int>(0, (sum, reward) => sum + reward.xpAmount);

  bool isScheduledOnDate(DateTime date) {
    switch (scheduleType) {
      case QuestScheduleType.daily:
      case QuestScheduleType.weeklyTarget:
        return true;
      case QuestScheduleType.weekdays:
        return (weekdaysMask & SystemDateUtils.weekdayBit(date.weekday)) != 0;
    }
  }

  String get effectivePenaltyTitle {
    if (penaltyTitle.trim().isNotEmpty) return penaltyTitle.trim();
    switch (trackingType) {
      case QuestTrackingType.check:
        return 'Complete "$title" plus a 15-minute deep focus recovery session';
      case QuestTrackingType.counter:
        final extra = (targetValue * 1.5).ceil();
        final unit = unitLabel.isNotEmpty ? ' $unitLabel' : '';
        return 'Complete $extra$unit of "$title" in a single recovery day';
      case QuestTrackingType.timer:
        final extra = (targetValue * 1.25).ceil();
        return 'Log $extra min of "$title" to clear Penalty Zone';
    }
  }

  Quest copyWith({
    String? id,
    String? title,
    String? description,
    QuestTrackingType? trackingType,
    int? targetValue,
    String? unitLabel,
    QuestScheduleType? scheduleType,
    int? weekdaysMask,
    int? weeklyTarget,
    int? windowDays,
    double? minThreshold,
    int? graceDays,
    String? penaltyTitle,
    int? penaltyXp,
    List<QuestStatReward>? statRewards,
    int? reminderMinutes,
    bool clearReminder = false,
    DateTime? windowResetAt,
    bool clearWindowReset = false,
    bool? isArchived,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return Quest(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      trackingType: trackingType ?? this.trackingType,
      targetValue: targetValue ?? this.targetValue,
      unitLabel: unitLabel ?? this.unitLabel,
      scheduleType: scheduleType ?? this.scheduleType,
      weekdaysMask: weekdaysMask ?? this.weekdaysMask,
      weeklyTarget: weeklyTarget ?? this.weeklyTarget,
      windowDays: windowDays ?? this.windowDays,
      minThreshold: minThreshold ?? this.minThreshold,
      graceDays: graceDays ?? this.graceDays,
      penaltyTitle: penaltyTitle ?? this.penaltyTitle,
      penaltyXp: penaltyXp ?? this.penaltyXp,
      statRewards: statRewards ?? this.statRewards,
      reminderMinutes:
          clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
      windowResetAt:
          clearWindowReset ? null : (windowResetAt ?? this.windowResetAt),
      isArchived: isArchived ?? this.isArchived,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'tracking_type': trackingType.name,
      'target_value': targetValue,
      'unit_label': unitLabel,
      'schedule_type': scheduleType.name,
      'weekdays_mask': weekdaysMask,
      'weekly_target': weeklyTarget,
      'window_days': windowDays,
      'min_threshold': minThreshold,
      'grace_days': graceDays,
      'penalty_title': penaltyTitle,
      'penalty_xp': penaltyXp,
      'reminder_minutes': reminderMinutes,
      'window_reset_at': windowResetAt?.toIso8601String(),
      'is_archived': isArchived ? 1 : 0,
      'sort_order': sortOrder,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Quest.fromMap(
    Map<String, dynamic> map, {
    List<QuestStatReward> statRewards = const [],
  }) {
    return Quest(
      id: map['id'] as String,
      title: map['title'] as String,
      description: (map['description'] as String?) ?? '',
      trackingType: QuestTrackingType.fromName(map['tracking_type'] as String?),
      targetValue: (map['target_value'] as num?)?.toInt() ?? 1,
      unitLabel: (map['unit_label'] as String?) ?? '',
      scheduleType: QuestScheduleType.fromName(map['schedule_type'] as String?),
      weekdaysMask: (map['weekdays_mask'] as num?)?.toInt() ??
          SystemDateUtils.allWeekdaysMask,
      weeklyTarget: (map['weekly_target'] as num?)?.toInt() ?? 5,
      windowDays: (map['window_days'] as num?)?.toInt() ?? 14,
      minThreshold: (map['min_threshold'] as num?)?.toDouble() ?? 0.70,
      graceDays: (map['grace_days'] as num?)?.toInt() ?? 3,
      penaltyTitle: (map['penalty_title'] as String?) ?? '',
      penaltyXp: (map['penalty_xp'] as num?)?.toInt() ?? 30,
      statRewards: statRewards,
      reminderMinutes: (map['reminder_minutes'] as num?)?.toInt(),
      windowResetAt: map['window_reset_at'] != null
          ? DateTime.tryParse(map['window_reset_at'] as String)
          : null,
      isArchived: (map['is_archived'] as num?)?.toInt() == 1,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class QuestLog {
  const QuestLog({
    required this.id,
    required this.questId,
    required this.dateKey,
    required this.progressValue,
    required this.isCompleted,
    required this.xpAwarded,
    this.statXpAwarded = const {},
    this.completedAt,
  });

  final String id;
  final String questId;
  final String dateKey;
  final int progressValue;
  final bool isCompleted;
  final int xpAwarded;

  /// Exact per-stat XP awarded when this log was completed, used for drift-free reversal.
  final Map<String, int> statXpAwarded;
  final DateTime? completedAt;

  QuestLog copyWith({
    String? id,
    String? questId,
    String? dateKey,
    int? progressValue,
    bool? isCompleted,
    int? xpAwarded,
    Map<String, int>? statXpAwarded,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return QuestLog(
      id: id ?? this.id,
      questId: questId ?? this.questId,
      dateKey: dateKey ?? this.dateKey,
      progressValue: progressValue ?? this.progressValue,
      isCompleted: isCompleted ?? this.isCompleted,
      xpAwarded: xpAwarded ?? this.xpAwarded,
      statXpAwarded: statXpAwarded ?? this.statXpAwarded,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'quest_id': questId,
      'date_key': dateKey,
      'progress_value': progressValue,
      'is_completed': isCompleted ? 1 : 0,
      'xp_awarded': xpAwarded,
      'stat_xp_awarded_json': jsonEncode(statXpAwarded),
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory QuestLog.fromMap(Map<String, dynamic> map) {
    final parsedStatXp = <String, int>{};
    final rawJson = map['stat_xp_awarded_json'];
    if (rawJson is String && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final val = entry.value;
            if (entry.key is String && val is num) {
              parsedStatXp[entry.key as String] = val.toInt();
            }
          }
        }
      } catch (_) {}
    } else if (rawJson is Map) {
      for (final entry in rawJson.entries) {
        final val = entry.value;
        if (entry.key is String && val is num) {
          parsedStatXp[entry.key as String] = val.toInt();
        }
      }
    }

    return QuestLog(
      id: map['id'] as String,
      questId: map['quest_id'] as String,
      dateKey: map['date_key'] as String,
      progressValue: (map['progress_value'] as num?)?.toInt() ?? 0,
      isCompleted: (map['is_completed'] as num?)?.toInt() == 1,
      xpAwarded: (map['xp_awarded'] as num?)?.toInt() ?? 0,
      statXpAwarded: parsedStatXp,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'] as String)
          : null,
    );
  }
}
