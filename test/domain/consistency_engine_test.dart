import 'package:arise/domain/engines/consistency_engine.dart';
import 'package:arise/domain/models/consistency_report.dart';
import 'package:arise/domain/models/date_utils.dart';
import 'package:arise/domain/models/freeze_period.dart';
import 'package:arise/domain/models/quest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = ConsistencyEngine();

  Quest makeQuest({
    String id = 'q1',
    DateTime? createdAt,
    DateTime? windowResetAt,
    QuestScheduleType scheduleType = QuestScheduleType.daily,
    int weekdaysMask = SystemDateUtils.allWeekdaysMask,
    int weeklyTarget = 4,
    int windowDays = 14,
    double minThreshold = 0.70,
    int graceDays = 3,
  }) {
    return Quest(
      id: id,
      title: 'Deep Coding',
      description: '',
      trackingType: QuestTrackingType.check,
      targetValue: 1,
      unitLabel: '',
      scheduleType: scheduleType,
      weekdaysMask: weekdaysMask,
      weeklyTarget: weeklyTarget,
      windowDays: windowDays,
      minThreshold: minThreshold,
      graceDays: graceDays,
      penaltyTitle: 'Complete extra session',
      penaltyXp: 30,
      statRewards: const [QuestStatReward(statId: 's1', xpAmount: 30)],
      isArchived: false,
      sortOrder: 0,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
      windowResetAt: windowResetAt,
    );
  }

  QuestLog makeLog(String questId, DateTime date, {bool completed = true}) {
    final key = SystemDateUtils.toDateKey(date);
    return QuestLog(
      id: '${questId}_$key',
      questId: questId,
      dateKey: key,
      progressValue: completed ? 1 : 0,
      isCompleted: completed,
      xpAwarded: completed ? 30 : 0,
      completedAt: completed ? date : null,
    );
  }

  group('ConsistencyEngine', () {
    test('missing a few days stays OPTIMAL or AT RISK instead of breaking like a streak', () {
      final today = DateTime(2026, 1, 15);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        windowDays: 14,
        minThreshold: 0.70,
      );

      // Completed 11 out of 13 past days (missed 2 days -> 84.6% => OPTIMAL)
      final logs = <QuestLog>[
        for (var d = 2; d <= 14; d++)
          if (d != 5 && d != 10) makeLog(quest.id, DateTime(2026, 1, d)),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: today,
      );

      expect(report.scheduledCount, 13); // today in-progress not penalized yet
      expect(report.completedCount, 11);
      expect(report.status, ConsistencyStatus.optimal);
      expect(report.scorePercent, 85);
      // Forward rolling simulation accounts for completed days sliding off the window.
      expect(report.remainingMissBuffer, 1);
    });

    test('dropping below threshold marks quest as FAILED', () {
      final today = DateTime(2026, 1, 15);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        windowDays: 10,
        minThreshold: 0.70,
      );

      // Window covers Jan 6..Jan 15 (9 past days). Complete only 5 => 5/9 = 55.6% < 70%
      final logs = <QuestLog>[
        for (var d = 6; d <= 10; d++) makeLog(quest.id, DateTime(2026, 1, d)),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: today,
      );

      expect(report.scheduledCount, 9);
      expect(report.completedCount, 5);
      expect(report.status, ConsistencyStatus.failed);
      expect(report.remainingMissBuffer, 0);
    });

    test('new quest stays CALIBRATING during grace ramp-up and never fails early', () {
      final today = DateTime(2026, 1, 3);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        graceDays: 3,
      );

      // Missed Jan 1 and Jan 2 (only 2 past scheduled days < 3 grace days)
      final report = engine.evaluateQuest(
        quest: quest,
        logs: const [],
        freezes: const [],
        now: today,
      );

      expect(report.scheduledCount, 2);
      expect(report.status, ConsistencyStatus.calibrating);
    });

    test('completing today immediately boosts rolling consistency score', () {
      final today = DateTime(2026, 1, 11);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        windowDays: 10,
        minThreshold: 0.70,
      );

      // Jan 2..Jan 10 = 9 past days; 6 completed -> 6/9 = 66.7% (FAILED)
      final logsWithoutToday = <QuestLog>[
        for (var d = 2; d <= 7; d++) makeLog(quest.id, DateTime(2026, 1, d)),
      ];
      final beforeToday = engine.evaluateQuest(
        quest: quest,
        logs: logsWithoutToday,
        freezes: const [],
        now: today,
      );
      expect(beforeToday.status, ConsistencyStatus.failed);

      // Completing today brings it to 7/10 = 70% -> AT RISK (exits FAILED!)
      final logsWithToday = [...logsWithoutToday, makeLog(quest.id, today)];
      final afterToday = engine.evaluateQuest(
        quest: quest,
        logs: logsWithToday,
        freezes: const [],
        now: today,
      );
      expect(afterToday.completedCount, 7);
      expect(afterToday.scheduledCount, 10);
      expect(afterToday.status, ConsistencyStatus.atRisk);
    });

    test('Vacation Freeze Mode excludes frozen days so consistency does not decay', () {
      final today = DateTime(2026, 1, 15);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        windowDays: 14,
        minThreshold: 0.70,
      );

      // Completed Jan 2..Jan 9 (8 days), then frozen Jan 10..Jan 15 (6 days)
      final logs = <QuestLog>[
        for (var d = 2; d <= 9; d++) makeLog(quest.id, DateTime(2026, 1, d)),
      ];
      final freezes = [
        FreezePeriod(
          id: 'f1',
          startDateKey: '2026-01-10',
          endDateKey: '2026-01-15',
          reason: 'Travel',
          createdAt: DateTime(2026, 1, 10),
        ),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: freezes,
        now: today,
      );

      expect(report.isFrozenToday, isTrue);
      expect(report.scheduledCount, 8);
      expect(report.completedCount, 8);
      expect(report.scorePercent, 100);
      expect(report.status, ConsistencyStatus.optimal);
    });

    test('Penalty Quest recovery (windowResetAt) immediately clears FAILED status', () {
      final today = DateTime(2026, 1, 15);
      final failedQuest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        windowDays: 10,
      );

      final beforeRecovery = engine.evaluateQuest(
        quest: failedQuest,
        logs: const [],
        freezes: const [],
        now: today,
      );
      expect(beforeRecovery.status, ConsistencyStatus.failed);

      final recoveredQuest = failedQuest.copyWith(windowResetAt: today);
      final afterRecovery = engine.evaluateQuest(
        quest: recoveredQuest,
        logs: const [],
        freezes: const [],
        now: today,
      );
      expect(afterRecovery.status, ConsistencyStatus.calibrating);
      expect(afterRecovery.scorePercent, 100);
    });

    test('weekdays schedule only counts selected weekdays', () {
      // Jan 5, 2026 is a Monday.
      final today = DateTime(2026, 1, 19); // Monday (2 weeks later)
      final monWedFri = SystemDateUtils.weekdaysToMask([
        DateTime.monday,
        DateTime.wednesday,
        DateTime.friday,
      ]);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 5),
        scheduleType: QuestScheduleType.weekdays,
        weekdaysMask: monWedFri,
        windowDays: 14,
      );

      // Past Mon/Wed/Fri between Jan 6..Jan 18:
      // Jan 7 (Wed), Jan 9 (Fri), Jan 12 (Mon), Jan 14 (Wed), Jan 16 (Fri) => 5 scheduled days
      final logs = [
        makeLog(quest.id, DateTime(2026, 1, 7)),
        makeLog(quest.id, DateTime(2026, 1, 9)),
        makeLog(quest.id, DateTime(2026, 1, 12)),
        makeLog(quest.id, DateTime(2026, 1, 14)),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: today,
      );

      expect(report.scheduledCount, 5);
      expect(report.completedCount, 4);
      expect(report.scorePercent, 80);
      expect(report.status, ConsistencyStatus.optimal);
    });

    test('weeklyTarget schedule evaluates completions against rolling weekly expectation', () {
      final today = DateTime(2026, 1, 15);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        scheduleType: QuestScheduleType.weeklyTarget,
        weeklyTarget: 3,
        windowDays: 14,
        minThreshold: 0.70,
      );

      // 13 active past days -> ceil(13/7 * 3) = 6 expected completions
      final logs = [
        makeLog(quest.id, DateTime(2026, 1, 2)),
        makeLog(quest.id, DateTime(2026, 1, 4)),
        makeLog(quest.id, DateTime(2026, 1, 6)),
        makeLog(quest.id, DateTime(2026, 1, 9)),
        makeLog(quest.id, DateTime(2026, 1, 12)),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: today,
      );

      expect(report.scheduledCount, 6);
      expect(report.completedCount, 5);
      expect(report.scorePercent, 90);
      expect(report.status, ConsistencyStatus.optimal);
    });

    test('remainingMissBuffer accounts for rolling-window drop-off instead of false safety', () {
      // Daily quest, 10-day window, 70% threshold, created 20 days ago.
      // Completed days 1..7 (Jan 1..7), missed days 8..9 (Jan 8..9).
      // On Jan 10 (pending): 7/9 = 77.8% (AT RISK). Skipping Jan 10 causes Jan 1
      // to slide off on Jan 11 -> 6/9 = 66.7% < 70% => FAILED on the very next miss!
      final today = DateTime(2026, 1, 10);
      final quest = makeQuest(
        createdAt: DateTime(2025, 12, 20),
        windowDays: 10,
        minThreshold: 0.70,
      );
      final logs = <QuestLog>[
        for (var d = 1; d <= 7; d++) makeLog(quest.id, DateTime(2026, 1, d)),
      ];

      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: today,
      );

      expect(report.status, ConsistencyStatus.atRisk);
      expect(report.remainingMissBuffer, 0);
      expect(report.bufferSummary, 'NEXT MISS FAILS');
    });

    test('weeklyTarget does not falsely fail 100%-compliant player on Day 1 of Week 2', () {
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        scheduleType: QuestScheduleType.weeklyTarget,
        weeklyTarget: 1,
        windowDays: 14,
        minThreshold: 0.70,
        graceDays: 3,
      );
      final logs = [makeLog(quest.id, DateTime(2026, 1, 3))];

      // Jan 9 morning = 8 elapsed days (1 full week + Day 1 of Week 2)
      final report = engine.evaluateQuest(
        quest: quest,
        logs: logs,
        freezes: const [],
        now: DateTime(2026, 1, 9),
      );

      expect(report.status, ConsistencyStatus.optimal);
      expect(report.score, greaterThanOrEqualTo(0.85));
    });

    test('1x/week weekday quest exits CALIBRATING after 3 total Sundays even in 14d window', () {
      final sundayOnly = SystemDateUtils.weekdaysToMask([DateTime.sunday]);
      final quest = makeQuest(
        createdAt: DateTime(2026, 1, 1),
        scheduleType: QuestScheduleType.weekdays,
        weekdaysMask: sundayOnly,
        windowDays: 14,
        graceDays: 3,
      );

      // Sundays in Jan 2026: Jan 4, Jan 11, Jan 18. On Jan 20, 3 total Sundays elapsed.
      final report = engine.evaluateQuest(
        quest: quest,
        logs: [
          makeLog(quest.id, DateTime(2026, 1, 4)),
          makeLog(quest.id, DateTime(2026, 1, 11)),
          makeLog(quest.id, DateTime(2026, 1, 18)),
        ],
        freezes: const [],
        now: DateTime(2026, 1, 20),
      );

      expect(report.status, ConsistencyStatus.optimal);
      expect(report.evaluatedUnits, 3);
    });

    test('calibrating quests with 0 scheduled days do not inflate overallScore', () {
      final qEvaluated = makeQuest(id: 'q_eval', createdAt: DateTime(2026, 1, 1));
      final qBrandNew = makeQuest(id: 'q_new', createdAt: DateTime(2026, 1, 15));
      final today = DateTime(2026, 1, 15);
      final logs = [
        for (var d = 2; d <= 11; d++) makeLog('q_eval', DateTime(2026, 1, d)),
      ]; // 10/13 = 76.9%

      final r1 = engine.evaluateQuest(
        quest: qEvaluated,
        logs: logs,
        freezes: const [],
        now: today,
      );
      final r2 = engine.evaluateQuest(
        quest: qBrandNew,
        logs: const [],
        freezes: const [],
        now: today,
      );

      final summary = engine.evaluateOverall(
        activeQuests: [qEvaluated, qBrandNew],
        reports: {'q_eval': r1, 'q_new': r2},
        freezes: const [],
        now: today,
      );

      expect(summary.overallPercent, r1.scorePercent);
    });

    test('buildHeatmap generates 84 cells with frozen and failed markers', () {
      final today = DateTime(2026, 1, 15);
      final quest = makeQuest(createdAt: DateTime(2026, 1, 1));
      final cells = engine.buildHeatmap(
        quests: [quest],
        logs: [makeLog(quest.id, DateTime(2026, 1, 14))],
        freezes: [
          FreezePeriod(
            id: 'f1',
            startDateKey: '2026-01-13',
            endDateKey: '2026-01-13',
            reason: 'Rest',
            createdAt: today,
          ),
        ],
        events: [
          ConsistencyEvent(
            id: 'e1',
            questId: quest.id,
            eventType: ConsistencyEventType.failed,
            dateKey: '2026-01-12',
            scoreSnapshot: 0.5,
            note: 'Failed',
            createdAt: today,
          ),
        ],
        weeks: 12,
        now: today,
      );

      expect(cells.length, 84);
      final jan14 = cells.firstWhere((c) => c.dateKey == '2026-01-14');
      final jan13 = cells.firstWhere((c) => c.dateKey == '2026-01-13');
      final jan12 = cells.firstWhere((c) => c.dateKey == '2026-01-12');

      expect(jan14.completedQuests, 1);
      expect(jan13.isFrozen, isTrue);
      expect(jan12.hasFailureEvent, isTrue);
    });
  });
}
