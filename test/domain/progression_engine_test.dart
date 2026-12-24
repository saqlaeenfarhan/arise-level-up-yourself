import 'package:arise/domain/engines/progression_engine.dart';
import 'package:arise/domain/models/boss_goal.dart';
import 'package:arise/domain/models/consistency_report.dart';
import 'package:arise/domain/models/custom_stat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = ProgressionEngine();

  group('ProgressionEngine', () {
    test('stat level progression follows 80 + (L-1)*40 curve', () {
      final lv1 = engine.statLevelProgress(0);
      expect(lv1.level, 1);
      expect(lv1.xpForNextLevel, 80);

      final lv2 = engine.statLevelProgress(80);
      expect(lv2.level, 2);
      expect(lv2.currentLevelXp, 0);
      expect(lv2.xpForNextLevel, 120);

      final lv3 = engine.statLevelProgress(200); // 80 + 120
      expect(lv3.level, 3);
      expect(lv3.xpForNextLevel, 160);
    });

    test('player level and rank thresholds advance accurately', () {
      expect(engine.rankForLevel(1), PlayerRank.e);
      expect(engine.rankForLevel(5), PlayerRank.d);
      expect(engine.rankForLevel(10), PlayerRank.c);
      expect(engine.rankForLevel(20), PlayerRank.b);
      expect(engine.rankForLevel(35), PlayerRank.a);
      expect(engine.rankForLevel(55), PlayerRank.s);
      expect(engine.rankForLevel(80), PlayerRank.national);
      expect(engine.rankForLevel(100), PlayerRank.monarch);

      final p1 = engine.playerLevelProgress(0);
      expect(p1.level, 1);
      expect(p1.xpForNextLevel, 150);

      final p2 = engine.playerLevelProgress(150);
      expect(p2.level, 2);
      expect(p2.xpForNextLevel, 225);
    });

    test('consistency XP multiplier rewards Optimal standing and pauses on Failed', () {
      QuestConsistencyReport makeReport(ConsistencyStatus status, double score) {
        return QuestConsistencyReport(
          questId: 'q1',
          status: status,
          score: score,
          completedCount: 9,
          scheduledCount: 10,
          missedCount: 1,
          threshold: 0.70,
          windowDays: 14,
          graceDays: 3,
          evaluatedUnits: 10,
          remainingMissBuffer: 2,
          isScheduledToday: true,
          isCompletedToday: false,
          isFrozenToday: false,
          windowStartKey: '2026-01-01',
          windowEndKey: '2026-01-14',
          dailySnapshots: const [],
        );
      }

      expect(
        engine.consistencyXpMultiplier(makeReport(ConsistencyStatus.optimal, 0.92)),
        1.20,
      );
      expect(
        engine.consistencyXpMultiplier(makeReport(ConsistencyStatus.optimal, 0.84)),
        1.10,
      );
      expect(
        engine.consistencyXpMultiplier(makeReport(ConsistencyStatus.atRisk, 0.74)),
        1.0,
      );
      expect(
        engine.consistencyXpMultiplier(makeReport(ConsistencyStatus.failed, 0.50)),
        1.0,
      );
    });

    test('evaluates unlockable titles accurately', () {
      final stats = [
        for (var i = 0; i < 3; i++)
          CustomStat(
            id: 's$i',
            name: 'Stat $i',
            code: 'S$i',
            iconKey: 'bolt',
            colorHex: 0xFF00E5FF,
            description: '',
            totalXp: 250, // Level 3
            sortOrder: i,
            isArchived: false,
            createdAt: DateTime(2026, 1, 1),
          ),
      ];

      final unlocked = engine.evaluateNewTitles(
        existingTitleIds: {'title_awakened'},
        playerLevel: 12,
        stats: stats,
        totalCompletedLogs: 5,
        consistencySummary: const OverallConsistencySummary(
          overallScore: 0.90,
          optimalCount: 2,
          atRiskCount: 0,
          failedCount: 0,
          calibratingCount: 0,
          totalActiveQuests: 2,
          isCurrentlyFrozen: false,
        ),
        penaltyRecoveries: 1,
        bosses: [
          BossGoal(
            id: 'b1',
            title: 'Ship App',
            description: '',
            rank: BossRank.b,
            isCompleted: true,
            createdAt: DateTime(2026, 1, 1),
            statRewards: const [],
            steps: const [],
          ),
        ],
      );

      final ids = unlocked.map((t) => t.id).toSet();
      expect(ids, containsAll([
        'title_first_blood',
        'title_iron_consistency',
        'title_penalty_survivor',
        'title_dungeon_conqueror',
        'title_polymath',
        'title_c_rank',
      ]));
      expect(ids, isNot(contains('title_awakened')));
    });
  });
}
