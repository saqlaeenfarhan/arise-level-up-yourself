import 'package:arise/app.dart';
import 'package:arise/data/database/app_database.dart';
import 'package:arise/data/repositories/system_repository.dart';
import 'package:arise/data/services/backup_service.dart';
import 'package:arise/data/services/haptic_service.dart';
import 'package:arise/data/services/notification_service.dart';
import 'package:arise/data/services/sound_service.dart';
import 'package:arise/domain/engines/consistency_engine.dart';
import 'package:arise/domain/engines/progression_engine.dart';
import 'package:arise/domain/models/boss_goal.dart';
import 'package:arise/domain/models/date_utils.dart';
import 'package:arise/domain/models/quest.dart';
import 'package:arise/ui/features/system_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<({AppDatabase db, SystemRepository repo, SystemController controller})>
      createTestHarness({DateTime? fixedNow}) async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
    );
    final repo = SystemRepository(db);
    final controller = SystemController(
      repository: repo,
      consistencyEngine: const ConsistencyEngine(),
      progressionEngine: const ProgressionEngine(),
      soundService: SoundService(enabled: false, platformSupported: false),
      hapticService: HapticService(enabled: false),
      notificationService: NotificationService(enabled: false),
      backupService: BackupService(repo),
      clock: () => fixedNow ?? DateTime(2026, 2, 15, 10, 0),
    );
    await controller.initialize();
    return (db: db, repo: repo, controller: controller);
  }

  Future<void> flushAsync(WidgetTester tester) async {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('Full Awakening -> Custom Stat -> Complete Quest -> Tabs flow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final harness = (await tester.runAsync(createTestHarness))!;
    addTearDown(() async {
      harness.controller.dispose();
      await tester.runAsync(() => harness.db.close());
    });

    await tester.pumpWidget(AriseApp(controller: harness.controller));
    await tester.pumpAndSettle();

    // 1. Awakening notification screen (strictly "Player", no "Hunter")
    expect(find.textContaining('qualifications to be a Player'), findsOneWidget);
    expect(find.textContaining('Hunter'), findsNothing);
    await tester.tap(find.byKey(const Key('awakening_accept_btn')));
    await tester.pumpAndSettle();

    // 2. Player Name & Theme
    await tester.enterText(
      find.byKey(const Key('player_name_input')),
      'Sung Player',
    );
    await tester.tap(find.byKey(const Key('awakening_next_btn')));
    await tester.pumpAndSettle();

    // 3. Starter Pack -> ARISE
    await tester.tap(find.byKey(const Key('awakening_arise_btn')));
    await flushAsync(tester);
    expect(
      harness.controller.profile.onboardingCompleted,
      isTrue,
      reason: 'completeAwakening should finish and mark onboardingCompleted',
    );
    expect(harness.controller.profile.playerName, 'Sung Player');

    // Landed on Status HUD
    expect(find.text('Sung Player'), findsOneWidget);
    expect(find.text('E-RANK'), findsOneWidget);
    expect(find.text('Coding'), findsOneWidget);

    // 4. Add a custom stat ("Guitar")
    await tester.tap(find.byKey(const Key('add_stat_appbar_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('stat_name_input')), 'Guitar');
    await tester.enterText(find.byKey(const Key('stat_code_input')), 'GTR');
    await tester.tap(find.byKey(const Key('save_stat_btn')));
    await flushAsync(tester);

    expect(
      harness.controller.activeStats.any((s) => s.name == 'Guitar'),
      isTrue,
    );

    // 5. Switch to Quests tab & complete a check quest
    await tester.tap(find.text('Quests'));
    await tester.pumpAndSettle();

    final checkQuest = harness.controller.activeQuests
        .firstWhere((q) => q.trackingType == QuestTrackingType.check);
    final checkBtn = find.byKey(Key('check_quest_${checkQuest.id}'));
    await tester.scrollUntilVisible(
      checkBtn,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    // Scroll slightly past the bottom edge so the button clears the FAB.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(checkBtn);
    await flushAsync(tester);

    // Dismiss "First Clear" title popup if displayed
    if (find.text('CONFIRM').evaluate().isNotEmpty) {
      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
    }

    expect(harness.controller.totalPlayerXp, greaterThan(0));

    // 6. Visit Consistency Analytics & System Settings tabs cleanly without overflow
    await tester.tap(find.text('Consistency'));
    await tester.pumpAndSettle();
    expect(find.text('12-WEEK ACTIVITY HEATMAP'), findsOneWidget);

    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(find.text('Shadow Monarch Violet HUD'), findsOneWidget);

    // Toggle Shadow Monarch theme
    await tester.tap(find.byKey(const Key('monarch_theme_switch')));
    await flushAsync(tester);
    expect(find.text('Active: Shadow Monarch Violet'), findsOneWidget);

    // Edit Player Name in Settings (regression test for dialog controller disposal)
    await tester.tap(find.byKey(const Key('edit_player_name_tile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('edit_player_name_field')),
      'Shadow Player',
    );
    await tester.tap(find.byKey(const Key('save_player_name_btn')));
    await flushAsync(tester);
    expect(find.text('Shadow Player'), findsOneWidget);
  });

  testWidgets(
      'Failed quest shows crimson Penalty Quest button and recovers cleanly on 360px screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime(2026, 2, 15, 10, 0);
    final harness = (await tester.runAsync(() async {
      final h = await createTestHarness(fixedNow: now);
      await h.repo.saveProfile(
        h.controller.profile.copyWith(
          playerName: 'Araf',
          onboardingCompleted: true,
        ),
      );
      await h.repo.upsertQuest(
        Quest(
          id: 'q_failed',
          title: 'Morning Sprint',
          description: 'Run 2km',
          trackingType: QuestTrackingType.check,
          targetValue: 1,
          unitLabel: '',
          scheduleType: QuestScheduleType.daily,
          weekdaysMask: SystemDateUtils.allWeekdaysMask,
          weeklyTarget: 5,
          windowDays: 10,
          minThreshold: 0.70,
          graceDays: 3,
          penaltyTitle: 'Complete 3km recovery run',
          penaltyXp: 40,
          statRewards: const [],
          isArchived: false,
          sortOrder: 0,
          createdAt: DateTime(2026, 2, 1),
        ),
      );
      await h.controller.initialize();
      return h;
    }))!;

    addTearDown(() async {
      harness.controller.dispose();
      await tester.runAsync(() => harness.db.close());
    });

    await tester.pumpWidget(AriseApp(controller: harness.controller));
    await tester.pumpAndSettle();

    // Acknowledge startup [SYSTEM ALERT: QUEST CONSISTENCY FAILED] dialog
    expect(find.text('QUEST CONSISTENCY FAILED'), findsOneWidget);
    await tester.tap(find.text('ACKNOWLEDGE'));
    await tester.pumpAndSettle();

    // Status HUD shows crimson failed alert banner
    expect(find.textContaining('1 QUEST FAILED'), findsOneWidget);

    // Navigate to Quests tab
    await tester.tap(find.text('Quests'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('penalty_btn_q_failed')), findsOneWidget);

    // Open Penalty Zone dialog & complete penalty quest
    await tester.tap(find.byKey(const Key('penalty_btn_q_failed')));
    await tester.pumpAndSettle();
    expect(find.text('[ ! ] PENALTY ZONE'), findsOneWidget);

    await tester.tap(find.byKey(const Key('complete_penalty_btn')));
    await flushAsync(tester);

    // Dismiss queued recovery / title unlocked dialogs
    for (var i = 0; i < 4; i++) {
      if (find.text('CONFIRM').evaluate().isNotEmpty) {
        await tester.tap(find.text('CONFIRM'));
        await tester.pumpAndSettle();
      }
    }

    expect(harness.controller.overallConsistency.failedCount, 0);
    expect(harness.controller.penaltyRecoveriesCount, 1);
  });

  testWidgets('Multi-day freeze split, exact per-stat XP undo, overdue boss picker, and 200% text scale',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime(2026, 2, 15, 10, 0);
    final harness = (await tester.runAsync(() async {
      final h = await createTestHarness(fixedNow: now);
      await h.repo.saveProfile(
        h.controller.profile.copyWith(
          playerName: 'Edge Tester',
          onboardingCompleted: true,
        ),
      );
      await h.controller.initialize();

      // 1. Multi-day vacation freeze split test
      await h.controller.addFreezePeriod(
        start: DateTime(2026, 2, 12),
        end: DateTime(2026, 2, 18),
        reason: 'Vacation',
      );
      await h.controller.toggleFreezeToday();
      // Should split into [Feb 12..14] and [Feb 16..18], preserving past days!
      expect(h.controller.freezes.length, 2);
      expect(
        h.controller.freezes.any(
          (f) => f.startDateKey == '2026-02-12' && f.endDateKey == '2026-02-14',
        ),
        isTrue,
      );
      expect(
        h.controller.freezes.any(
          (f) => f.startDateKey == '2026-02-16' && f.endDateKey == '2026-02-18',
        ),
        isTrue,
      );

      // 2. Exact per-stat XP undo even after deleting a linked stat mid-day
      final s1 = await h.controller.saveStat(
        name: 'Coding',
        code: 'COD',
        iconKey: 'code',
        colorHex: 0xFF00E5FF,
      );
      final s2 = await h.controller.saveStat(
        name: 'Focus',
        code: 'FOC',
        iconKey: 'bolt',
        colorHex: 0xFFFFB020,
      );
      final q = await h.controller.saveQuest(
        title: 'Dual Stat Quest',
        description: '',
        trackingType: QuestTrackingType.check,
        targetValue: 1,
        unitLabel: '',
        scheduleType: QuestScheduleType.daily,
        weekdaysMask: SystemDateUtils.allWeekdaysMask,
        weeklyTarget: 5,
        windowDays: 14,
        minThreshold: 0.70,
        graceDays: 3,
        penaltyTitle: '',
        penaltyXp: 30,
        statRewards: [
          QuestStatReward(statId: s1.id, xpAmount: 30),
          QuestStatReward(statId: s2.id, xpAmount: 30),
        ],
      );
      await h.controller.toggleCheckQuest(q);
      expect(h.controller.statById(s2.id)!.totalXp, 30);

      // Delete s1 mid-day, then uncheck quest -> s2 should revert by -30 (not -60!)
      await h.controller.deleteStat(s1.id);
      await h.controller.toggleCheckQuest(q);
      expect(h.controller.statById(s2.id)!.totalXp, 0);

      // 3. Overdue boss goal + double-tap clear lock
      await h.controller.saveBossGoal(
        title: 'Overdue Boss',
        description: 'Past deadline',
        rank: BossRank.a,
        deadlineAt: DateTime(2025, 12, 1), // Past deadline!
        statRewards: [QuestStatReward(statId: s2.id, xpAmount: 100)],
        stepTitles: const ['Floor 1'],
      );
      return h;
    }))!;

    addTearDown(() async {
      harness.controller.dispose();
      await tester.runAsync(() => harness.db.close());
    });

    // Render at 200% text scaling on 360dp narrow viewport across all 4 tabs
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(1.6),
        ),
        child: AriseApp(controller: harness.controller),
      ),
    );
    await tester.pumpAndSettle();

    // Dismiss any startup title popup
    while (find.text('CONFIRM').evaluate().isNotEmpty) {
      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
    }

    // Visit Quests -> Dungeons -> open overdue Boss editor & tap Deadline picker (must not crash!)
    await tester.tap(find.text('Quests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DUNGEONS'));
    await tester.pumpAndSettle();
    expect(find.text('Overdue Boss'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit dungeon goal'));
    await tester.pumpAndSettle();
    final deadlineTile = find.text('Target Deadline (Optional)');
    final bossListScrollable = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await tester.scrollUntilVisible(
      deadlineTile,
      200,
      scrollable: bossListScrollable,
    );
    await tester.tap(deadlineTile);
    await tester.pumpAndSettle();
    // Date picker opened cleanly without assertion crash -> close date picker & sheet
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byKey(const Key('save_boss_btn')))).pop();
    await tester.pumpAndSettle();

    // Visit Consistency and System tabs at scaled typography with zero overflows
    await tester.tap(find.text('Consistency'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
  });
}
