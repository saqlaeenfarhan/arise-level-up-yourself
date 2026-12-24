import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/repositories/system_repository.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/haptic_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/sound_service.dart';
import '../../domain/engines/consistency_engine.dart';
import '../../domain/engines/progression_engine.dart';
import '../../domain/engines/starter_packs.dart';
import '../../domain/models/boss_goal.dart';
import '../../domain/models/consistency_report.dart';
import '../../domain/models/custom_stat.dart';
import '../../domain/models/date_utils.dart';
import '../../domain/models/freeze_period.dart';
import '../../domain/models/player_profile.dart';
import '../../domain/models/quest.dart';
import '../../domain/models/system_title.dart';
import '../core/widgets/system_notification_dialog.dart';

class SystemController extends ChangeNotifier {
  SystemController({
    required SystemRepository repository,
    required ConsistencyEngine consistencyEngine,
    required ProgressionEngine progressionEngine,
    required SoundService soundService,
    required HapticService hapticService,
    required NotificationService notificationService,
    required BackupService backupService,
    DateTime Function()? clock,
  })  : _repository = repository,
        _consistencyEngine = consistencyEngine,
        _progressionEngine = progressionEngine,
        _soundService = soundService,
        _hapticService = hapticService,
        _notificationService = notificationService,
        _backupService = backupService,
        _clock = clock ?? DateTime.now;

  final SystemRepository _repository;
  final ConsistencyEngine _consistencyEngine;
  final ProgressionEngine _progressionEngine;
  final SoundService _soundService;
  final HapticService _hapticService;
  final NotificationService _notificationService;
  final BackupService _backupService;
  final DateTime Function() _clock;
  final Uuid _uuid = const Uuid();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  PlayerProfile _profile = PlayerProfile.initial();
  PlayerProfile get profile => _profile;

  List<CustomStat> _stats = const [];
  List<CustomStat> get stats => _stats;
  List<CustomStat> get activeStats =>
      _stats.where((s) => !s.isArchived).toList(growable: false);

  List<Quest> _quests = const [];
  List<Quest> get quests => _quests;
  List<Quest> get activeQuests =>
      _quests.where((q) => !q.isArchived).toList(growable: false);

  List<QuestLog> _logs = const [];
  List<QuestLog> get logs => _logs;

  List<ConsistencyEvent> _events = const [];
  List<ConsistencyEvent> get events => _events;

  List<BossGoal> _bosses = const [];
  List<BossGoal> get bosses => _bosses;

  List<FreezePeriod> _freezes = const [];
  List<FreezePeriod> get freezes => _freezes;

  List<SystemTitle> _titles = const [];
  List<SystemTitle> get titles => _titles;

  Map<String, QuestConsistencyReport> _questReports = const {};
  Map<String, QuestConsistencyReport> get questReports => _questReports;

  Map<String, QuestLog> _todayLogsByQuest = const {};
  Map<String, QuestLog> get todayLogsByQuest => _todayLogsByQuest;

  OverallConsistencySummary _overallConsistency =
      const OverallConsistencySummary(
    overallScore: 1.0,
    optimalCount: 0,
    atRiskCount: 0,
    failedCount: 0,
    calibratingCount: 0,
    totalActiveQuests: 0,
    isCurrentlyFrozen: false,
  );
  OverallConsistencySummary get overallConsistency => _overallConsistency;

  List<HeatmapDayCell> _heatmapCells = const [];
  List<HeatmapDayCell> get heatmapCells => _heatmapCells;

  ProgressionEngine get progressionEngine => _progressionEngine;
  ConsistencyEngine get consistencyEngine => _consistencyEngine;
  SoundService get soundService => _soundService;
  NotificationService get notificationService => _notificationService;

  DateTime get now => _clock();
  String get todayKey => SystemDateUtils.toDateKey(now);

  int get totalPlayerXp => _progressionEngine.computeTotalPlayerXp(
        stats: _stats,
        bonusXp: _profile.bonusXp,
      );

  LevelProgress get playerLevel =>
      _progressionEngine.playerLevelProgress(totalPlayerXp);

