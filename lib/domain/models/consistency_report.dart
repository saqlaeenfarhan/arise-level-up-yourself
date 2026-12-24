import 'dart:math' as math;

enum ConsistencyStatus {
  calibrating,
  optimal,
  atRisk,
  failed;

  String get label {
    switch (this) {
      case ConsistencyStatus.calibrating:
        return 'CALIBRATING';
      case ConsistencyStatus.optimal:
        return 'OPTIMAL';
      case ConsistencyStatus.atRisk:
        return 'AT RISK';
      case ConsistencyStatus.failed:
        return 'FAILED';
    }
  }
}

enum ConsistencyEventType {
  failed,
  penaltyRecovered,
  windowReset;

  static ConsistencyEventType fromName(String? value) {
    return ConsistencyEventType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ConsistencyEventType.failed,
    );
  }
}

class ConsistencyEvent {
  const ConsistencyEvent({
    required this.id,
    required this.questId,
    required this.eventType,
    required this.dateKey,
    required this.scoreSnapshot,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String questId;
  final ConsistencyEventType eventType;
  final String dateKey;
  final double scoreSnapshot;
  final String note;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'quest_id': questId,
      'event_type': eventType.name,
      'date_key': dateKey,
      'score_snapshot': scoreSnapshot,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ConsistencyEvent.fromMap(Map<String, dynamic> map) {
    return ConsistencyEvent(
      id: map['id'] as String,
      questId: map['quest_id'] as String,
      eventType:
          ConsistencyEventType.fromName(map['event_type'] as String?),
      dateKey: map['date_key'] as String,
      scoreSnapshot: (map['score_snapshot'] as num?)?.toDouble() ?? 0.0,
      note: (map['note'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

enum DayCellState {
  completed,
  missed,
  frozen,
  unscheduled,
  pendingToday,
}

class QuestDaySnapshot {
  const QuestDaySnapshot({
    required this.dateKey,
    required this.state,
  });

  final String dateKey;
  final DayCellState state;
}

class QuestConsistencyReport {
  const QuestConsistencyReport({
    required this.questId,
    required this.status,
    required this.score,
    required this.completedCount,
    required this.scheduledCount,
    required this.missedCount,
    required this.threshold,
    required this.windowDays,
    required this.graceDays,
    required this.evaluatedUnits,
    required this.remainingMissBuffer,
    required this.isScheduledToday,
    required this.isCompletedToday,
    required this.isFrozenToday,
    required this.windowStartKey,
    required this.windowEndKey,
    required this.dailySnapshots,
  });

  final String questId;
  final ConsistencyStatus status;
  final double score;
  final int completedCount;
  final int scheduledCount;
  final int missedCount;
  final double threshold;
  final int windowDays;
  final int graceDays;

  /// Total evaluated units since quest creation/reset used for calibration ramp-up.
  final int evaluatedUnits;

  /// How many additional scheduled days can be missed before dropping below threshold.
  final int remainingMissBuffer;
  final bool isScheduledToday;
  final bool isCompletedToday;
  final bool isFrozenToday;
  final String windowStartKey;
  final String windowEndKey;
  final List<QuestDaySnapshot> dailySnapshots;

  int get scorePercent => (score * 100).round();
  int get thresholdPercent => (threshold * 100).round();

  String get bufferSummary {
    if (isFrozenToday && status != ConsistencyStatus.failed) {
      return 'FREEZE ACTIVE';
    }
    if (status == ConsistencyStatus.calibrating) {
      final remaining = (graceDays - evaluatedUnits).clamp(1, math.max(1, graceDays));
      return 'GRACE: ${remaining}d left';
    }
    if (status == ConsistencyStatus.failed) {
      return 'PENALTY AVAILABLE';
    }
    if (remainingMissBuffer == 0) {
      return 'NEXT MISS FAILS';
    }
    if (remainingMissBuffer == 1) {
      return '1 MISS BUFFER';
    }
    return '$remainingMissBuffer MISSES BUFFER';
  }
}

class OverallConsistencySummary {
  const OverallConsistencySummary({
    required this.overallScore,
    required this.optimalCount,
    required this.atRiskCount,
    required this.failedCount,
    required this.calibratingCount,
    required this.totalActiveQuests,
    required this.isCurrentlyFrozen,
  });

  final double overallScore;
  final int optimalCount;
  final int atRiskCount;
  final int failedCount;
  final int calibratingCount;
  final int totalActiveQuests;
  final bool isCurrentlyFrozen;

  int get overallPercent => (overallScore * 100).round();
}

class HeatmapDayCell {
  const HeatmapDayCell({
    required this.dateKey,
    required this.completedQuests,
    required this.scheduledQuests,
    required this.isFrozen,
    required this.hasFailureEvent,
    required this.isFuture,
  });

  final String dateKey;
  final int completedQuests;
  final int scheduledQuests;
  final bool isFrozen;
  final bool hasFailureEvent;
  final bool isFuture;

  double get intensity {
    if (scheduledQuests <= 0) return completedQuests > 0 ? 1.0 : 0.0;
    return (completedQuests / scheduledQuests).clamp(0.0, 1.0);
  }
}
