import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/repositories/system_repository.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/haptic_service.dart';
import '../../data/services/home_widget_sync_service.dart';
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
    HomeWidgetSyncService? homeWidgetSyncService,
    DateTime Function()? clock,
  })  : _repository = repository,
        _consistencyEngine = consistencyEngine,
        _progressionEngine = progressionEngine,
        _soundService = soundService,
        _hapticService = hapticService,
        _notificationService = notificationService,
        _backupService = backupService,
        _homeWidgetSyncService =
            homeWidgetSyncService ?? HomeWidgetSyncService(),
        _clock = clock ?? DateTime.now;

  static const int dailyClearBonusXp = 25;

  final SystemRepository _repository;
  final ConsistencyEngine _consistencyEngine;
  final ProgressionEngine _progressionEngine;
  final SoundService _soundService;
  final HapticService _hapticService;
  final NotificationService _notificationService;
  final BackupService _backupService;
  final HomeWidgetSyncService _homeWidgetSyncService;
  final DateTime Function() _clock;
  final Uuid _uuid = const Uuid();

  final Set<String> _inFlightQuestIds = {};
  final Set<String> _inFlightPenaltyQuestIds = {};
  final Set<String> _inFlightBossIds = {};
  bool _disposed = false;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  PlayerProfile _profile = PlayerProfile.initial();
  PlayerProfile get profile => _profile;

  List<CustomStat> _stats = const [];
  List<CustomStat> get stats => _stats;
  List<CustomStat> get activeStats =>
      _stats.where((s) => !s.isArchived).toList(growable: false);
  List<CustomStat> get archivedStats =>
      _stats.where((s) => s.isArchived).toList(growable: false);

  List<Quest> _quests = const [];
  List<Quest> get quests => _quests;
  List<Quest> get activeQuests =>
      _quests.where((q) => !q.isArchived).toList(growable: false);
  List<Quest> get archivedQuests =>
      _quests.where((q) => q.isArchived).toList(growable: false);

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
  String get yesterdayKey => SystemDateUtils.toDateKey(
        SystemDateUtils.addDays(SystemDateUtils.dateOnly(now), -1),
      );

  bool get dailyBonusClaimedToday => _profile.lastDailyBonusDate == todayKey;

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

  SystemPopupEvent? peekNextPopup() =>
      _popupQueue.isEmpty ? null : _popupQueue.first;

  SystemPopupEvent? dequeuePopup() {
    if (_popupQueue.isEmpty) return null;
    return _popupQueue.removeFirst();
  }

  void _enqueuePopup(SystemPopupEvent event) {
    _popupQueue.add(event);
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  CustomStat? statById(String id) {
    for (final stat in _stats) {
      if (stat.id == id) return stat;
    }
    return null;
  }

  QuestLog? todayLogForQuest(String questId) => _todayLogsByQuest[questId];

  QuestLog? logForQuestOnDate(String questId, String dateKey) {
    if (dateKey == todayKey) return _todayLogsByQuest[questId];
    for (final log in _logs) {
      if (log.questId == questId && log.dateKey == dateKey) {
        return log;
      }
    }
    return null;
  }

  QuestConsistencyReport? reportForQuest(String questId) =>
      _questReports[questId];

  Future<void> initialize() async {
    await _notificationService.initialize();
    await _reloadState(
      checkFailures: true,
      checkTitles: true,
      syncNotifications: true,
    );
    _isInitialized = true;
    _safeNotify();
  }

  /// Refreshes derived consistency reports when the app resumes or crosses midnight.
  Future<void> refreshForCurrentDate() async {
    if (!_isInitialized) return;
    await _reloadState(
      checkFailures: true,
      checkTitles: true,
      syncNotifications: false,
    );
    _safeNotify();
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

    if (syncNotifications) {
      if (_profile.onboardingCompleted) {
        await _syncNotifications();
      } else {
        await _notificationService.cancelAll();
      }
    }

    await _syncHomeWidget();
  }

  Future<void> _syncHomeWidget() async {
    final scheduledToday = activeQuests.where((q) {
      final r = _questReports[q.id];
      return r != null && r.isScheduledToday;
    }).toList();
    final completedToday = scheduledToday
        .where((q) => _questReports[q.id]?.isCompletedToday == true)
        .length;

    await _homeWidgetSyncService.syncHud(
      playerName: _profile.playerName,
      playerLevel: playerLevel.level,
      playerRank: playerRank.label,
      overallConsistencyPercent: _overallConsistency.overallPercent,
      completedToday: completedToday,
      totalScheduledToday: scheduledToday.length,
      failedCount: _overallConsistency.failedCount,
      isFrozenToday: _overallConsistency.isCurrentlyFrozen,
      isMonarchTheme: _profile.themeMode == HudThemeMode.monarch,
    );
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

      // Avoid spamming duplicate failure alerts every day while the player is
      // naturally recovering from an already-recorded unresolved failure.
      final latestEventForQuest =
          _events.where((e) => e.questId == quest.id).firstOrNull;
      final alreadyInUnresolvedFailure = latestEventForQuest != null &&
          latestEventForQuest.eventType == ConsistencyEventType.failed &&
          latestEventForQuest.dateKey.compareTo(report.windowStartKey) >= 0;

      if (!alreadyInUnresolvedFailure) {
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
    final initialStats = <CustomStat>[];
    for (var i = 0; i < starterPack.stats.length; i++) {
      final tpl = starterPack.stats[i];
      final id = _uuid.v4();
      statIdByKey[tpl.key] = id;
      initialStats.add(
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

    final initialQuests = <Quest>[];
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
      initialQuests.add(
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

    final initialBosses = <BossGoal>[];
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
      initialBosses.add(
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

    await _repository.completeAwakeningAtomic(
      profile: _profile.copyWith(
        playerName: cleanName,
        themeMode: themeMode,
        activeTitle: 'The Awakened',
        onboardingCompleted: true,
      ),
      stats: initialStats,
      quests: initialQuests,
      bosses: initialBosses,
      initialTitle: SystemTitle(
        id: 'title_awakened',
        title: 'The Awakened',
        description: 'Accepted the System and began tracking real-life stats.',
        isCustom: false,
        unlockedAt: timestamp,
      ),
    );

    await _reloadState(syncNotifications: true);
    await _soundService.play(SystemSoundCue.levelUp);
    await _hapticService.medium();
    _safeNotify();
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
    final trimmedName = name.trim().isEmpty ? 'Stat' : name.trim();
    final existing = existingId != null ? statById(existingId) : null;
    final cleanCode = code.trim().isNotEmpty
        ? code.trim().toUpperCase()
        : trimmedName.substring(0, math.min(3, trimmedName.length)).toUpperCase();

    final stat = existing != null
        ? existing.copyWith(
            name: trimmedName,
            code: cleanCode,
            iconKey: iconKey,
            colorHex: colorHex,
            description: description.trim(),
          )
        : CustomStat(
            id: _uuid.v4(),
            name: trimmedName,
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
    _safeNotify();
    return stat;
  }

  Future<void> deleteStat(String statId) async {
    await _repository.deleteStat(statId);
    await _reloadState();
    _safeNotify();
  }

  Future<void> toggleArchiveStat(CustomStat stat) async {
    await _repository.upsertStat(stat.copyWith(isArchived: !stat.isArchived));
    await _reloadState();
    await _hapticService.light();
    _safeNotify();
  }

  Future<void> reorderActiveStats(int oldIndex, int newIndex) async {
    final current = List<CustomStat>.from(activeStats);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, current.length - 1);
    if (oldIndex == target) return;

    final moved = current.removeAt(oldIndex);
    current.insert(target, moved);
    final orderedIds = [
      ...current.map((s) => s.id),
      ...archivedStats.map((s) => s.id),
    ];
    await _repository.updateStatSortOrders(orderedIds);
    await _reloadState();
    await _hapticService.selection();
    _safeNotify();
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
    final safeMask = (weekdaysMask & 0x7F) == 0
        ? SystemDateUtils.allWeekdaysMask
        : (weekdaysMask & 0x7F);
    final safeTarget =
        trackingType == QuestTrackingType.check ? 1 : targetValue.clamp(1, 100000);

    final quest = existing != null
        ? existing.copyWith(
            title: title.trim(),
            description: description.trim(),
            trackingType: trackingType,
            targetValue: safeTarget,
            unitLabel: unitLabel.trim(),
            scheduleType: scheduleType,
            weekdaysMask: safeMask,
            weeklyTarget: weeklyTarget.clamp(1, 7),
            windowDays: windowDays.clamp(7, 60),
            minThreshold: minThreshold.clamp(0.40, 0.95),
            graceDays: graceDays.clamp(0, 10),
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
            targetValue: safeTarget,
            unitLabel: unitLabel.trim(),
            scheduleType: scheduleType,
            weekdaysMask: safeMask,
            weeklyTarget: weeklyTarget.clamp(1, 7),
            windowDays: windowDays.clamp(7, 60),
            minThreshold: minThreshold.clamp(0.40, 0.95),
            graceDays: graceDays.clamp(0, 10),
            penaltyTitle: penaltyTitle.trim(),
            penaltyXp: penaltyXp.clamp(0, 500),
            statRewards: statRewards,
            reminderMinutes: reminderMinutes,
            isArchived: false,
            sortOrder: _quests.length,
            createdAt: now,
          );

    await _repository.upsertQuest(quest);
    await _reloadState(checkFailures: true, syncNotifications: true);

    // Reconcile today's log if targetValue or trackingType changed on an existing quest.
    if (existing != null &&
        (existing.targetValue != quest.targetValue ||
            existing.trackingType != quest.trackingType)) {
      final todayLog = todayLogForQuest(quest.id);
      if (todayLog != null) {
        final normalizedProgress = quest.trackingType == QuestTrackingType.check
            ? (todayLog.isCompleted ? 1 : 0)
            : todayLog.progressValue;
        await updateQuestProgress(quest, normalizedProgress);
        return quest;
      }
    }

    await _hapticService.light();
    _safeNotify();
    return quest;
  }

  Future<void> deleteQuest(String questId) async {
    await _repository.deleteQuest(questId);
    await _reloadState(syncNotifications: true);
    _safeNotify();
  }

  Future<void> toggleArchiveQuest(Quest quest) async {
    await _repository.upsertQuest(
      quest.copyWith(isArchived: !quest.isArchived),
    );
    await _reloadState(syncNotifications: true);
    await _hapticService.light();
    _safeNotify();
  }

  Future<void> reorderActiveQuests(int oldIndex, int newIndex) async {
    final current = List<Quest>.from(activeQuests);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, current.length - 1);
    if (oldIndex == target) return;

    final moved = current.removeAt(oldIndex);
    current.insert(target, moved);
    final orderedIds = [
      ...current.map((q) => q.id),
      ...archivedQuests.map((q) => q.id),
    ];
    await _repository.updateQuestSortOrders(orderedIds);
    await _reloadState();
    await _hapticService.selection();
    _safeNotify();
  }

  Future<void> toggleCheckQuest(Quest quest, {String? dateKey}) async {
    final effectiveKey = dateKey ?? todayKey;
    final existing = logForQuestOnDate(quest.id, effectiveKey);
    final nextDone = !(existing?.isCompleted ?? false);
    await updateQuestProgress(
      quest,
      nextDone ? quest.targetValue : 0,
      dateKey: effectiveKey,
    );
  }

  Future<void> incrementQuestProgress(
    Quest quest,
    int delta, {
    String? dateKey,
  }) async {
    final effectiveKey = dateKey ?? todayKey;
    final existing = logForQuestOnDate(quest.id, effectiveKey);
    final current = existing?.progressValue ?? 0;
    final next = (current + delta).clamp(0, 999999);
    await updateQuestProgress(quest, next, dateKey: effectiveKey);
  }

  Future<void> updateQuestProgress(
    Quest quest,
    int newProgress, {
    String? dateKey,
  }) async {
    final effectiveKey = dateKey ?? todayKey;
    final lockKey = '${quest.id}|$effectiveKey';
    if (!_inFlightQuestIds.add(lockKey)) return;
    try {
      final freshQuest =
          _quests.where((q) => q.id == quest.id).firstOrNull ?? quest;
      final prevLevel = playerLevel.level;
      final prevRank = playerRank;
      final clamped = newProgress.clamp(0, 999999);
      final existing = logForQuestOnDate(freshQuest.id, effectiveKey);
      final wasCompleted = existing?.isCompleted ?? false;
      final isNowCompleted = clamped >= freshQuest.targetValue;

      final report = _questReports[freshQuest.id];
      final multiplier = _progressionEngine.consistencyXpMultiplier(report);

      int xpAwarded = existing?.xpAwarded ?? 0;
      Map<String, int> storedStatXp = existing?.statXpAwarded ?? const {};
      final statDeltas = <String, int>{};

      if (!wasCompleted && isNowCompleted) {
        var totalAwarded = 0;
        final awardedMap = <String, int>{};
        for (final reward in freshQuest.statRewards) {
          if (statById(reward.statId) == null) continue;
          final xp = _progressionEngine.applyMultiplier(
            reward.xpAmount,
            multiplier,
          );
          if (xp <= 0) continue;
          statDeltas[reward.statId] = (statDeltas[reward.statId] ?? 0) + xp;
          awardedMap[reward.statId] = (awardedMap[reward.statId] ?? 0) + xp;
          totalAwarded += xp;
        }
        xpAwarded = totalAwarded;
        storedStatXp = awardedMap;
      } else if (wasCompleted && !isNowCompleted) {
        // Exact per-stat reversal when recorded, avoiding any rounding drift
        // or corruption if stats/rewards changed mid-day.
        if (storedStatXp.isNotEmpty) {
          for (final entry in storedStatXp.entries) {
            statDeltas[entry.key] = (statDeltas[entry.key] ?? 0) - entry.value;
          }
        } else if (freshQuest.totalBaseXp > 0) {
          final ratio = (existing?.xpAwarded ?? freshQuest.totalBaseXp) /
              freshQuest.totalBaseXp;
          for (final reward in freshQuest.statRewards) {
            final xp = (reward.xpAmount * ratio).round();
            statDeltas[reward.statId] = (statDeltas[reward.statId] ?? 0) - xp;
          }
        }
        xpAwarded = 0;
        storedStatXp = const {};
      }

      final log = QuestLog(
        id: existing?.id ?? _uuid.v4(),
        questId: freshQuest.id,
        dateKey: effectiveKey,
        progressValue: clamped,
        isCompleted: isNowCompleted,
        xpAwarded: xpAwarded,
        statXpAwarded: storedStatXp,
        completedAt: isNowCompleted ? (existing?.completedAt ?? now) : null,
      );

      await _repository.logQuestAndAwardXp(
        log: log,
        statXpDeltas: statDeltas,
      );

      await _reloadState(
        checkFailures: wasCompleted && !isNowCompleted,
        checkTitles: true,
        syncNotifications: false,
      );

      if (!wasCompleted && isNowCompleted) {
        await _hapticService.medium();
        final awardedDailyBonus = effectiveKey == todayKey
            ? await _maybeAwardDailyClearBonus(prevLevel, prevRank)
            : false;
        if (!awardedDailyBonus) {
          await _checkLevelAndRankUp(prevLevel, prevRank);
          if (playerLevel.level == prevLevel) {
            await _soundService.play(SystemSoundCue.questComplete);
          }
        }
      } else {
        await _hapticService.light();
      }

      _safeNotify();
    } finally {
      _inFlightQuestIds.remove(lockKey);
    }
  }

  Future<bool> _maybeAwardDailyClearBonus(
    int prevLevel,
    PlayerRank prevRank,
  ) async {
    if (_profile.lastDailyBonusDate == todayKey) return false;
    final scheduledToday = activeQuests.where((q) {
      final r = _questReports[q.id];
      return r != null && r.isScheduledToday;
    }).toList();
    if (scheduledToday.isEmpty) return false;

    final allCleared = scheduledToday.every(
      (q) => _questReports[q.id]?.isCompletedToday == true,
    );
    if (!allCleared) return false;

    await _repository.saveProfile(
      _profile.copyWith(
        bonusXp: (_profile.bonusXp + dailyClearBonusXp)
            .clamp(0, SystemRepository.maxXpCap),
        lastDailyBonusDate: todayKey,
      ),
    );
    await _reloadState(checkTitles: true, syncNotifications: false);

    _enqueuePopup(
      SystemPopupEvent(
        header: 'DAILY QUEST COMPLETE',
        title: 'ALL DAILY QUESTS CLEARED',
        message:
            'Every scheduled quest for today is complete, ${_profile.playerName}. Your System consistency bonus has been credited.',
        tone: SystemAlertTone.bossCleared,
        highlights: [
          '${scheduledToday.length}/${scheduledToday.length} CLEARED',
          '+$dailyClearBonusXp BONUS XP',
        ],
        buttonLabel: 'CLAIM BONUS',
      ),
    );
    await _soundService.play(SystemSoundCue.bossCleared);
    await _hapticService.heavy();
    await _checkLevelAndRankUp(prevLevel, prevRank);
    return true;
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
    final report = _questReports[quest.id];
    if (report == null || report.status != ConsistencyStatus.failed) return;
    if (!_inFlightPenaltyQuestIds.add(quest.id)) return;

    try {
      final freshQuest =
          _quests.where((q) => q.id == quest.id).firstOrNull ?? quest;
      final prevLevel = playerLevel.level;
      final prevRank = playerRank;

      final updatedQuest = freshQuest.copyWith(windowResetAt: now);
      final updatedProfile = freshQuest.penaltyXp > 0
          ? _profile.copyWith(
              bonusXp: (_profile.bonusXp + freshQuest.penaltyXp)
                  .clamp(0, SystemRepository.maxXpCap),
            )
          : _profile;

      await _repository.completePenaltyAndAwardXp(
        updatedQuest: updatedQuest,
        event: ConsistencyEvent(
          id: _uuid.v4(),
          questId: freshQuest.id,
          eventType: ConsistencyEventType.penaltyRecovered,
          dateKey: todayKey,
          scoreSnapshot: report.score,
          note: 'Survived Penalty Quest: ${freshQuest.effectivePenaltyTitle}',
          createdAt: now,
        ),
        updatedProfile: updatedProfile,
      );

      await _reloadState(checkTitles: true, syncNotifications: false);
      await _hapticService.heavy();
      await _checkLevelAndRankUp(prevLevel, prevRank);
      if (playerLevel.level == prevLevel) {
        await _soundService.play(SystemSoundCue.questComplete);
      }

      _enqueuePopup(
        SystemPopupEvent(
          header: 'PENALTY ZONE CLEARED',
          title: 'STANDING RESTORED',
          message:
              '"${freshQuest.title}" has exited FAILED status with a fresh rolling window baseline.',
          tone: SystemAlertTone.bossCleared,
          highlights: [
            if (freshQuest.penaltyXp > 0) '+${freshQuest.penaltyXp} BONUS XP',
            'FAILED STATUS CLEARED',
          ],
        ),
      );

      _safeNotify();
    } finally {
      _inFlightPenaltyQuestIds.remove(quest.id);
    }
  }

  Future<void> resetQuestWindow(Quest quest) async {
    final freshQuest =
        _quests.where((q) => q.id == quest.id).firstOrNull ?? quest;
    final report = _questReports[freshQuest.id];
    await _repository.resetQuestWindowAtomic(
      updatedQuest: freshQuest.copyWith(windowResetAt: now),
      event: ConsistencyEvent(
        id: _uuid.v4(),
        questId: freshQuest.id,
        eventType: ConsistencyEventType.windowReset,
        dateKey: todayKey,
        scoreSnapshot: report?.score ?? 0.0,
        note: 'Manual rolling window reset.',
        createdAt: now,
      ),
    );
    await _reloadState(syncNotifications: false);
    await _hapticService.light();
    _safeNotify();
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
    final isAlreadyCompleted = existing?.isCompleted ?? false;

    final remainingExisting = <BossStep>[
      if (existing != null) ...existing.steps,
    ];

    final steps = <BossStep>[];
    for (var i = 0; i < stepTitles.length; i++) {
      final clean = stepTitles[i].trim();
      if (clean.isEmpty) continue;
      final matchIndex =
          remainingExisting.indexWhere((s) => s.title == clean);
      final matched =
          matchIndex >= 0 ? remainingExisting.removeAt(matchIndex) : null;
      steps.add(
        BossStep(
          id: matched?.id ?? _uuid.v4(),
          bossId: bossId,
          title: clean,
          isCompleted:
              isAlreadyCompleted ? true : (matched?.isCompleted ?? false),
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
      isCompleted: isAlreadyCompleted,
      completedAt: existing?.completedAt,
      createdAt: existing?.createdAt ?? now,
      statRewards: isAlreadyCompleted ? (existing?.statRewards ?? statRewards) : statRewards,
      steps: steps,
    );

    await _repository.upsertBossGoal(boss);
    await _reloadState();
    await _hapticService.light();
    _safeNotify();
    return boss;
  }

  Future<void> toggleBossStep(BossGoal boss, String stepId) async {
    final freshBoss =
        _bosses.where((b) => b.id == boss.id).firstOrNull ?? boss;
    if (freshBoss.isCompleted) return;
    final step = freshBoss.steps.where((s) => s.id == stepId).firstOrNull;
    if (step == null) return;

    await _repository.toggleBossStepById(stepId, !step.isCompleted);
    await _reloadState();
    await _hapticService.selection();
    _safeNotify();
  }

  Future<void> clearBossGoal(BossGoal boss) async {
    if (!_inFlightBossIds.add(boss.id)) return;
    try {
      final freshBoss =
          _bosses.where((b) => b.id == boss.id).firstOrNull ?? boss;
      if (freshBoss.isCompleted) return;

      final prevLevel = playerLevel.level;
      final prevRank = playerRank;

      final statDeltas = <String, int>{};
      var actualTotalXp = 0;
      for (final reward in freshBoss.statRewards) {
        if (statById(reward.statId) == null) continue;
        statDeltas[reward.statId] =
            (statDeltas[reward.statId] ?? 0) + reward.xpAmount;
        actualTotalXp += reward.xpAmount;
      }

      final completedSteps =
          freshBoss.steps.map((s) => s.copyWith(isCompleted: true)).toList();

      await _repository.clearBossAndAwardXp(
        completedBoss: freshBoss.copyWith(
          isCompleted: true,
          completedAt: now,
          steps: completedSteps,
        ),
        statXpDeltas: statDeltas,
      );

      await _reloadState(checkTitles: true);
      await _hapticService.heavy();
      await _checkLevelAndRankUp(prevLevel, prevRank);
      if (playerLevel.level == prevLevel) {
        await _soundService.play(SystemSoundCue.bossCleared);
      }

      _enqueuePopup(
        SystemPopupEvent(
          header: 'DUNGEON CLEARED',
          title: freshBoss.title,
          message: actualTotalXp > 0
              ? 'Boss milestone conquered! Direct Stat XP has been awarded.'
              : 'Boss milestone conquered and logged in your Player record!',
          tone: SystemAlertTone.bossCleared,
          highlights: [
            freshBoss.rank.label,
            if (actualTotalXp > 0) '+$actualTotalXp TOTAL XP',
          ],
          buttonLabel: 'CLAIM REWARDS',
        ),
      );

      _safeNotify();
    } finally {
      _inFlightBossIds.remove(boss.id);
    }
  }

  Future<void> deleteBossGoal(String bossId) async {
    await _repository.deleteBossGoal(bossId);
    await _reloadState();
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // Vacation / Rest Freeze Mode
  // ---------------------------------------------------------------------------

  /// Toggles freeze for today ONLY without destroying past or future days
  /// of an existing multi-day Vacation Freeze period.
  Future<void> toggleFreezeToday({String reason = 'Rest / Recovery'}) async {
    final today = SystemDateUtils.dateOnly(now);
    final key = SystemDateUtils.toDateKey(today);
    final overlapping = _freezes.where((f) => f.containsDate(today)).toList();

    if (overlapping.isNotEmpty) {
      final deleteIds = <String>[];
      final upserts = <FreezePeriod>[];
      final yesterdayKey =
          SystemDateUtils.toDateKey(SystemDateUtils.addDays(today, -1));
      final tomorrowKey =
          SystemDateUtils.toDateKey(SystemDateUtils.addDays(today, 1));

      for (final f in overlapping) {
        final startsToday = f.startDateKey == key;
        final endsToday = f.endDateKey == key;
        if (startsToday && endsToday) {
          deleteIds.add(f.id);
        } else if (startsToday) {
          upserts.add(
            FreezePeriod(
              id: f.id,
              startDateKey: tomorrowKey,
              endDateKey: f.endDateKey,
              reason: f.reason,
              createdAt: f.createdAt,
            ),
          );
        } else if (endsToday) {
          upserts.add(
            FreezePeriod(
              id: f.id,
              startDateKey: f.startDateKey,
              endDateKey: yesterdayKey,
              reason: f.reason,
              createdAt: f.createdAt,
            ),
          );
        } else {
          // Multi-day freeze spanning past & future: preserve past days and split future days.
          upserts.add(
            FreezePeriod(
              id: f.id,
              startDateKey: f.startDateKey,
              endDateKey: yesterdayKey,
              reason: f.reason,
              createdAt: f.createdAt,
            ),
          );
          upserts.add(
            FreezePeriod(
              id: _uuid.v4(),
              startDateKey: tomorrowKey,
              endDateKey: f.endDateKey,
              reason: f.reason,
              createdAt: f.createdAt,
            ),
          );
        }
      }

      await _repository.replaceFreezePeriodsAtomic(
        deleteIds: deleteIds,
        upserts: upserts,
      );
      await _reloadState(checkFailures: true, syncNotifications: false);
    } else {
      await _repository.upsertFreezePeriod(
        FreezePeriod(
          id: _uuid.v4(),
          startDateKey: key,
          endDateKey: key,
          reason: reason,
          createdAt: now,
        ),
      );
      await _reloadState(syncNotifications: false);
    }

    await _hapticService.medium();
    _safeNotify();
  }

  Future<void> addFreezePeriod({
    required DateTime start,
    required DateTime end,
    required String reason,
  }) async {
    final s = SystemDateUtils.dateOnly(start);
    final e = SystemDateUtils.dateOnly(end);
    final orderedStart = s.isBefore(e) ? s : e;
    final orderedEnd = s.isBefore(e) ? e : s;
    await _repository.upsertFreezePeriod(
      FreezePeriod(
        id: _uuid.v4(),
        startDateKey: SystemDateUtils.toDateKey(orderedStart),
        endDateKey: SystemDateUtils.toDateKey(orderedEnd),
        reason: reason.trim().isEmpty ? 'Vacation / Rest' : reason.trim(),
        createdAt: now,
      ),
    );
    await _reloadState(syncNotifications: false);
    await _hapticService.light();
    _safeNotify();
  }

  Future<void> deleteFreezePeriod(String id) async {
    await _repository.deleteFreezePeriod(id);
    await _reloadState(checkFailures: true, syncNotifications: false);
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // Titles & Settings & Backup
  // ---------------------------------------------------------------------------

  Future<void> equipTitle(String title) async {
    await _repository.saveProfile(_profile.copyWith(activeTitle: title));
    await _reloadState();
    await _hapticService.selection();
    _safeNotify();
  }

  Future<bool> createCustomTitle(String title, String description) async {
    final clean = title.trim();
    if (clean.isEmpty) return false;

    final duplicate = _titles.any(
      (t) => t.title.toLowerCase() == clean.toLowerCase(),
    );
    if (duplicate) {
      await equipTitle(
        _titles
            .firstWhere((t) => t.title.toLowerCase() == clean.toLowerCase())
            .title,
      );
      return false;
    }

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
    _safeNotify();
    return true;
  }

  Future<void> deleteCustomTitle(SystemTitle title) async {
    if (!title.isCustom) return;
    await _repository.deleteTitle(title.id);
    final stillExists = _titles.any(
      (t) => t.id != title.id && t.title == title.title,
    );
    if (_profile.activeTitle == title.title && !stillExists) {
      await _repository.saveProfile(
        _profile.copyWith(activeTitle: 'The Awakened'),
      );
    }
    await _reloadState();
    _safeNotify();
  }

  /// Updates player profile settings. Returns `false` if notifications were
  /// toggled ON but OS notification permission was denied.
  Future<bool> updateProfile(PlayerProfile updated) async {
    var effective = updated;
    var permissionOk = true;
    final notificationChanged =
        updated.notificationsEnabled != _profile.notificationsEnabled ||
            updated.dailyReminderMinutes != _profile.dailyReminderMinutes;

    if (updated.notificationsEnabled && !_profile.notificationsEnabled) {
      final granted = await _notificationService.requestPermissions();
      if (!granted) {
        permissionOk = false;
        effective = updated.copyWith(notificationsEnabled: false);
      }
    }

    await _repository.saveProfile(effective);
    await _reloadState(syncNotifications: notificationChanged);
    _safeNotify();
    return permissionOk;
  }

  Future<String> exportBackupAndShare({Rect? sharePositionOrigin}) =>
      _backupService.exportAndShareBackup(
        sharePositionOrigin: sharePositionOrigin,
      );

  Future<String> generateBackupJson() => _backupService.generateBackupJson();

  Future<bool> pickAndImportBackupFile() async {
    final imported = await _backupService.pickAndImportBackupFile();
    if (imported) {
      _popupQueue.clear();
      await _reloadState(checkTitles: true, syncNotifications: true);
      await _soundService.play(SystemSoundCue.levelUp);
      _safeNotify();
    }
    return imported;
  }

  Future<void> importBackupJsonString(String jsonText) async {
    await _backupService.importBackupJsonString(jsonText);
    _popupQueue.clear();
    await _reloadState(checkTitles: true, syncNotifications: true);
    _safeNotify();
  }

  Future<void> resetAllData() async {
    _popupQueue.clear();
    await _notificationService.cancelAll();
    await _repository.resetAllData();
    await _reloadState(syncNotifications: true);
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _soundService.dispose();
    super.dispose();
  }
}