  PlayerRank get playerRank =>
      _progressionEngine.rankForLevel(playerLevel.level);

  int get totalCompletedQuestLogs =>
      _logs.where((l) => l.isCompleted).length;

  int get penaltyRecoveriesCount => _events
      .where((e) => e.eventType == ConsistencyEventType.penaltyRecovered)
      .length;

  final Queue<SystemPopupEvent> _popupQueue = Queue<SystemPopupEvent>();
  bool get hasPendingPopup => _popupQueue.isNotEmpty;

  SystemPopupEvent? dequeuePopup() {
    if (_popupQueue.isEmpty) return null;
    final next = _popupQueue.removeFirst();
    return next;
  }

  void _enqueuePopup(SystemPopupEvent event) {
    _popupQueue.add(event);
  }

  CustomStat? statById(String id) {
    for (final stat in _stats) {
      if (stat.id == id) return stat;
    }
    return null;
  }

  QuestLog? todayLogForQuest(String questId) => _todayLogsByQuest[questId];

  QuestConsistencyReport? reportForQuest(String questId) =>
      _questReports[questId];

  Future<void> initialize() async {
    await _notificationService.initialize();
    await _reloadState(checkFailures: true, checkTitles: false);
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> _reloadState({
    bool checkFailures = false,
    bool checkTitles = false,
    bool syncNotifications = false,
  }) async {
    final snapshot = await _repository.loadSnapshot();
    _profile = snapshot.profile;
    _stats = snapshot.stats;
    _quests = snapshot.quests;
    _logs = snapshot.logs;
    _events = snapshot.events;
    _bosses = snapshot.bosses;
    _freezes = snapshot.freezes;
    _titles = snapshot.titles;

    _soundService.setEnabled(_profile.soundEnabled);
    _hapticService.setEnabled(_profile.hapticsEnabled);

    _recomputeDerived();

    if (checkFailures && _profile.onboardingCompleted) {
      await _recordNewFailuresIfAny();
    }

    if (checkTitles && _profile.onboardingCompleted) {
      await _checkAndUnlockTitles();
    }

    if (syncNotifications && _profile.onboardingCompleted) {
      await _syncNotifications();
    }
  }

  void _recomputeDerived() {
    final currentNow = now;
    final keyToday = SystemDateUtils.toDateKey(currentNow);

    final logsByQuest = <String, List<QuestLog>>{};
    final todayMap = <String, QuestLog>{};
    for (final log in _logs) {
      logsByQuest.putIfAbsent(log.questId, () => <QuestLog>[]).add(log);
      if (log.dateKey == keyToday) {
        todayMap[log.questId] = log;
      }
    }
    _todayLogsByQuest = todayMap;

    final reports = <String, QuestConsistencyReport>{};
    for (final quest in _quests) {
      reports[quest.id] = _consistencyEngine.evaluateQuest(
        quest: quest,
        logs: logsByQuest[quest.id] ?? const [],
        freezes: _freezes,
        now: currentNow,
      );
    }
    _questReports = reports;

    _overallConsistency = _consistencyEngine.evaluateOverall(
      activeQuests: activeQuests,
      reports: reports,
      freezes: _freezes,
      now: currentNow,
    );

    _heatmapCells = _consistencyEngine.buildHeatmap(
      quests: _quests,
      logs: _logs,
      freezes: _freezes,
      events: _events,
      weeks: 12,
      now: currentNow,
    );
  }

  Future<void> _recordNewFailuresIfAny() async {
    final keyToday = todayKey;
    final newlyFailed = <Quest>[];

    for (final quest in activeQuests) {
      final report = _questReports[quest.id];
      if (report == null || report.status != ConsistencyStatus.failed) continue;
      final alreadyRecorded = _events.any(
        (e) =>
            e.questId == quest.id &&
            e.eventType == ConsistencyEventType.failed &&
            e.dateKey == keyToday,
      );
      if (!alreadyRecorded) {
        final event = ConsistencyEvent(
          id: _uuid.v4(),
          questId: quest.id,
          eventType: ConsistencyEventType.failed,
          dateKey: keyToday,
          scoreSnapshot: report.score,
          note:
              'Dropped to ${report.scorePercent}% (threshold ${report.thresholdPercent}%).',
          createdAt: now,
        );
        await _repository.insertConsistencyEvent(event);
        _events = [event, ..._events];
        newlyFailed.add(quest);
      }
    }

    if (newlyFailed.isNotEmpty) {
      await _soundService.play(SystemSoundCue.alertFailed);
      await _hapticService.heavy();
      _enqueuePopup(
        SystemPopupEvent(
          header: 'SYSTEM ALERT',
          title: 'QUEST CONSISTENCY FAILED',
          message: newlyFailed.length == 1
              ? '"${newlyFailed.first.title}" dropped below its consistency threshold. Complete its Penalty Quest to recover immediately, or rebuild naturally over upcoming days.'
              : '${newlyFailed.length} quests dropped below their consistency threshold. Penalty Quests are available to restore standing.',
          tone: SystemAlertTone.danger,
          highlights: newlyFailed.map((q) => '[FAILED] ${q.title}').toList(),
          buttonLabel: 'ACKNOWLEDGE',
        ),
      );
    }
  }

  Future<void> _checkAndUnlockTitles() async {
    final existingIds = _titles.map((t) => t.id).toSet();
    final newlyUnlocked = _progressionEngine.evaluateNewTitles(
      existingTitleIds: existingIds,
      playerLevel: playerLevel.level,
      stats: _stats,
      totalCompletedLogs: totalCompletedQuestLogs,
      consistencySummary: _overallConsistency,
      penaltyRecoveries: penaltyRecoveriesCount,
      bosses: _bosses,
      now: now,
    );
    if (newlyUnlocked.isEmpty) return;

    for (final title in newlyUnlocked) {
      await _repository.upsertTitle(title);
    }
    _titles = [..._titles, ...newlyUnlocked];
    for (final title in newlyUnlocked) {
      if (title.id == 'title_awakened') continue;
      _enqueuePopup(
        SystemPopupEvent(
          header: 'TITLE ACQUIRED',
          title: title.title,
          message: title.description,
          tone: SystemAlertTone.info,
          highlights: const ['NEW PLAYER TITLE UNLOCKED'],
        ),
      );
    }
  }

  Future<void> _syncNotifications() async {
    final remaining = activeQuests.where((q) {
      final report = _questReports[q.id];
      return report != null &&
          report.isScheduledToday &&
          !report.isCompletedToday;
    }).length;
    await _notificationService.syncReminders(
      enabled: _profile.notificationsEnabled,
      dailyReminderMinutes: _profile.dailyReminderMinutes,
      activeQuests: activeQuests,
      remainingTodayCount: remaining,
    );
  }

  // ---------------------------------------------------------------------------
  // Awakening Onboarding
  // ---------------------------------------------------------------------------

  Future<void> completeAwakening({
    required String playerName,
    required HudThemeMode themeMode,
    required StarterPack starterPack,
  }) async {
    final timestamp = now;
    final cleanName = playerName.trim().isEmpty ? 'Player' : playerName.trim();

    final statIdByKey = <String, String>{};
    for (var i = 0; i < starterPack.stats.length; i++) {
      final tpl = starterPack.stats[i];
      final id = _uuid.v4();
      statIdByKey[tpl.key] = id;
      await _repository.upsertStat(
        CustomStat(
          id: id,
          name: tpl.name,
          code: tpl.code,
          iconKey: tpl.iconKey,
          colorHex: tpl.colorHex,
          description: tpl.description,
          totalXp: 0,
          sortOrder: i,
          isArchived: false,
          createdAt: timestamp,
        ),
      );
    }

    for (var i = 0; i < starterPack.quests.length; i++) {
      final tpl = starterPack.quests[i];
      final rewards = tpl.statXpByKey.entries
          .where((e) => statIdByKey.containsKey(e.key))
          .map(
            (e) => QuestStatReward(
              statId: statIdByKey[e.key]!,
              xpAmount: e.value,
            ),
          )
          .toList();
      await _repository.upsertQuest(
        Quest(
          id: _uuid.v4(),
          title: tpl.title,
          description: tpl.description,
          trackingType: tpl.trackingType,
          targetValue: tpl.targetValue,
          unitLabel: tpl.unitLabel,
          scheduleType: tpl.scheduleType,
          weekdaysMask: tpl.weekdaysMask,
          weeklyTarget: tpl.weeklyTarget,
          windowDays: _profile.defaultWindowDays,
          minThreshold: _profile.defaultThreshold,
          graceDays: _profile.defaultGraceDays,
          penaltyTitle: tpl.penaltyTitle,
          penaltyXp: 30,
          statRewards: rewards,
          isArchived: false,
          sortOrder: i,
          createdAt: timestamp,
        ),
      );
    }

    for (final tpl in starterPack.bosses) {
      final bossId = _uuid.v4();
      final rewards = tpl.statXpByKey.entries
          .where((e) => statIdByKey.containsKey(e.key))
          .map(
            (e) => QuestStatReward(
              statId: statIdByKey[e.key]!,
              xpAmount: e.value,
            ),
          )
          .toList();
      final steps = List.generate(
        tpl.steps.length,
        (idx) => BossStep(
          id: _uuid.v4(),
          bossId: bossId,
          title: tpl.steps[idx],
          isCompleted: false,
          sortOrder: idx,
        ),
      );
      await _repository.upsertBossGoal(
        BossGoal(
          id: bossId,
          title: tpl.title,
          description: tpl.description,
          rank: tpl.rank,
          isCompleted: false,
          createdAt: timestamp,
          statRewards: rewards,
          steps: steps,
        ),
      );
    }

    await _repository.upsertTitle(
      SystemTitle(
        id: 'title_awakened',
        title: 'The Awakened',
        description: 'Accepted the System and began tracking real-life stats.',
        isCustom: false,
        unlockedAt: timestamp,
      ),
    );

    await _repository.saveProfile(
      _profile.copyWith(
        playerName: cleanName,
        themeMode: themeMode,
        activeTitle: 'The Awakened',
        onboardingCompleted: true,
      ),
    );

    await _reloadState(syncNotifications: true);
    await _soundService.play(SystemSoundCue.levelUp);
    await _hapticService.medium();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Custom Stats CRUD
  // ---------------------------------------------------------------------------

  Future<CustomStat> saveStat({
    String? existingId,
    required String name,
    required String code,
    required String iconKey,
    required int colorHex,
    String description = '',
  }) async {
    final existing = existingId != null ? statById(existingId) : null;
    final cleanCode = code.trim().isEmpty
        ? name.trim().substring(0, name.trim().length.clamp(1, 3)).toUpperCase()
        : code.trim().toUpperCase();

    final stat = existing != null
        ? existing.copyWith(
            name: name.trim(),
            code: cleanCode,
            iconKey: iconKey,
            colorHex: colorHex,
            description: description.trim(),
          )
        : CustomStat(
            id: _uuid.v4(),
            name: name.trim(),
            code: cleanCode,
            iconKey: iconKey,
            colorHex: colorHex,
            description: description.trim(),
            totalXp: 0,
            sortOrder: _stats.length,
            isArchived: false,
            createdAt: now,
          );

    await _repository.upsertStat(stat);
    await _reloadState();
    await _hapticService.light();
    notifyListeners();
    return stat;
  }

  Future<void> deleteStat(String statId) async {
    await _repository.deleteStat(statId);
    await _reloadState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Quests CRUD & Daily Logging
  // ---------------------------------------------------------------------------

  Future<Quest> saveQuest({
    String? existingId,
    required String title,
    required String description,
    required QuestTrackingType trackingType,
    required int targetValue,
    required String unitLabel,
    required QuestScheduleType scheduleType,
    required int weekdaysMask,
    required int weeklyTarget,
    required int windowDays,
    required double minThreshold,
    required int graceDays,
    required String penaltyTitle,
    required int penaltyXp,
    required List<QuestStatReward> statRewards,
    int? reminderMinutes,
  }) async {
    final existing = existingId == null
        ? null
        : _quests.where((q) => q.id == existingId).firstOrNull;

    final quest = existing != null
        ? existing.copyWith(
            title: title.trim(),
            description: description.trim(),
            trackingType: trackingType,
            targetValue: targetValue.clamp(1, 100000),
            unitLabel: unitLabel.trim(),
            scheduleType: scheduleType,
            weekdaysMask: weekdaysMask,
            weeklyTarget: weeklyTarget.clamp(1, 7),
            windowDays: windowDays.clamp(3, 90),
            minThreshold: minThreshold.clamp(0.40, 0.95),
            graceDays: graceDays.clamp(0, 14),
            penaltyTitle: penaltyTitle.trim(),
            penaltyXp: penaltyXp.clamp(0, 500),
            statRewards: statRewards,
            reminderMinutes: reminderMinutes,
            clearReminder: reminderMinutes == null,
          )
        : Quest(
            id: _uuid.v4(),
            title: title.trim(),
            description: description.trim(),
            trackingType: trackingType,
            targetValue: targetValue.clamp(1, 100000),
            unitLabel: unitLabel.trim(),
            scheduleType: scheduleType,
            weekdaysMask: weekdaysMask,
            weeklyTarget: weeklyTarget.clamp(1, 7),
            windowDays: windowDays.clamp(3, 90),
            minThreshold: minThreshold.clamp(0.40, 0.95),
            graceDays: graceDays.clamp(0, 14),
            penaltyTitle: penaltyTitle.trim(),
            penaltyXp: penaltyXp.clamp(0, 500),
            statRewards: statRewards,
            reminderMinutes: reminderMinutes,
            isArchived: false,
            sortOrder: _quests.length,
            createdAt: now,
          );

    await _repository.upsertQuest(quest);
    await _reloadState(syncNotifications: true);
    await _hapticService.light();
    notifyListeners();
    return quest;
  }

  Future<void> deleteQuest(String questId) async {
    await _repository.deleteQuest(questId);
    await _reloadState(syncNotifications: true);
    notifyListeners();
  }

  Future<void> toggleCheckQuest(Quest quest) async {
    final existing = todayLogForQuest(quest.id);
    final nextDone = !(existing?.isCompleted ?? false);
    await updateQuestProgress(quest, nextDone ? quest.targetValue : 0);
  }

  Future<void> incrementQuestProgress(Quest quest, int delta) async {
    final existing = todayLogForQuest(quest.id);
    final current = existing?.progressValue ?? 0;
    final next = (current + delta).clamp(0, 999999);
    await updateQuestProgress(quest, next);
  }

  Future<void> updateQuestProgress(Quest quest, int newProgress) async {
    final prevLevel = playerLevel.level;
    final prevRank = playerRank;
    final clamped = newProgress.clamp(0, 999999);
    final existing = todayLogForQuest(quest.id);
    final wasCompleted = existing?.isCompleted ?? false;
    final isNowCompleted = clamped >= quest.targetValue;

    final report = _questReports[quest.id];
    final multiplier = _progressionEngine.consistencyXpMultiplier(report);

    int xpAwarded = existing?.xpAwarded ?? 0;
    final statDeltas = <String, int>{};

    if (!wasCompleted && isNowCompleted) {
      var totalAwarded = 0;
      for (final reward in quest.statRewards) {
        final xp = _progressionEngine.applyMultiplier(
          reward.xpAmount,
          multiplier,
        );
        statDeltas[reward.statId] = (statDeltas[reward.statId] ?? 0) + xp;
        totalAwarded += xp;
      }
      xpAwarded = totalAwarded;
    } else if (wasCompleted && !isNowCompleted) {
      // Undo XP cleanly if player unchecks or reduces below target today.
      final ratio = quest.totalBaseXp > 0
          ? (existing?.xpAwarded ?? quest.totalBaseXp) / quest.totalBaseXp
          : 1.0;
      for (final reward in quest.statRewards) {
        final xp = (reward.xpAmount * ratio).round();
        statDeltas[reward.statId] = (statDeltas[reward.statId] ?? 0) - xp;
      }
      xpAwarded = 0;
    }

    final log = QuestLog(
      id: existing?.id ?? _uuid.v4(),
      questId: quest.id,
      dateKey: todayKey,
      progressValue: clamped,
      isCompleted: isNowCompleted,
      xpAwarded: xpAwarded,
      completedAt: isNowCompleted ? (existing?.completedAt ?? now) : null,
    );

    await _repository.upsertQuestLog(log);
    if (statDeltas.isNotEmpty) {
      await _repository.addXpToStats(statDeltas);
    }

    await _reloadState(checkTitles: true, syncNotifications: true);

    if (!wasCompleted && isNowCompleted) {
      await _hapticService.medium();
      await _checkLevelAndRankUp(prevLevel, prevRank);
      if (playerLevel.level == prevLevel) {
        await _soundService.play(SystemSoundCue.questComplete);
      }
    } else {
      await _hapticService.light();
    }

    notifyListeners();
  }

  Future<void> _checkLevelAndRankUp(int prevLevel, PlayerRank prevRank) async {
    final newLevel = playerLevel.level;
    final newRank = playerRank;
    if (newLevel > prevLevel) {
      await _soundService.play(SystemSoundCue.levelUp);
      await _hapticService.heavy();
      final rankChanged = newRank != prevRank;
      _enqueuePopup(
        SystemPopupEvent(
          header: rankChanged ? 'RANK PROMOTION' : 'LEVEL UP!',
          title: rankChanged
              ? 'LEVEL $newLevel • ${newRank.label}'
              : 'LEVEL $newLevel REACHED',
          message: rankChanged
              ? 'Your real-life progression has elevated you to ${newRank.label}. Keep pushing your custom stats.'
              : 'All stats and quests are paying off, ${_profile.playerName}. Your Player Level has increased!',
          tone: SystemAlertTone.levelUp,
          highlights: [
            'LV.$prevLevel → LV.$newLevel',
            if (rankChanged) '${prevRank.label} → ${newRank.label}',
          ],
          buttonLabel: 'ARISE',
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Penalty Quest Recovery & Window Reset
  // ---------------------------------------------------------------------------

  Future<void> completePenaltyQuest(Quest quest) async {
    final prevLevel = playerLevel.level;
    final prevRank = playerRank;
    final report = _questReports[quest.id];
    final updatedQuest = quest.copyWith(windowResetAt: now);

    await _repository.upsertQuest(updatedQuest);
    await _repository.insertConsistencyEvent(
      ConsistencyEvent(
        id: _uuid.v4(),
        questId: quest.id,
        eventType: ConsistencyEventType.penaltyRecovered,
        dateKey: todayKey,
        scoreSnapshot: report?.score ?? 0.0,
        note: 'Survived Penalty Quest: ${quest.effectivePenaltyTitle}',
        createdAt: now,
      ),
    );

    if (quest.penaltyXp > 0) {
      await _repository.saveProfile(
        _profile.copyWith(bonusXp: _profile.bonusXp + quest.penaltyXp),
      );
    }

    await _reloadState(checkTitles: true, syncNotifications: true);
    await _soundService.play(SystemSoundCue.questComplete);
    await _hapticService.heavy();
    await _checkLevelAndRankUp(prevLevel, prevRank);

    _enqueuePopup(
      SystemPopupEvent(
        header: 'PENALTY ZONE CLEARED',
        title: 'STANDING RESTORED',
        message:
            '"${quest.title}" has exited FAILED status with a fresh rolling window baseline.',
        tone: SystemAlertTone.bossCleared,
        highlights: [
          if (quest.penaltyXp > 0) '+${quest.penaltyXp} BONUS XP',
          'FAILED STATUS CLEARED',
        ],
      ),
    );

    notifyListeners();
  }

  Future<void> resetQuestWindow(Quest quest) async {
    final report = _questReports[quest.id];
    await _repository.upsertQuest(quest.copyWith(windowResetAt: now));
    await _repository.insertConsistencyEvent(
      ConsistencyEvent(
        id: _uuid.v4(),
        questId: quest.id,
        eventType: ConsistencyEventType.windowReset,
        dateKey: todayKey,
        scoreSnapshot: report?.score ?? 0.0,
        note: 'Manual rolling window reset.',
        createdAt: now,
      ),
    );
    await _reloadState(syncNotifications: true);
    await _hapticService.light();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Dungeon / Boss Goals
  // ---------------------------------------------------------------------------

  Future<BossGoal> saveBossGoal({
    String? existingId,
    required String title,
    required String description,
    required BossRank rank,
    DateTime? deadlineAt,
    required List<QuestStatReward> statRewards,
    required List<String> stepTitles,
  }) async {
    final existing = existingId == null
        ? null
        : _bosses.where((b) => b.id == existingId).firstOrNull;
    final bossId = existing?.id ?? _uuid.v4();

    final existingByTitle = <String, bool>{
      if (existing != null)
        for (final s in existing.steps) s.title: s.isCompleted,
    };

    final steps = <BossStep>[];
    for (var i = 0; i < stepTitles.length; i++) {
      final clean = stepTitles[i].trim();
      if (clean.isEmpty) continue;
      steps.add(
        BossStep(
          id: _uuid.v4(),
          bossId: bossId,
          title: clean,
          isCompleted: existingByTitle[clean] ?? false,
          sortOrder: i,
        ),
      );
    }

    final boss = BossGoal(
      id: bossId,
      title: title.trim(),
      description: description.trim(),
      rank: rank,
      deadlineAt: deadlineAt,
      isCompleted: existing?.isCompleted ?? false,
      completedAt: existing?.completedAt,
      createdAt: existing?.createdAt ?? now,
      statRewards: statRewards,
      steps: steps,
    );

    await _repository.upsertBossGoal(boss);
    await _reloadState();
    await _hapticService.light();
    notifyListeners();
    return boss;
  }

  Future<void> toggleBossStep(BossGoal boss, String stepId) async {
    if (boss.isCompleted) return;
    final updatedSteps = boss.steps
        .map(
          (s) => s.id == stepId ? s.copyWith(isCompleted: !s.isCompleted) : s,
        )
        .toList();
    await _repository.upsertBossGoal(boss.copyWith(steps: updatedSteps));
    await _reloadState();
    await _hapticService.selection();
    notifyListeners();
  }

  Future<void> clearBossGoal(BossGoal boss) async {
    if (boss.isCompleted) return;
    final prevLevel = playerLevel.level;
    final prevRank = playerRank;

    final completedSteps =
        boss.steps.map((s) => s.copyWith(isCompleted: true)).toList();
    await _repository.upsertBossGoal(
      boss.copyWith(
        isCompleted: true,
        completedAt: now,
        steps: completedSteps,
      ),
    );

    final statDeltas = <String, int>{};
    for (final reward in boss.statRewards) {
      statDeltas[reward.statId] =
          (statDeltas[reward.statId] ?? 0) + reward.xpAmount;
    }
    if (statDeltas.isNotEmpty) {
      await _repository.addXpToStats(statDeltas);
    }

    await _reloadState(checkTitles: true);
    await _soundService.play(SystemSoundCue.bossCleared);
    await _hapticService.heavy();
    await _checkLevelAndRankUp(prevLevel, prevRank);

    _enqueuePopup(
      SystemPopupEvent(
        header: 'DUNGEON CLEARED',
        title: boss.title,
        message: 'Boss milestone conquered! Direct Stat XP has been awarded.',
        tone: SystemAlertTone.bossCleared,
        highlights: [
          boss.rank.label,
          '+${boss.totalXp} TOTAL XP',
        ],
        buttonLabel: 'CLAIM REWARDS',
      ),
    );

    notifyListeners();
  }

  Future<void> deleteBossGoal(String bossId) async {
    await _repository.deleteBossGoal(bossId);
    await _reloadState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Vacation / Rest Freeze Mode
  // ---------------------------------------------------------------------------

  Future<void> toggleFreezeToday({String reason = 'Rest / Recovery'}) async {
    final today = now;
    final existing = _freezes.where((f) => f.containsDate(today)).toList();
    if (existing.isNotEmpty) {
      for (final f in existing) {
        await _repository.deleteFreezePeriod(f.id);
      }
    } else {
      final key = SystemDateUtils.toDateKey(today);
      await _repository.upsertFreezePeriod(
        FreezePeriod(
          id: _uuid.v4(),
          startDateKey: key,
          endDateKey: key,
          reason: reason,
          createdAt: today,
        ),
      );
    }
    await _reloadState(syncNotifications: true);
    await _hapticService.medium();
    notifyListeners();
  }

  Future<void> addFreezePeriod({
    required DateTime start,
    required DateTime end,
    required String reason,
  }) async {
    final orderedStart = start.isBefore(end) ? start : end;
    final orderedEnd = start.isBefore(end) ? end : start;
    await _repository.upsertFreezePeriod(
      FreezePeriod(
        id: _uuid.v4(),
        startDateKey: SystemDateUtils.toDateKey(orderedStart),
        endDateKey: SystemDateUtils.toDateKey(orderedEnd),
        reason: reason.trim().isEmpty ? 'Vacation / Rest' : reason.trim(),
        createdAt: now,
      ),
    );
    await _reloadState(syncNotifications: true);
    await _hapticService.light();
    notifyListeners();
  }

  Future<void> deleteFreezePeriod(String id) async {
    await _repository.deleteFreezePeriod(id);
    await _reloadState(syncNotifications: true);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Titles & Settings & Backup
  // ---------------------------------------------------------------------------

  Future<void> equipTitle(String title) async {
    await _repository.saveProfile(_profile.copyWith(activeTitle: title));
    await _reloadState();
    await _hapticService.selection();
    notifyListeners();
  }

  Future<void> createCustomTitle(String title, String description) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final item = SystemTitle(
      id: _uuid.v4(),
      title: clean,
      description: description.trim().isEmpty
          ? 'Custom Player Title.'
          : description.trim(),
      isCustom: true,
      unlockedAt: now,
    );
    await _repository.upsertTitle(item);
    await _repository.saveProfile(_profile.copyWith(activeTitle: clean));
    await _reloadState();
    await _hapticService.light();
    notifyListeners();
  }

  Future<void> deleteCustomTitle(SystemTitle title) async {
    if (!title.isCustom) return;
    await _repository.deleteTitle(title.id);
    if (_profile.activeTitle == title.title) {
      await _repository.saveProfile(
        _profile.copyWith(activeTitle: 'The Awakened'),
      );
    }
    await _reloadState();
    notifyListeners();
  }

  Future<void> updateProfile(PlayerProfile updated) async {
    if (updated.notificationsEnabled && !_profile.notificationsEnabled) {
      await _notificationService.requestPermissions();
    }
    await _repository.saveProfile(updated);
    await _reloadState(syncNotifications: true);
    notifyListeners();
  }

  Future<String> exportBackupAndShare() => _backupService.exportAndShareBackup();

  Future<String> generateBackupJson() => _backupService.generateBackupJson();

  Future<bool> pickAndImportBackupFile() async {
    final imported = await _backupService.pickAndImportBackupFile();
    if (imported) {
      await _reloadState(syncNotifications: true);
      await _soundService.play(SystemSoundCue.levelUp);
      notifyListeners();
    }
    return imported;
  }

  Future<void> importBackupJsonString(String jsonText) async {
    await _backupService.importBackupJsonString(jsonText);
    await _reloadState(syncNotifications: true);
    notifyListeners();
  }

  Future<void> resetAllData() async {
    await _repository.resetAllData();
    await _reloadState(syncNotifications: true);
    notifyListeners();
  }

  @override
  void dispose() {
    _soundService.dispose();
    super.dispose();
  }
}
