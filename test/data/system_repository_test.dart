import 'package:arise/data/database/app_database.dart';
import 'package:arise/data/repositories/system_repository.dart';
import 'package:arise/domain/models/boss_goal.dart';
import 'package:arise/domain/models/custom_stat.dart';
import 'package:arise/domain/models/date_utils.dart';
import 'package:arise/domain/models/freeze_period.dart';
import 'package:arise/domain/models/player_profile.dart';
import 'package:arise/domain/models/quest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('SystemRepository (SQLite + JSON Backup)', () {
    late AppDatabase db;
    late SystemRepository repo;

    setUp(() async {
      db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      repo = SystemRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('persists multi-stat quests, bosses, freezes, and round-trips JSON backup', () async {
      await repo.saveProfile(
        PlayerProfile.initial().copyWith(
          playerName: 'Jinwoo',
          themeMode: HudThemeMode.monarch,
          onboardingCompleted: true,
          bonusXp: 45,
        ),
      );

      final statCoding = CustomStat(
        id: 'stat_cod',
        name: 'Coding',
        code: 'COD',
        iconKey: 'code',
        colorHex: 0xFF00E5FF,
        description: 'Engineering',
        totalXp: 120,
        sortOrder: 0,
        isArchived: false,
        createdAt: DateTime(2026, 1, 1),
      );
      final statFocus = CustomStat(
        id: 'stat_foc',
        name: 'Focus',
        code: 'FOC',
        iconKey: 'bolt',
        colorHex: 0xFFFFB020,
        description: 'Deep work',
        totalXp: 60,
        sortOrder: 1,
        isArchived: false,
        createdAt: DateTime(2026, 1, 1),
      );
      await repo.upsertStat(statCoding);
      await repo.upsertStat(statFocus);

      final quest = Quest(
        id: 'q_code',
        title: 'Deep Coding',
        description: '45 min uninterrupted',
        trackingType: QuestTrackingType.timer,
        targetValue: 45,
        unitLabel: 'min',
        scheduleType: QuestScheduleType.daily,
        weekdaysMask: SystemDateUtils.allWeekdaysMask,
        weeklyTarget: 5,
        windowDays: 14,
        minThreshold: 0.75,
        graceDays: 3,
        penaltyTitle: '60m coding recovery',
        penaltyXp: 35,
        statRewards: const [
          QuestStatReward(statId: 'stat_cod', xpAmount: 40),
          QuestStatReward(statId: 'stat_foc', xpAmount: 20),
        ],
        isArchived: false,
        sortOrder: 0,
        createdAt: DateTime(2026, 1, 1),
      );
      await repo.upsertQuest(quest);

      await repo.upsertQuestLog(
        QuestLog(
          id: 'log_1',
          questId: quest.id,
          dateKey: '2026-01-10',
          progressValue: 45,
          isCompleted: true,
          xpAwarded: 60,
          completedAt: DateTime(2026, 1, 10, 18),
        ),
      );

      await repo.upsertBossGoal(
        BossGoal(
          id: 'boss_1',
          title: 'Launch ARISE',
          description: 'Ship Android & iOS',
          rank: BossRank.a,
          isCompleted: false,
          createdAt: DateTime(2026, 1, 1),
          statRewards: const [
            QuestStatReward(statId: 'stat_cod', xpAmount: 200),
          ],
          steps: const [
            BossStep(
              id: 'bs1',
              bossId: 'boss_1',
              title: 'Build domain engines',
              isCompleted: true,
              sortOrder: 0,
            ),
          ],
        ),
      );

      await repo.upsertFreezePeriod(
        FreezePeriod(
          id: 'fr1',
          startDateKey: '2026-01-12',
          endDateKey: '2026-01-13',
          reason: 'Travel',
          createdAt: DateTime(2026, 1, 12),
        ),
      );

      // Export full JSON snapshot
      final exportedJson = await repo.exportBackupJson();

      // Wipe database completely
      await repo.resetAllData();
      final emptySnap = await repo.loadSnapshot();
      expect(emptySnap.stats, isEmpty);
      expect(emptySnap.quests, isEmpty);
      expect(emptySnap.profile.onboardingCompleted, isFalse);

      // Restore from JSON snapshot
      await repo.importBackupJson(exportedJson);
      final restored = await repo.loadSnapshot();

      expect(restored.profile.playerName, 'Jinwoo');
      expect(restored.profile.themeMode, HudThemeMode.monarch);
      expect(restored.profile.bonusXp, 45);
      expect(restored.stats.length, 2);
      expect(restored.quests.length, 1);
      expect(restored.quests.first.statRewards.length, 2);
      expect(restored.logs.length, 1);
      expect(restored.bosses.length, 1);
      expect(restored.bosses.first.steps.first.isCompleted, isTrue);
      expect(restored.freezes.length, 1);
    });
  });
}
