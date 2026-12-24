import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/models/boss_goal.dart';
import '../../domain/models/consistency_report.dart';
import '../../domain/models/custom_stat.dart';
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

  final AppDatabase _database;

  Database get _db => _database.db;

  Future<SystemSnapshot> loadSnapshot() async {
    final profile = await getOrCreateProfile();
    final stats = await getStats();
    final quests = await getQuests();
    final logs = await getAllQuestLogs();
    final events = await getConsistencyEvents();
    final bosses = await getBossGoals();
    final freezes = await getFreezePeriods();
    final titles = await getTitles();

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
  }

  Future<PlayerProfile> getOrCreateProfile() async {
    final rows = await _db.query('player_profile', where: 'id = 1');
    if (rows.isNotEmpty) {
      return PlayerProfile.fromMap(rows.first);
    }
    final initial = PlayerProfile.initial();
    await _db.insert(
      'player_profile',
      initial.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return initial;
  }

  Future<void> saveProfile(PlayerProfile profile) async {
    await _db.insert(
      'player_profile',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CustomStat>> getStats() async {
    final rows = await _db.query(
      'custom_stats',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(CustomStat.fromMap).toList();
  }

  Future<void> upsertStat(CustomStat stat) async {
    await _db.insert(
      'custom_stats',
      stat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> addXpToStats(Map<String, int> statXpDeltas) async {
    if (statXpDeltas.isEmpty) return;
    await _db.transaction((txn) async {
      for (final entry in statXpDeltas.entries) {
        await txn.rawUpdate(
          'UPDATE custom_stats SET total_xp = MAX(0, total_xp + ?) WHERE id = ?',
          [entry.value, entry.key],
        );
      }
    });
  }

  Future<void> deleteStat(String statId) async {
    await _db.delete('custom_stats', where: 'id = ?', whereArgs: [statId]);
  }

  Future<List<Quest>> getQuests() async {
    final questRows = await _db.query(
      'quests',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    final rewardRows = await _db.query('quest_stat_rewards');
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

  Future<void> upsertQuest(Quest quest) async {
    await _db.transaction((txn) async {
      await txn.insert(
        'quests',
        quest.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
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

  Future<List<QuestLog>> getAllQuestLogs() async {
    final rows = await _db.query('quest_logs', orderBy: 'date_key DESC');
    return rows.map(QuestLog.fromMap).toList();
  }

  Future<void> upsertQuestLog(QuestLog log) async {
    await _db.insert(
      'quest_logs',
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteQuestLog(String questId, String dateKey) async {
    await _db.delete(
      'quest_logs',
      where: 'quest_id = ? AND date_key = ?',
      whereArgs: [questId, dateKey],
    );
  }

  Future<List<ConsistencyEvent>> getConsistencyEvents() async {
    final rows = await _db.query(
      'consistency_events',
      orderBy: 'created_at DESC',
    );
    return rows.map(ConsistencyEvent.fromMap).toList();
  }

  Future<void> insertConsistencyEvent(ConsistencyEvent event) async {
    await _db.insert(
      'consistency_events',
      event.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<BossGoal>> getBossGoals() async {
    final bossRows = await _db.query(
      'boss_goals',
      orderBy: 'is_completed ASC, created_at DESC',
    );
    final rewardRows = await _db.query('boss_stat_rewards');
    final stepRows = await _db.query(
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

  Future<void> upsertBossGoal(BossGoal boss) async {
    await _db.transaction((txn) async {
      await txn.insert(
        'boss_goals',
        boss.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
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

  Future<void> deleteBossGoal(String bossId) async {
    await _db.delete('boss_goals', where: 'id = ?', whereArgs: [bossId]);
  }

  Future<List<FreezePeriod>> getFreezePeriods() async {
    final rows = await _db.query(
      'freeze_periods',
      orderBy: 'start_date DESC',
    );
    return rows.map(FreezePeriod.fromMap).toList();
  }

  Future<void> upsertFreezePeriod(FreezePeriod freeze) async {
    await _db.insert(
      'freeze_periods',
      freeze.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteFreezePeriod(String freezeId) async {
    await _db.delete('freeze_periods', where: 'id = ?', whereArgs: [freezeId]);
  }

  Future<List<SystemTitle>> getTitles() async {
    final rows = await _db.query(
      'player_titles',
      orderBy: 'unlocked_at ASC',
    );
    return rows.map(SystemTitle.fromMap).toList();
  }

  Future<void> upsertTitle(SystemTitle title) async {
    await _db.insert(
      'player_titles',
      title.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTitle(String titleId) async {
    await _db.delete('player_titles', where: 'id = ?', whereArgs: [titleId]);
  }

  /// Exports the entire SQLite database into a versioned JSON snapshot.
  Future<String> exportBackupJson() async {
    final snapshot = await loadSnapshot();
    final payload = {
      'schema_version': 1,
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

  /// Validates and atomically restores a versioned JSON backup snapshot.
  Future<void> importBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid ARISE backup JSON structure.');
    }
    if (decoded['app'] != 'ARISE' || decoded['player_profile'] == null) {
      throw const FormatException('File is not a valid ARISE System backup.');
    }

    final profile = PlayerProfile.fromMap(
      Map<String, dynamic>.from(decoded['player_profile'] as Map),
    );
    final stats = ((decoded['custom_stats'] as List?) ?? const [])
        .map((e) => CustomStat.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final quests = ((decoded['quests'] as List?) ?? const []).map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      final rewards = ((map['stat_rewards'] as List?) ?? const [])
          .map((r) =>
              QuestStatReward.fromMap(Map<String, dynamic>.from(r as Map)))
          .toList();
      return Quest.fromMap(map, statRewards: rewards);
    }).toList();
    final logs = ((decoded['quest_logs'] as List?) ?? const [])
        .map((e) => QuestLog.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final events = ((decoded['consistency_events'] as List?) ?? const [])
        .map((e) =>
            ConsistencyEvent.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final bosses = ((decoded['boss_goals'] as List?) ?? const []).map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      final rewards = ((map['stat_rewards'] as List?) ?? const [])
          .map((r) =>
              QuestStatReward.fromMap(Map<String, dynamic>.from(r as Map)))
          .toList();
      final steps = ((map['steps'] as List?) ?? const [])
          .map((s) => BossStep.fromMap(Map<String, dynamic>.from(s as Map)))
          .toList();
      return BossGoal.fromMap(map, statRewards: rewards, steps: steps);
    }).toList();
    final freezes = ((decoded['freeze_periods'] as List?) ?? const [])
        .map((e) => FreezePeriod.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final titles = ((decoded['player_titles'] as List?) ?? const [])
        .map((e) => SystemTitle.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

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
          await txn.insert('quest_stat_rewards', reward.toMap(quest.id));
        }
      }
      for (final log in logs) {
        await txn.insert('quest_logs', log.toMap());
      }
      for (final event in events) {
        await txn.insert('consistency_events', event.toMap());
      }
      for (final boss in bosses) {
        await txn.insert('boss_goals', boss.toMap());
        for (final reward in boss.statRewards) {
          await txn.insert('boss_stat_rewards', {
            'boss_id': boss.id,
            'stat_id': reward.statId,
            'xp_amount': reward.xpAmount,
          });
        }
        for (final step in boss.steps) {
          await txn.insert('boss_steps', step.toMap());
        }
      }
      for (final freeze in freezes) {
        await txn.insert('freeze_periods', freeze.toMap());
      }
      for (final title in titles) {
        await txn.insert('player_titles', title.toMap());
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
