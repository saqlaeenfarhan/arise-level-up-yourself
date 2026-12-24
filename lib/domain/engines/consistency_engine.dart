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
    final completedKeys = <String>{};
    for (final log in logs) {
      if (log.questId == quest.id && log.isCompleted) {
        completedKeys.add(log.dateKey);
      }
    }
    return _evaluateCore(
      quest: quest,
      completedKeys: completedKeys,
      freezes: freezes,
      today: SystemDateUtils.dateOnly(now ?? DateTime.now()),
      computeBuffer: true,
    );
  }

  QuestConsistencyReport _evaluateCore({
    required Quest quest,
    required Set<String> completedKeys,
    required List<FreezePeriod> freezes,
    required DateTime today,
    required bool computeBuffer,
  }) {
    final todayKey = SystemDateUtils.toDateKey(today);
    final windowDays = quest.windowDays.clamp(3, 90);
    final rawGrace = quest.graceDays.clamp(0, 14);
    final effectiveGraceDays = quest.scheduleType == QuestScheduleType.weeklyTarget
        ? math.max(rawGrace, 7)
        : rawGrace;
    final threshold = quest.minThreshold.clamp(0.10, 1.0);

    final createdDay = SystemDateUtils.dateOnly(quest.createdAt);
    DateTime baselineStart = createdDay;
    if (quest.windowResetAt != null) {
      final resetDay = SystemDateUtils.dateOnly(quest.windowResetAt!);
      if (resetDay.isAfter(baselineStart)) {
        baselineStart = resetDay;
      }
    }
    if (baselineStart.isAfter(today)) {
      baselineStart = today;
    }

    final rawWindowStart = SystemDateUtils.addDays(today, -(windowDays - 1));
    final effectiveStart =
        rawWindowStart.isAfter(baselineStart) ? rawWindowStart : baselineStart;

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
        if (completed) {
          // Bonus completion during Freeze Mode counts positively without adding debt.
          completedCount++;
          if (quest.scheduleType != QuestScheduleType.weeklyTarget) {
            scheduledCount++;
          } else {
            activeElapsedDays++;
          }
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.completed),
          );
        } else {
          dailySnapshots.add(
            QuestDaySnapshot(dateKey: key, state: DayCellState.frozen),
          );
        }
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

    double score;
    if (quest.scheduleType == QuestScheduleType.weeklyTarget) {
      if (activeElapsedDays > 0) {
        final targetPerWeek = quest.weeklyTarget.clamp(1, 7);
        // Continuous prorating avoids false failures on Day 1 of a new week.
        final expectedExact = (activeElapsedDays / 7.0) * targetPerWeek;
        scheduledCount =
            expectedExact.round().clamp(1, activeElapsedDays);
        score = expectedExact <= 0
            ? 1.0
            : (completedCount / expectedExact).clamp(0.0, 1.0);
      } else {
        scheduledCount = 0;
        score = 1.0;
      }
    } else {
      score = scheduledCount == 0
          ? 1.0
          : (completedCount / scheduledCount).clamp(0.0, 1.0);
    }

    final int missedCount = math.max(0, scheduledCount - completedCount);

    // Count total lifetime evaluated units since baselineStart so low-frequency
    // weekday quests or small windows never get permanently stuck in CALIBRATING.
    final int lifetimeEvaluatedUnits = _countLifetimeEvaluatedUnits(
      quest: quest,
      baselineStart: baselineStart,
      today: today,
      todayKey: todayKey,
      completedKeys: completedKeys,
      freezes: freezes,
      cap: effectiveGraceDays,
    );

    final ConsistencyStatus status;
    if (lifetimeEvaluatedUnits < effectiveGraceDays) {
      status = ConsistencyStatus.calibrating;
    } else if (score + _eps < threshold) {
      status = ConsistencyStatus.failed;
    } else if (score + _eps < math.min(1.0, threshold + 0.10)) {
      status = ConsistencyStatus.atRisk;
    } else {
      status = ConsistencyStatus.optimal;
    }

    final int remainingMissBuffer = computeBuffer
        ? _simulateMissBuffer(
            quest: quest,
            status: status,
            completedKeys: completedKeys,
            freezes: freezes,
            today: today,
            windowDays: windowDays,
          )
        : 0;

    return QuestConsistencyReport(
      questId: quest.id,
      status: status,
      score: score,
      completedCount: completedCount,
      scheduledCount: scheduledCount,
      missedCount: missedCount,
      threshold: threshold,
      windowDays: windowDays,
      graceDays: effectiveGraceDays,
      evaluatedUnits: lifetimeEvaluatedUnits,
      remainingMissBuffer: remainingMissBuffer,
      isScheduledToday: isScheduledToday,
      isCompletedToday: isCompletedToday,
      isFrozenToday: isFrozenToday,
      windowStartKey: SystemDateUtils.toDateKey(effectiveStart),
      windowEndKey: todayKey,
      dailySnapshots: dailySnapshots,
    );
  }

  int _countLifetimeEvaluatedUnits({
    required Quest quest,
    required DateTime baselineStart,
    required DateTime today,
    required String todayKey,
    required Set<String> completedKeys,
    required List<FreezePeriod> freezes,
    required int cap,
  }) {
    if (cap <= 0) return 0;
    final totalDays = SystemDateUtils.daysBetween(baselineStart, today) + 1;
    var units = 0;
    for (var i = 0; i < totalDays; i++) {
      final day = SystemDateUtils.addDays(baselineStart, i);
      final key = SystemDateUtils.toDateKey(day);
      final frozen = isDateFrozen(day, freezes);
      final isToday = key == todayKey;
      final completed = completedKeys.contains(key);

      if (frozen) {
        if (completed) units++;
      } else if (quest.scheduleType == QuestScheduleType.weeklyTarget) {
        if (completed || !isToday) units++;
      } else {
        if (quest.isScheduledOnDate(day)) {
          if (completed || !isToday) units++;
        } else if (completed) {
          units++;
        }
      }
      if (units >= cap) return units;
    }
    return units;
  }

  /// Simulates future calendar days with zero additional completions, accounting
  /// for real rolling-window drop-off, schedules, and freezes, and counts how many
  /// consecutive scheduled misses the player can absorb before entering FAILED.
  int _simulateMissBuffer({
    required Quest quest,
    required ConsistencyStatus status,
    required Set<String> completedKeys,
    required List<FreezePeriod> freezes,
    required DateTime today,
    required int windowDays,
  }) {
    if (status == ConsistencyStatus.failed ||
        status == ConsistencyStatus.calibrating) {
      return 0;
    }

    var safeMisses = 0;
    final maxLookaheadDays = math.min(windowDays * 2 + 7, 120);

    for (var offset = 1; offset <= maxLookaheadDays; offset++) {
      // Day that just became elapsed/missed when advancing to `today + offset`.
      final elapsedDay = SystemDateUtils.addDays(today, offset - 1);
      final elapsedKey = SystemDateUtils.toDateKey(elapsedDay);
      final elapsedWasFrozen = isDateFrozen(elapsedDay, freezes);
      final elapsedWasCompleted = completedKeys.contains(elapsedKey);
      final elapsedWasScheduled = !elapsedWasFrozen &&
          !elapsedWasCompleted &&
          quest.isScheduledOnDate(elapsedDay);

      if (!elapsedWasScheduled) {
        continue;
      }

      final futureNow = SystemDateUtils.addDays(today, offset);
      final projected = _evaluateCore(
        quest: quest,
        completedKeys: completedKeys,
        freezes: freezes,
        today: futureNow,
        computeBuffer: false,
      );

      if (projected.status == ConsistencyStatus.failed) {
        break;
      }
      safeMisses++;
      if (safeMisses >= windowDays) break;
    }

    return safeMisses;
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

    var evaluatedScoreSum = 0.0;
    var evaluatedCount = 0;
    var allScoreSum = 0.0;
    var allCount = 0;
    var optimal = 0;
    var atRisk = 0;
    var failed = 0;
    var calibrating = 0;

    for (final quest in activeQuests) {
      final report = reports[quest.id];
      if (report == null) continue;
      allScoreSum += report.score;
      allCount++;
      // Exclude un-evaluated calibrating quests (0 scheduled days) from inflating
      // overallScore when evaluated quests exist.
      if (report.status != ConsistencyStatus.calibrating ||
          report.scheduledCount > 0) {
        evaluatedScoreSum += report.score;
        evaluatedCount++;
      }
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

    final double overallScore;
    if (evaluatedCount > 0) {
      overallScore = (evaluatedScoreSum / evaluatedCount).clamp(0.0, 1.0);
    } else if (allCount > 0) {
      overallScore = (allScoreSum / allCount).clamp(0.0, 1.0);
    } else {
      overallScore = 1.0;
    }

    return OverallConsistencySummary(
      overallScore: overallScore,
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
    final daysUntilSunday = DateTime.sunday - today.weekday;
    final gridEnd = SystemDateUtils.addDays(today, daysUntilSunday);
    final totalDays = weeks * 7;
    final gridStart = SystemDateUtils.addDays(gridEnd, -(totalDays - 1));

    final completedByDate = <String, Set<String>>{};
    for (final log in logs) {
      if (log.isCompleted) {
        completedByDate
            .putIfAbsent(log.dateKey, () => <String>{})
            .add(log.questId);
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
