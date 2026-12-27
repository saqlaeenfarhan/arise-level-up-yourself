import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/models/boss_goal.dart';
import '../../domain/models/consistency_report.dart';
import '../../domain/models/custom_stat.dart';
import '../../domain/models/date_utils.dart';
import '../../domain/models/freeze_period.dart';
import '../../domain/models/player_profile.dart';
import '../../domain/models/quest.dart';
import '../../domain/models/system_title.dart';
import '../database/app_database.dart';

class SystemSnapshot {
  const SystemSnapshot({
    required this.profile,
    required this.stats,
    required this.quests,
    required this.logs,
    required this.events,
    required this.bosses,
    required this.freezes,
    required this.titles,
  });

  final PlayerProfile profile;
  final List<CustomStat> stats;
  final List<Quest> quests;
  final List<QuestLog> logs;
  final List<ConsistencyEvent> events;
  final List<BossGoal> bosses;
  final List<FreezePeriod> freezes;
  final List<SystemTitle> titles;
}

class SystemRepository {
  SystemRepository(this._database);

  static const int maxXpCap = 10000000;
  static const int currentBackupSchemaVersion = 3;

  final AppDatabase _database;

  Database get _db => _database.db;

  /// Safe upsert that performs UPDATE first and INSERT only if missing,
  /// preventing SQLite `INSERT OR REPLACE` from firing `ON DELETE CASCADE`.
  Future<void> _safeUpsertById(
    DatabaseExecutor exec,
    String table,
    Map<String, dynamic> values,
  ) async {
    final id = values['id'];
    final updated = await exec.update(
      table,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated == 0) {
      await exec.insert(table, values);
    }
  }

  Future<void> _applyXpDeltas(
    DatabaseExecutor exec,
    Map<String, int> statXpDeltas,
  ) async {
    for (final entry in statXpDeltas.entries) {
      if (entry.value == 0) continue;
      await exec.rawUpdate(
        'UPDATE custom_stats SET total_xp = MIN(?, MAX(0, total_xp + ?)) WHERE id = ?',
        [maxXpCap, entry.value, entry.key],
      );
    }
  }

  Future<SystemSnapshot> loadSnapshot() async {
    return _db.transaction((txn) async {
      final profile = await _getOrCreateProfile(txn);
      final stats = await _getStats(txn);
      final quests = await _getQuests(txn);
      final logs = await _getAllQuestLogs(txn);
      final events = await _getConsistencyEvents(txn);
      final bosses = await _getBossGoals(txn);
      final freezes = await _getFreezePeriods(txn);
      final titles = await _getTitles(txn);

      return SystemSnapshot(
        profile: profile,
        stats: stats,
        quests: quests,
        logs: logs,
        events: events,
        bosses: bosses,
        freezes: freezes,
        titles: titles,
      );
    });
  }

  Future<PlayerProfile> _getOrCreateProfile(DatabaseExecutor exec) async {
    final rows = await exec.query('player_profile', where: 'id = 1');
    if (rows.isNotEmpty) {
      return PlayerProfile.fromMap(rows.first);
    }
    final initial = PlayerProfile.initial();
    await exec.insert('player_profile', initial.toMap());
    return initial;
  }

  Future<PlayerProfile> getOrCreateProfile() => _getOrCreateProfile(_db);

  Future<void> saveProfile(PlayerProfile profile) async {
    await _safeUpsertById(_db, 'player_profile', profile.toMap());
  }

