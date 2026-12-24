import 'dart:math' as math;

import '../models/consistency_report.dart';
import '../models/date_utils.dart';
import '../models/freeze_period.dart';
import '../models/quest.dart';

/// Pure-Dart Rolling Window Consistency Engine.
///
/// Replaces brittle streak counters with forgiving rolling-window accountability:
/// players can miss occasional days while seeing exact miss buffers, and only
/// drop to `FAILED` once their rolling completion ratio falls below threshold
/// after passing the initial ramp-up grace period.
class ConsistencyEngine {
  const ConsistencyEngine();

  static const double _eps = 1e-9;

  bool isDateFrozen(DateTime date, List<FreezePeriod> freezes) {
    for (final freeze in freezes) {
      if (freeze.containsDate(date)) return true;
    }
    return false;
  }

  QuestConsistencyReport evaluateQuest({
    required Quest quest,
    required List<QuestLog> logs,
    required List<FreezePeriod> freezes,
    DateTime? now,
  }) {
    final today = SystemDateUtils.dateOnly(now ?? DateTime.now());
    final todayKey = SystemDateUtils.toDateKey(today);
    final windowDays = quest.windowDays.clamp(3, 90);
    final graceDays = quest.graceDays.clamp(0, windowDays);
    final threshold = quest.minThreshold.clamp(0.10, 1.0);

    final rawWindowStart = SystemDateUtils.addDays(today, -(windowDays - 1));
    final createdDay = SystemDateUtils.dateOnly(quest.createdAt);
    DateTime effectiveStart =
        rawWindowStart.isAfter(createdDay) ? rawWindowStart : createdDay;

    if (quest.windowResetAt != null) {
      final resetDay = SystemDateUtils.dateOnly(quest.windowResetAt!);
      if (resetDay.isAfter(effectiveStart)) {
        effectiveStart = resetDay;
      }
    }
    if (effectiveStart.isAfter(today)) {
      effectiveStart = today;
    }

    final completedKeys = <String>{};
    for (final log in logs) {
      if (log.questId == quest.id && log.isCompleted) {
        completedKeys.add(log.dateKey);
      }
    }

    final isFrozenToday = isDateFrozen(today, freezes);
    final isCompletedToday = completedKeys.contains(todayKey);
    final isScheduledToday = !isFrozenToday && quest.isScheduledOnDate(today);

    final dailySnapshots = <QuestDaySnapshot>[];
    final totalSpanDays = SystemDateUtils.daysBetween(effectiveStart, today) + 1;

    int completedCount = 0;
    int scheduledCount = 0;
    int activeElapsedDays = 0;

    for (var i = 0; i < totalSpanDays; i++) {
      final day = SystemDateUtils.addDays(effectiveStart, i);
      final key = SystemDateUtils.toDateKey(day);
      final frozen = isDateFrozen(day, freezes);
      final isToday = key == todayKey;
      final completed = completedKeys.contains(key);

      if (frozen) {
        dailySnapshots.add(
          QuestDaySnapshot(dateKey: key, state: DayCellState.frozen),
        );
        continue;
      }

      if (quest.scheduleType == QuestScheduleType.weeklyTarget) {
        if (completed) {
          completedCount++;
          activeElapsedDays++;
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.completed),
          );
        } else if (isToday) {
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.pendingToday),
          );
        } else {
          activeElapsedDays++;
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.missed),
          );
        }
      } else {
        final scheduled = quest.isScheduledOnDate(day);
        if (!scheduled) {
          if (completed) {
            // Bonus completion on an unscheduled day still counts positively.
            completedCount++;
            scheduledCount++;
            dailySnapshots.add(
              QuestDaySnapshot(dateKey: key, state: DayCellState.completed),
            );
          } else {
            dailySnapshots.add(
              QuestDaySnapshot(dateKey: key, state: DayCellState.unscheduled),
            );
          }
          continue;
        }

        if (completed) {
          completedCount++;
          scheduledCount++;
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.completed),
          );
        } else if (isToday) {
          // Today is still in progress: do not penalize before the day ends.
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.pendingToday),
          );
        } else {
          scheduledCount++;
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.missed),
          );
        }
      }
    }

    if (quest.scheduleType == QuestScheduleType.weeklyTarget) {
      if (activeElapsedDays > 0) {
        final targetPerWeek = quest.weeklyTarget.clamp(1, 7);
        final expected = ((activeElapsedDays / 7.0) * targetPerWeek)
            .ceil()
            .clamp(1, activeElapsedDays);
        scheduledCount = expected;
      } else {
        scheduledCount = 0;
      }
    }

    final double score = scheduledCount == 0
        ? 1.0
        : (completedCount / scheduledCount).clamp(0.0, 1.0);
    final int missedCount = math.max(0, scheduledCount - completedCount);

    final int evaluatedUnits =
        quest.scheduleType == QuestScheduleType.weeklyTarget
            ? activeElapsedDays
            : scheduledCount;

    final ConsistencyStatus status;
    if (evaluatedUnits < graceDays) {
      status = ConsistencyStatus.calibrating;
    } else if (score + _eps < threshold) {
      status = ConsistencyStatus.failed;
    } else if (score + _eps < math.min(1.0, threshold + 0.10)) {
      status = ConsistencyStatus.atRisk;
    } else {
      status = ConsistencyStatus.optimal;
    }

    final int remainingMissBuffer = _computeMissBuffer(
      status: status,
      completedCount: completedCount,
      scheduledCount: scheduledCount,
      threshold: threshold,
      windowDays: windowDays,
    );

    return QuestConsistencyReport(
      questId: quest.id,
      status: status,
      score: score,
      completedCount: completedCount,
      scheduledCount: scheduledCount,
      missedCount: missedCount,
      threshold: threshold,
      windowDays: windowDays,
      graceDays: graceDays,
      remainingMissBuffer: remainingMissBuffer,
      isScheduledToday: isScheduledToday,
      isCompletedToday: isCompletedToday,
      isFrozenToday: isFrozenToday,
      windowStartKey: SystemDateUtils.toDateKey(effectiveStart),
      windowEndKey: todayKey,
      dailySnapshots: dailySnapshots,
    );
  }

  int _computeMissBuffer({
    required ConsistencyStatus status,
    required int completedCount,
    required int scheduledCount,
    required double threshold,
    required int windowDays,
  }) {
    if (status == ConsistencyStatus.failed || scheduledCount == 0) {
      return 0;
    }
    var buffer = 0;
    while (buffer < windowDays) {
      final projectedDenominator = scheduledCount + buffer + 1;
      final projectedScore = completedCount / projectedDenominator;
      if (projectedScore + _eps >= threshold) {
        buffer++;
      } else {
        break;
      }
    }
    return buffer;
  }

  OverallConsistencySummary evaluateOverall({
    required List<Quest> activeQuests,
    required Map<String, QuestConsistencyReport> reports,
    required List<FreezePeriod> freezes,
    DateTime? now,
  }) {
    final today = SystemDateUtils.dateOnly(now ?? DateTime.now());
    final frozenNow = isDateFrozen(today, freezes);

    if (activeQuests.isEmpty) {
      return OverallConsistencySummary(
        overallScore: 1.0,
        optimalCount: 0,
        atRiskCount: 0,
        failedCount: 0,
        calibratingCount: 0,
        totalActiveQuests: 0,
        isCurrentlyFrozen: frozenNow,
      );
    }

    var scoreSum = 0.0;
    var counted = 0;
    var optimal = 0;
    var atRisk = 0;
    var failed = 0;
    var calibrating = 0;

    for (final quest in activeQuests) {
      final report = reports[quest.id];
      if (report == null) continue;
      scoreSum += report.score;
      counted++;
      switch (report.status) {
        case ConsistencyStatus.optimal:
          optimal++;
        case ConsistencyStatus.atRisk:
          atRisk++;
        case ConsistencyStatus.failed:
          failed++;
        case ConsistencyStatus.calibrating:
          calibrating++;
      }
    }

    return OverallConsistencySummary(
      overallScore: counted == 0 ? 1.0 : (scoreSum / counted).clamp(0.0, 1.0),
      optimalCount: optimal,
      atRiskCount: atRisk,
      failedCount: failed,
      calibratingCount: calibrating,
      totalActiveQuests: activeQuests.length,
      isCurrentlyFrozen: frozenNow,
    );
  }

  /// Builds a 12-week (84-day) calendar heatmap aligned to Monday..Sunday columns.
  List<HeatmapDayCell> buildHeatmap({
    required List<Quest> quests,
    required List<QuestLog> logs,
    required List<FreezePeriod> freezes,
    required List<ConsistencyEvent> events,
    int weeks = 12,
    DateTime? now,
  }) {
    final today = SystemDateUtils.dateOnly(now ?? DateTime.now());
    // Align grid end to the Sunday of the current week so rows are Mon..Sun.
    final daysUntilSunday = DateTime.sunday - today.weekday;
    final gridEnd = SystemDateUtils.addDays(today, daysUntilSunday);
    final totalDays = weeks * 7;
    final gridStart = SystemDateUtils.addDays(gridEnd, -(totalDays - 1));

    final completedByDate = <String, Set<String>>{};
    for (final log in logs) {
      if (log.isCompleted) {
        completedByDate.putIfAbsent(log.dateKey, () => <String>{}).add(log.questId);
      }
    }

    final failedEventDates = <String>{};
    for (final event in events) {
      if (event.eventType == ConsistencyEventType.failed) {
        failedEventDates.add(event.dateKey);
      }
    }

    final cells = <HeatmapDayCell>[];
    for (var i = 0; i < totalDays; i++) {
      final day = SystemDateUtils.addDays(gridStart, i);
      final key = SystemDateUtils.toDateKey(day);
      final isFuture = day.isAfter(today);
      final isFrozen = !isFuture && isDateFrozen(day, freezes);

      var scheduled = 0;
      if (!isFuture && !isFrozen) {
        for (final quest in quests) {
          if (quest.isArchived) continue;
          final created = SystemDateUtils.dateOnly(quest.createdAt);
          if (day.isBefore(created)) continue;
          if (quest.isScheduledOnDate(day)) {
            scheduled++;
          }
        }
      }

      final completed = isFuture ? 0 : (completedByDate[key]?.length ?? 0);

      cells.add(
        HeatmapDayCell(
          dateKey: key,
          completedQuests: completed,
          scheduledQuests: scheduled,
          isFrozen: isFrozen,
          hasFailureEvent: failedEventDates.contains(key),
          isFuture: isFuture,
        ),
      );
    }
    return cells;
  }
}
