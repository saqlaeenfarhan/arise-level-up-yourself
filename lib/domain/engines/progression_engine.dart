import '../models/boss_goal.dart';
import '../models/consistency_report.dart';
import '../models/custom_stat.dart';
import '../models/system_title.dart';

enum PlayerRank {
  e('E-RANK', 'E', 1, 0xFF94A3B8),
  d('D-RANK', 'D', 5, 0xFF38BDF8),
  c('C-RANK', 'C', 10, 0xFF00F5A0),
  b('B-RANK', 'B', 20, 0xFFFACC15),
  a('A-RANK', 'A', 35, 0xFFFF7A00),
  s('S-RANK', 'S', 55, 0xFFFF2A5F),
  national('NATIONAL', 'NAT', 80, 0xFFE879F9),
  monarch('MONARCH', 'M', 100, 0xFFC084FC);

  const PlayerRank(this.label, this.shortCode, this.minLevel, this.colorHex);

  final String label;
  final String shortCode;
  final int minLevel;
  final int colorHex;
}

class LevelProgress {
  const LevelProgress({
    required this.level,
    required this.currentLevelXp,
    required this.xpForNextLevel,
    required this.totalXp,
  });

  final int level;
  final int currentLevelXp;
  final int xpForNextLevel;
  final int totalXp;

  double get progress =>
      xpForNextLevel <= 0 ? 1.0 : (currentLevelXp / xpForNextLevel).clamp(0.0, 1.0);
}

class BuiltInTitleDefinition {
  const BuiltInTitleDefinition({
    required this.id,
    required this.title,
    required this.description,
  });

  final String id;
  final String title;
  final String description;
}

/// Pure-Dart progression engine for Direct Stat XP, Player Level, Ranks, and Titles.
class ProgressionEngine {
  const ProgressionEngine();

  static const List<BuiltInTitleDefinition> builtInTitles = [
    BuiltInTitleDefinition(
      id: 'title_awakened',
      title: 'The Awakened',
      description: 'Accepted the System and began tracking real-life stats.',
    ),
    BuiltInTitleDefinition(
      id: 'title_first_blood',
      title: 'First Clear',
      description: 'Completed your very first System Quest.',
    ),
    BuiltInTitleDefinition(
      id: 'title_iron_consistency',
      title: 'Iron Consistency',
      description: 'Maintain 85%+ overall consistency with an Optimal quest.',
    ),
    BuiltInTitleDefinition(
      id: 'title_penalty_survivor',
      title: 'Penalty Survivor',
      description: 'Survived the Penalty Zone and restored a failed quest.',
    ),
    BuiltInTitleDefinition(
      id: 'title_dungeon_conqueror',
      title: 'Dungeon Conqueror',
      description: 'Cleared a Dungeon / Boss milestone goal.',
    ),
    BuiltInTitleDefinition(
      id: 'title_polymath',
      title: 'Awakened Polymath',
      description: 'Reach Level 3 or higher in at least 3 custom stats.',
    ),
    BuiltInTitleDefinition(
      id: 'title_c_rank',
      title: 'C-Rank Player',
      description: 'Reached Player Level 10.',
    ),
    BuiltInTitleDefinition(
      id: 'title_s_rank',
      title: 'S-Rank Sovereign',
      description: 'Reached Player Level 55.',
    ),
    BuiltInTitleDefinition(
      id: 'title_monarch',
      title: 'Shadow Monarch',
      description: 'Reached Player Level 100.',
    ),
  ];

  /// XP required for a single stat to level from [level] -> [level + 1].
  int xpRequiredForStatLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;
    return 80 + (safeLevel - 1) * 40;
  }

  /// XP required for overall Player Level from [level] -> [level + 1].
  int xpRequiredForPlayerLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;
    return 150 + (safeLevel - 1) * 75;
  }

  LevelProgress statLevelProgress(int totalXp) {
    var remaining = totalXp < 0 ? 0 : totalXp;
    var level = 1;
    while (true) {
      final needed = xpRequiredForStatLevel(level);
      if (remaining < needed) {
        return LevelProgress(
          level: level,
          currentLevelXp: remaining,
          xpForNextLevel: needed,
          totalXp: totalXp < 0 ? 0 : totalXp,
        );
      }
      remaining -= needed;
      level++;
    }
  }

  LevelProgress playerLevelProgress(int totalXp) {
    var remaining = totalXp < 0 ? 0 : totalXp;
    var level = 1;
    while (true) {
      final needed = xpRequiredForPlayerLevel(level);
      if (remaining < needed) {
        return LevelProgress(
          level: level,
          currentLevelXp: remaining,
          xpForNextLevel: needed,
          totalXp: totalXp < 0 ? 0 : totalXp,
        );
      }
      remaining -= needed;
      level++;
    }
  }

  PlayerRank rankForLevel(int level) {
    var current = PlayerRank.e;
    for (final rank in PlayerRank.values) {
      if (level >= rank.minLevel) {
        current = rank;
      }
    }
    return current;
  }

  /// Total Player XP is the sum of all Stat XP plus bonus XP (e.g., penalty survival).
  int computeTotalPlayerXp({
    required List<CustomStat> stats,
    required int bonusXp,
  }) {
    final statSum = stats.fold<int>(0, (sum, s) => sum + s.totalXp);
    return statSum + (bonusXp < 0 ? 0 : bonusXp);
  }

  /// Consistency XP multiplier: rewards sustained consistency without punishing misses.
  double consistencyXpMultiplier(QuestConsistencyReport? report) {
    if (report == null) return 1.0;
    if (report.status != ConsistencyStatus.optimal) return 1.0;
    if (report.score >= 0.90) return 1.20;
    if (report.score >= 0.80) return 1.10;
    return 1.0;
  }

  int applyMultiplier(int baseXp, double multiplier) {
    if (baseXp <= 0) return 0;
    return (baseXp * multiplier).round();
  }

  /// Evaluates which built-in titles should newly unlock based on current state.
  List<SystemTitle> evaluateNewTitles({
    required Set<String> existingTitleIds,
    required int playerLevel,
    required List<CustomStat> stats,
    required int totalCompletedLogs,
    required OverallConsistencySummary consistencySummary,
    required int penaltyRecoveries,
    required List<BossGoal> bosses,
    DateTime? now,
  }) {
    final unlockedAt = now ?? DateTime.now();
    final newlyUnlocked = <SystemTitle>[];

    void check(String id, bool condition) {
      if (!condition || existingTitleIds.contains(id)) return;
      final def = builtInTitles.firstWhere((d) => d.id == id);
      newlyUnlocked.add(
        SystemTitle(
          id: def.id,
          title: def.title,
          description: def.description,
          isCustom: false,
          unlockedAt: unlockedAt,
        ),
      );
    }

    check('title_awakened', true);
    check('title_first_blood', totalCompletedLogs >= 1);
    check(
      'title_iron_consistency',
      totalCompletedLogs >= 3 &&
          consistencySummary.optimalCount >= 1 &&
          consistencySummary.overallScore >= 0.85,
    );
    check('title_penalty_survivor', penaltyRecoveries >= 1);
    check(
      'title_dungeon_conqueror',
      bosses.any((b) => b.isCompleted),
    );
    final statsAtLevel3 = stats
        .where((s) => !s.isArchived && statLevelProgress(s.totalXp).level >= 3)
        .length;
    check('title_polymath', statsAtLevel3 >= 3);
    check('title_c_rank', playerLevel >= 10);
    check('title_s_rank', playerLevel >= 55);
    check('title_monarch', playerLevel >= 100);

    return newlyUnlocked;
  }
}