  Future<List<CustomStat>> _getStats(DatabaseExecutor exec) async {
    final rows = await exec.query(
      'custom_stats',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(CustomStat.fromMap).toList();
  }

  Future<List<CustomStat>> getStats() => _getStats(_db);

  Future<void> upsertStat(CustomStat stat) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'custom_stats', stat.toMap());
    });
  }

  Future<void> addXpToStats(Map<String, int> statXpDeltas) async {
    if (statXpDeltas.isEmpty) return;
    await _db.transaction((txn) async {
      await _applyXpDeltas(txn, statXpDeltas);
    });
  }

  Future<void> deleteStat(String statId) async {
    await _db.delete('custom_stats', where: 'id = ?', whereArgs: [statId]);
  }

  Future<void> updateStatSortOrders(List<String> orderedIds) async {
    await _db.transaction((txn) async {
      for (var i = 0; i < orderedIds.length; i++) {
        await txn.update(
          'custom_stats',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [orderedIds[i]],
        );
      }
    });
  }

  Future<List<Quest>> _getQuests(DatabaseExecutor exec) async {
    final questRows = await exec.query(
      'quests',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    final rewardRows = await exec.query('quest_stat_rewards');
    final rewardsByQuest = <String, List<QuestStatReward>>{};
    for (final row in rewardRows) {
      final qid = row['quest_id'] as String;
      rewardsByQuest
          .putIfAbsent(qid, () => <QuestStatReward>[])
          .add(QuestStatReward.fromMap(row));
    }
    return questRows
        .map(
          (row) => Quest.fromMap(
            row,
            statRewards: rewardsByQuest[row['id'] as String] ?? const [],
          ),
        )
        .toList();
  }

  Future<List<Quest>> getQuests() => _getQuests(_db);

  Future<void> upsertQuest(Quest quest) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'quests', quest.toMap());
      await txn.delete(
        'quest_stat_rewards',
        where: 'quest_id = ?',
        whereArgs: [quest.id],
      );
      for (final reward in quest.statRewards) {
        await txn.insert(
          'quest_stat_rewards',
          reward.toMap(quest.id),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deleteQuest(String questId) async {
    await _db.delete('quests', where: 'id = ?', whereArgs: [questId]);
  }

  Future<void> updateQuestSortOrders(List<String> orderedIds) async {
    await _db.transaction((txn) async {
      for (var i = 0; i < orderedIds.length; i++) {
        await txn.update(
          'quests',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [orderedIds[i]],
        );
      }
    });
  }

  Future<List<QuestLog>> _getAllQuestLogs(DatabaseExecutor exec) async {
    final rows = await exec.query('quest_logs', orderBy: 'date_key DESC');
    return rows.map(QuestLog.fromMap).toList();
  }

  Future<List<QuestLog>> getAllQuestLogs() => _getAllQuestLogs(_db);

  Future<void> upsertQuestLog(QuestLog log) async {
    await _db.transaction((txn) async {
      final updated = await txn.update(
        'quest_logs',
        log.toMap(),
        where: 'quest_id = ? AND date_key = ?',
        whereArgs: [log.questId, log.dateKey],
      );
      if (updated == 0) {
        await txn.insert('quest_logs', log.toMap());
      }
    });
  }

  /// Atomically persists a quest log and applies direct Stat XP deltas.
  Future<void> logQuestAndAwardXp({
    required QuestLog log,
    required Map<String, int> statXpDeltas,
  }) async {
    await _db.transaction((txn) async {
      final updated = await txn.update(
        'quest_logs',
        log.toMap(),
        where: 'quest_id = ? AND date_key = ?',
        whereArgs: [log.questId, log.dateKey],
      );
      if (updated == 0) {
        await txn.insert('quest_logs', log.toMap());
      }
      await _applyXpDeltas(txn, statXpDeltas);
    });
  }

  Future<void> deleteQuestLog(String questId, String dateKey) async {
    await _db.delete(
      'quest_logs',
      where: 'quest_id = ? AND date_key = ?',
      whereArgs: [questId, dateKey],
    );
  }

  Future<List<ConsistencyEvent>> _getConsistencyEvents(
    DatabaseExecutor exec,
  ) async {
    final rows = await exec.query(
      'consistency_events',
      orderBy: 'created_at DESC',
    );
    return rows.map(ConsistencyEvent.fromMap).toList();
  }

  Future<List<ConsistencyEvent>> getConsistencyEvents() =>
      _getConsistencyEvents(_db);

  Future<void> insertConsistencyEvent(ConsistencyEvent event) async {
    await _safeUpsertById(_db, 'consistency_events', event.toMap());
  }

  /// Atomically clears a quest's FAILED window, records the recovery event, and awards bonus XP.
  Future<void> completePenaltyAndAwardXp({
    required Quest updatedQuest,
    required ConsistencyEvent event,
    required PlayerProfile updatedProfile,
  }) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'quests', updatedQuest.toMap());
      await _safeUpsertById(txn, 'consistency_events', event.toMap());
      await _safeUpsertById(txn, 'player_profile', updatedProfile.toMap());
    });
  }

  /// Atomically resets a quest's rolling window and logs the reset event.
  Future<void> resetQuestWindowAtomic({
    required Quest updatedQuest,
    required ConsistencyEvent event,
  }) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'quests', updatedQuest.toMap());
      await _safeUpsertById(txn, 'consistency_events', event.toMap());
    });
  }

  Future<List<BossGoal>> _getBossGoals(DatabaseExecutor exec) async {
    final bossRows = await exec.query(
      'boss_goals',
      orderBy: 'is_completed ASC, created_at DESC',
    );
    final rewardRows = await exec.query('boss_stat_rewards');
    final stepRows = await exec.query(
      'boss_steps',
      orderBy: 'sort_order ASC',
    );

    final rewardsByBoss = <String, List<QuestStatReward>>{};
    for (final row in rewardRows) {
      final bid = row['boss_id'] as String;
      rewardsByBoss
          .putIfAbsent(bid, () => <QuestStatReward>[])
          .add(QuestStatReward.fromMap(row));
    }

    final stepsByBoss = <String, List<BossStep>>{};
    for (final row in stepRows) {
      final bid = row['boss_id'] as String;
      stepsByBoss
          .putIfAbsent(bid, () => <BossStep>[])
          .add(BossStep.fromMap(row));
    }

    return bossRows
        .map(
          (row) => BossGoal.fromMap(
            row,
            statRewards: rewardsByBoss[row['id'] as String] ?? const [],
            steps: stepsByBoss[row['id'] as String] ?? const [],
          ),
        )
        .toList();
  }

  Future<List<BossGoal>> getBossGoals() => _getBossGoals(_db);

  Future<void> upsertBossGoal(BossGoal boss) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'boss_goals', boss.toMap());
      await txn.delete(
        'boss_stat_rewards',
        where: 'boss_id = ?',
        whereArgs: [boss.id],
      );
      for (final reward in boss.statRewards) {
        await txn.insert(
          'boss_stat_rewards',
          {
            'boss_id': boss.id,
            'stat_id': reward.statId,
            'xp_amount': reward.xpAmount,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.delete(
        'boss_steps',
        where: 'boss_id = ?',
        whereArgs: [boss.id],
      );
      for (final step in boss.steps) {
        await txn.insert(
          'boss_steps',
          step.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Race-safe targeted toggle of a single dungeon floor checkpoint.
  Future<void> toggleBossStepById(String stepId, bool isCompleted) async {
    await _db.update(
      'boss_steps',
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [stepId],
    );
  }

  /// Atomically marks a Boss Goal and all its steps cleared, awarding Stat XP.
  Future<void> clearBossAndAwardXp({
    required BossGoal completedBoss,
    required Map<String, int> statXpDeltas,
  }) async {
    await _db.transaction((txn) async {
      await _safeUpsertById(txn, 'boss_goals', completedBoss.toMap());
      await txn.update(
        'boss_steps',
        {'is_completed': 1},
        where: 'boss_id = ?',
        whereArgs: [completedBoss.id],
      );
      await _applyXpDeltas(txn, statXpDeltas);
    });
  }

  Future<void> deleteBossGoal(String bossId) async {
    await _db.delete('boss_goals', where: 'id = ?', whereArgs: [bossId]);
  }

  /// Atomically persists initial Awakening onboarding data.
  Future<void> completeAwakeningAtomic({
    required PlayerProfile profile,
    required List<CustomStat> stats,
    required List<Quest> quests,
    required List<BossGoal> bosses,
    required SystemTitle initialTitle,
  }) async {
    await _db.transaction((txn) async {
      for (final stat in stats) {
        await _safeUpsertById(txn, 'custom_stats', stat.toMap());
      }
      for (final quest in quests) {
        await _safeUpsertById(txn, 'quests', quest.toMap());
        for (final reward in quest.statRewards) {
          await txn.insert(
            'quest_stat_rewards',
            reward.toMap(quest.id),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      for (final boss in bosses) {
        await _safeUpsertById(txn, 'boss_goals', boss.toMap());
        for (final reward in boss.statRewards) {
          await txn.insert(
            'boss_stat_rewards',
            {
              'boss_id': boss.id,
              'stat_id': reward.statId,
              'xp_amount': reward.xpAmount,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final step in boss.steps) {
          await txn.insert(
            'boss_steps',
            step.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await _safeUpsertById(txn, 'player_titles', initialTitle.toMap());
      await _safeUpsertById(txn, 'player_profile', profile.toMap());
    });
  }

  Future<List<FreezePeriod>> _getFreezePeriods(DatabaseExecutor exec) async {
    final rows = await exec.query(
      'freeze_periods',
      orderBy: 'start_date DESC',
    );
    return rows.map(FreezePeriod.fromMap).toList();
  }

  Future<List<FreezePeriod>> getFreezePeriods() => _getFreezePeriods(_db);

  Future<void> upsertFreezePeriod(FreezePeriod freeze) async {
    await _safeUpsertById(_db, 'freeze_periods', freeze.toMap());
  }

  Future<void> deleteFreezePeriod(String freezeId) async {
    await _db.delete('freeze_periods', where: 'id = ?', whereArgs: [freezeId]);
  }

  /// Atomically updates/splits/deletes freeze periods when unfreezing a single date.
  Future<void> replaceFreezePeriodsAtomic({
    required List<String> deleteIds,
    required List<FreezePeriod> upserts,
  }) async {
    await _db.transaction((txn) async {
      for (final id in deleteIds) {
        await txn.delete('freeze_periods', where: 'id = ?', whereArgs: [id]);
      }
      for (final freeze in upserts) {
        await _safeUpsertById(txn, 'freeze_periods', freeze.toMap());
      }
    });
  }

  Future<List<SystemTitle>> _getTitles(DatabaseExecutor exec) async {
    final rows = await exec.query(
      'player_titles',
      orderBy: 'unlocked_at ASC',
    );
    return rows.map(SystemTitle.fromMap).toList();
  }

  Future<List<SystemTitle>> getTitles() => _getTitles(_db);

  Future<void> upsertTitle(SystemTitle title) async {
    await _safeUpsertById(_db, 'player_titles', title.toMap());
  }

  Future<void> deleteTitle(String titleId) async {
    await _db.delete('player_titles', where: 'id = ?', whereArgs: [titleId]);
  }

  /// Exports the entire SQLite database into a versioned JSON snapshot.
  Future<String> exportBackupJson() async {
    final snapshot = await loadSnapshot();
    final payload = {
      'schema_version': currentBackupSchemaVersion,
      'app': 'ARISE',
      'exported_at': DateTime.now().toIso8601String(),
      'player_profile': snapshot.profile.toMap(),
      'custom_stats': snapshot.stats.map((s) => s.toMap()).toList(),
      'quests': snapshot.quests.map((q) {
        final map = q.toMap();
        map['stat_rewards'] = q.statRewards.map((r) => r.toJson()).toList();
        return map;
      }).toList(),
      'quest_logs': snapshot.logs.map((l) => l.toMap()).toList(),
      'consistency_events': snapshot.events.map((e) => e.toMap()).toList(),
      'boss_goals': snapshot.bosses.map((b) {
        final map = b.toMap();
        map['stat_rewards'] = b.statRewards.map((r) => r.toJson()).toList();
        map['steps'] = b.steps.map((s) => s.toMap()).toList();
        return map;
      }).toList(),
      'freeze_periods': snapshot.freezes.map((f) => f.toMap()).toList(),
      'player_titles': snapshot.titles.map((t) => t.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  bool _isValidDateKey(String key) {
    try {
      final parsed = SystemDateUtils.parseDateKey(key);
      return SystemDateUtils.toDateKey(parsed) == key;
    } catch (_) {
      return false;
    }
  }

  /// Validates and atomically restores a versioned JSON backup snapshot.
  Future<void> importBackupJson(String jsonString) async {
    final cleaned = jsonString.startsWith('\uFEFF')
        ? jsonString.substring(1)
        : jsonString;

    final dynamic decoded;
    try {
      decoded = jsonDecode(cleaned);
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Malformed backup JSON: $e');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid ARISE backup JSON structure.');
    }
    if (decoded['app'] != 'ARISE' || decoded['player_profile'] is! Map) {
      throw const FormatException('File is not a valid ARISE System backup.');
    }

    final schemaVersion = decoded['schema_version'];
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > currentBackupSchemaVersion) {
      throw FormatException(
        'Unsupported ARISE backup schema_version: $schemaVersion.',
      );
    }

    PlayerProfile profile;
    List<CustomStat> stats;
    List<Quest> quests;
    List<QuestLog> logs;
    List<ConsistencyEvent> events;
    List<BossGoal> bosses;
    List<FreezePeriod> freezes;
    List<SystemTitle> titles;

    try {
      final rawProfile = PlayerProfile.fromMap(
        Map<String, dynamic>.from(decoded['player_profile'] as Map),
      );
      profile = rawProfile.copyWith(
        defaultWindowDays: rawProfile.defaultWindowDays.clamp(7, 60),
        defaultThreshold: rawProfile.defaultThreshold.clamp(0.40, 0.95),
        defaultGraceDays: rawProfile.defaultGraceDays.clamp(0, 10),
        dailyReminderMinutes: rawProfile.dailyReminderMinutes.clamp(0, 1439),
        bonusXp: rawProfile.bonusXp.clamp(0, maxXpCap),
      );

      final seenStatIds = <String>{};
      stats = <CustomStat>[];
      for (final raw in (decoded['custom_stats'] as List?) ?? const []) {
        final s = CustomStat.fromMap(Map<String, dynamic>.from(raw as Map));
        if (s.id.isEmpty || !seenStatIds.add(s.id)) continue;
        stats.add(s.copyWith(totalXp: s.totalXp.clamp(0, maxXpCap)));
      }

      final seenQuestIds = <String>{};
      quests = <Quest>[];
      for (final raw in (decoded['quests'] as List?) ?? const []) {
        final map = Map<String, dynamic>.from(raw as Map);
        final rawRewards = (map['stat_rewards'] as List?) ?? const [];
        final rewards = <QuestStatReward>[];
        final seenRewardStats = <String>{};
        for (final r in rawRewards) {
          final parsed =
              QuestStatReward.fromMap(Map<String, dynamic>.from(r as Map));
          if (seenStatIds.contains(parsed.statId) &&
              seenRewardStats.add(parsed.statId)) {
            rewards.add(
              parsed.copyWith(xpAmount: parsed.xpAmount.clamp(1, 100000)),
            );
          }
        }
        final q = Quest.fromMap(map, statRewards: rewards);
        if (q.id.isEmpty || !seenQuestIds.add(q.id)) continue;
        final safeMask = (q.weekdaysMask & 0x7F) == 0
            ? SystemDateUtils.allWeekdaysMask
            : (q.weekdaysMask & 0x7F);
        quests.add(
          q.copyWith(
            targetValue: q.targetValue.clamp(1, 100000),
            weekdaysMask: safeMask,
            weeklyTarget: q.weeklyTarget.clamp(1, 7),
            windowDays: q.windowDays.clamp(7, 60),
            minThreshold: q.minThreshold.clamp(0.40, 0.95),
            graceDays: q.graceDays.clamp(0, 10),
            penaltyXp: q.penaltyXp.clamp(0, 500),
          ),
        );
      }

      final seenLogKeys = <String>{};
      logs = <QuestLog>[];
      for (final raw in (decoded['quest_logs'] as List?) ?? const []) {
        final l = QuestLog.fromMap(Map<String, dynamic>.from(raw as Map));
        if (l.id.isEmpty ||
            !seenQuestIds.contains(l.questId) ||
            !_isValidDateKey(l.dateKey)) {
          continue;
        }
        final pairKey = '${l.questId}|${l.dateKey}';
        if (!seenLogKeys.add(pairKey)) continue;
        logs.add(
          l.copyWith(
            progressValue: l.progressValue.clamp(0, 999999),
            xpAwarded: l.xpAwarded.clamp(0, maxXpCap),
          ),
        );
      }

      final seenEventIds = <String>{};
      events = <ConsistencyEvent>[];
      for (final raw in (decoded['consistency_events'] as List?) ?? const []) {
        final e =
            ConsistencyEvent.fromMap(Map<String, dynamic>.from(raw as Map));
        if (e.id.isEmpty ||
            !seenQuestIds.contains(e.questId) ||
            !_isValidDateKey(e.dateKey) ||
            !seenEventIds.add(e.id)) {
          continue;
        }
        events.add(e);
      }

      final seenBossIds = <String>{};
      bosses = <BossGoal>[];
      for (final raw in (decoded['boss_goals'] as List?) ?? const []) {
        final map = Map<String, dynamic>.from(raw as Map);
        final bossId = (map['id'] as String?) ?? '';
        if (bossId.isEmpty || !seenBossIds.add(bossId)) continue;

        final rewards = <QuestStatReward>[];
        final seenRewardStats = <String>{};
        for (final r in (map['stat_rewards'] as List?) ?? const []) {
          final parsed =
              QuestStatReward.fromMap(Map<String, dynamic>.from(r as Map));
          if (seenStatIds.contains(parsed.statId) &&
              seenRewardStats.add(parsed.statId)) {
            rewards.add(
              parsed.copyWith(xpAmount: parsed.xpAmount.clamp(1, 100000)),
            );
          }
        }

        final seenStepIds = <String>{};
        final steps = <BossStep>[];
        for (final s in (map['steps'] as List?) ?? const []) {
          final step = BossStep.fromMap(Map<String, dynamic>.from(s as Map));
          if (step.id.isEmpty || !seenStepIds.add(step.id)) continue;
          // Force bossId to match parent boss to guarantee FK integrity.
          steps.add(step.copyWith(bossId: bossId));
        }

        bosses.add(
          BossGoal.fromMap(map, statRewards: rewards, steps: steps),
        );
      }

      final seenFreezeIds = <String>{};
      freezes = <FreezePeriod>[];
      for (final raw in (decoded['freeze_periods'] as List?) ?? const []) {
        final f = FreezePeriod.fromMap(Map<String, dynamic>.from(raw as Map));
        if (f.id.isEmpty ||
            !_isValidDateKey(f.startDateKey) ||
            !_isValidDateKey(f.endDateKey) ||
            !seenFreezeIds.add(f.id)) {
          continue;
        }
        freezes.add(f);
      }

      final seenTitleIds = <String>{};
      titles = <SystemTitle>[];
      for (final raw in (decoded['player_titles'] as List?) ?? const []) {
        final t = SystemTitle.fromMap(Map<String, dynamic>.from(raw as Map));
        if (t.id.isEmpty || !seenTitleIds.add(t.id)) continue;
        titles.add(t);
      }
    } catch (e) {
      if (e is FormatException) rethrow;
      throw FormatException('Invalid ARISE backup data: $e');
    }

    await _db.transaction((txn) async {
      await txn.delete('boss_steps');
      await txn.delete('boss_stat_rewards');
      await txn.delete('boss_goals');
      await txn.delete('consistency_events');
      await txn.delete('quest_logs');
      await txn.delete('quest_stat_rewards');
      await txn.delete('quests');
      await txn.delete('custom_stats');
      await txn.delete('freeze_periods');
      await txn.delete('player_titles');
      await txn.delete('player_profile');

      await txn.insert('player_profile', profile.toMap());
      for (final stat in stats) {
        await txn.insert('custom_stats', stat.toMap());
      }
      for (final quest in quests) {
        await txn.insert('quests', quest.toMap());
        for (final reward in quest.statRewards) {
          await txn.insert(
            'quest_stat_rewards',
            reward.toMap(quest.id),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      for (final log in logs) {
        await txn.insert(
          'quest_logs',
          log.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final event in events) {
        await txn.insert(
          'consistency_events',
          event.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final boss in bosses) {
        await txn.insert('boss_goals', boss.toMap());
        for (final reward in boss.statRewards) {
          await txn.insert(
            'boss_stat_rewards',
            {
              'boss_id': boss.id,
              'stat_id': reward.statId,
              'xp_amount': reward.xpAmount,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final step in boss.steps) {
          await txn.insert(
            'boss_steps',
            step.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      for (final freeze in freezes) {
        await txn.insert(
          'freeze_periods',
          freeze.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final title in titles) {
        await txn.insert(
          'player_titles',
          title.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Clears all user data back to a fresh un-awakened state.
  Future<void> resetAllData() async {
    await _db.transaction((txn) async {
      await txn.delete('boss_steps');
      await txn.delete('boss_stat_rewards');
      await txn.delete('boss_goals');
      await txn.delete('consistency_events');
      await txn.delete('quest_logs');
      await txn.delete('quest_stat_rewards');
      await txn.delete('quests');
      await txn.delete('custom_stats');
      await txn.delete('freeze_periods');
      await txn.delete('player_titles');
      await txn.delete('player_profile');
      await txn.insert('player_profile', PlayerProfile.initial().toMap());
    });
  }
}
