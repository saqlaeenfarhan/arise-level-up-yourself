import '../models/boss_goal.dart';
import '../models/date_utils.dart';
import '../models/quest.dart';

class StatTemplate {
  const StatTemplate({
    required this.key,
    required this.name,
    required this.code,
    required this.iconKey,
    required this.colorHex,
    required this.description,
  });

  final String key;
  final String name;
  final String code;
  final String iconKey;
  final int colorHex;
  final String description;
}

class QuestTemplate {
  const QuestTemplate({
    required this.title,
    required this.description,
    required this.trackingType,
    required this.targetValue,
    required this.unitLabel,
    required this.scheduleType,
    required this.statXpByKey,
    this.weekdaysMask = SystemDateUtils.allWeekdaysMask,
    this.weeklyTarget = 5,
    this.penaltyTitle = '',
  });

  final String title;
  final String description;
  final QuestTrackingType trackingType;
  final int targetValue;
  final String unitLabel;
  final QuestScheduleType scheduleType;
  final Map<String, int> statXpByKey;
  final int weekdaysMask;
  final int weeklyTarget;
  final String penaltyTitle;
}

class BossTemplate {
  const BossTemplate({
    required this.title,
    required this.description,
    required this.rank,
    required this.statXpByKey,
    required this.steps,
  });

  final String title;
  final String description;
  final BossRank rank;
  final Map<String, int> statXpByKey;
  final List<String> steps;
}

class StarterPack {
  const StarterPack({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.badge,
    required this.stats,
    required this.quests,
    required this.bosses,
  });

  final String id;
  final String name;
  final String subtitle;
  final String badge;
  final List<StatTemplate> stats;
  final List<QuestTemplate> quests;
  final List<BossTemplate> bosses;
}

class StarterPacks {
  StarterPacks._();

  static const List<StarterPack> all = [
    StarterPack(
      id: 'balanced',
      name: 'Balanced Awakening',
      subtitle: 'Coding, Fitness, Focus & Knowledge — editable anytime.',
      badge: 'RECOMMENDED',
      stats: [
        StatTemplate(
          key: 'coding',
          name: 'Coding',
          code: 'COD',
          iconKey: 'code',
          colorHex: 0xFF00E5FF,
          description: 'Software engineering, algorithms, and building projects.',
        ),
        StatTemplate(
          key: 'strength',
          name: 'Strength',
          code: 'STR',
          iconKey: 'fitness',
          colorHex: 0xFFFF4D6D,
          description: 'Resistance training, calisthenics, and physical power.',
        ),
        StatTemplate(
          key: 'vitality',
          name: 'Fitness',
          code: 'FIT',
          iconKey: 'run',
          colorHex: 0xFF00F5A0,
          description: 'Cardio, stamina, mobility, and daily movement.',
        ),
        StatTemplate(
          key: 'intellect',
          name: 'Knowledge',
          code: 'INT',
          iconKey: 'book',
          colorHex: 0xFFA855F7,
          description: 'Reading, studying, and deliberate learning.',
        ),
        StatTemplate(
          key: 'discipline',
          name: 'Discipline',
          code: 'DSC',
          iconKey: 'shield',
          colorHex: 0xFFFFB020,
          description: 'Deep focus, consistency, and mental resilience.',
        ),
      ],
      quests: [
        QuestTemplate(
          title: 'Deep Coding Session',
          description: 'Focused programming without distractions.',
          trackingType: QuestTrackingType.timer,
          targetValue: 45,
          unitLabel: 'min',
          scheduleType: QuestScheduleType.daily,
          statXpByKey: {'coding': 35, 'discipline': 15},
          penaltyTitle: 'Complete a 60-min bug-fix or coding kata session',
        ),
        QuestTemplate(
          title: 'Strength Training',
          description: 'Push-ups, pull-ups, or resistance workout.',
          trackingType: QuestTrackingType.counter,
          targetValue: 50,
          unitLabel: 'reps',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 4,
          statXpByKey: {'strength': 40, 'vitality': 15},
          penaltyTitle: 'Complete 75 reps + 2-minute plank recovery',
        ),
        QuestTemplate(
          title: 'Read Non-Fiction / Docs',
          description: 'Expand technical or strategic mastery.',
          trackingType: QuestTrackingType.counter,
          targetValue: 15,
          unitLabel: 'pages',
          scheduleType: QuestScheduleType.daily,
          statXpByKey: {'intellect': 30},
        ),
        QuestTemplate(
          title: 'Morning Walk or Cardio',
          description: 'Keep stamina and energy sharp.',
          trackingType: QuestTrackingType.check,
          targetValue: 1,
          unitLabel: 'session',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 5,
          statXpByKey: {'vitality': 30, 'discipline': 10},
        ),
      ],
      bosses: [
        BossTemplate(
          title: 'Ship a Personal Project',
          description: 'Design, build, test, and release one real project.',
          rank: BossRank.b,
          statXpByKey: {'coding': 180, 'discipline': 80},
          steps: [
            'Define MVP scope & architecture',
            'Implement core functionality',
            'Write automated tests & polish UI',
            'Publish and share build',
          ],
        ),
      ],
    ),
    StarterPack(
      id: 'developer',
      name: 'Code Architect',
      subtitle: 'Built for engineers sharpening skills & shipping software.',
      badge: 'TECH',
      stats: [
        StatTemplate(
          key: 'coding',
          name: 'Coding',
          code: 'COD',
          iconKey: 'code',
          colorHex: 0xFF00E5FF,
          description: 'Production engineering and system design.',
        ),
        StatTemplate(
          key: 'algorithms',
          name: 'Problem Solving',
          code: 'ALG',
          iconKey: 'brain',
          colorHex: 0xFF38BDF8,
          description: 'Algorithms, debugging, and analytical thinking.',
        ),
        StatTemplate(
          key: 'focus',
          name: 'Deep Focus',
          code: 'FOC',
          iconKey: 'bolt',
          colorHex: 0xFFFFB020,
          description: 'Distraction-free deep work blocks.',
        ),
        StatTemplate(
          key: 'health',
          name: 'Health',
          code: 'VIT',
          iconKey: 'heart',
          colorHex: 0xFF00F5A0,
          description: 'Posture, exercise, and recovery away from screens.',
        ),
      ],
      quests: [
        QuestTemplate(
          title: 'Build / Code Sprint',
          description: 'Ship features or refactor real code.',
          trackingType: QuestTrackingType.timer,
          targetValue: 60,
          unitLabel: 'min',
          scheduleType: QuestScheduleType.daily,
          statXpByKey: {'coding': 45, 'focus': 20},
        ),
        QuestTemplate(
          title: 'Solve Coding Challenges',
          description: 'Sharpen algorithmic problem solving.',
          trackingType: QuestTrackingType.counter,
          targetValue: 2,
          unitLabel: 'problems',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 5,
          statXpByKey: {'algorithms': 35, 'coding': 15},
        ),
        QuestTemplate(
          title: 'Desk Reset & Workout',
          description: 'Move your body to sustain cognitive performance.',
          trackingType: QuestTrackingType.check,
          targetValue: 1,
          unitLabel: 'done',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 4,
          statXpByKey: {'health': 35},
        ),
      ],
      bosses: [
        BossTemplate(
          title: 'Master a New Framework',
          description: 'Go from zero to shipping an app in a new stack.',
          rank: BossRank.a,
          statXpByKey: {'coding': 220, 'algorithms': 100},
          steps: [
            'Complete official fundamentals & docs',
            'Build a working prototype',
            'Add persistence & automated tests',
            'Deploy production release',
          ],
        ),
      ],
    ),
    StarterPack(
      id: 'athlete',
      name: 'Solo Training Regimen',
      subtitle: 'Physical conditioning, stamina, and iron recovery.',
      badge: 'FITNESS',
      stats: [
        StatTemplate(
          key: 'strength',
          name: 'Strength',
          code: 'STR',
          iconKey: 'fitness',
          colorHex: 0xFFFF4D6D,
          description: 'Push, pull, legs, and progressive overload.',
        ),
        StatTemplate(
          key: 'agility',
          name: 'Endurance',
          code: 'AGI',
          iconKey: 'run',
          colorHex: 0xFF00E5FF,
          description: 'Running, HIIT, and cardiovascular stamina.',
        ),
        StatTemplate(
          key: 'vitality',
          name: 'Recovery',
          code: 'VIT',
          iconKey: 'heart',
          colorHex: 0xFF00F5A0,
          description: 'Mobility, hydration, nutrition, and sleep.',
        ),
      ],
      quests: [
        QuestTemplate(
          title: 'Push-Ups Challenge',
          description: 'Classic daily strength conditioning.',
          trackingType: QuestTrackingType.counter,
          targetValue: 100,
          unitLabel: 'reps',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 5,
          statXpByKey: {'strength': 45},
        ),
        QuestTemplate(
          title: 'Cardio Run / Walk',
          description: 'Sustained aerobic endurance work.',
          trackingType: QuestTrackingType.timer,
          targetValue: 30,
          unitLabel: 'min',
          scheduleType: QuestScheduleType.weeklyTarget,
          weeklyTarget: 4,
          statXpByKey: {'agility': 40, 'vitality': 15},
        ),
        QuestTemplate(
          title: 'Stretch & Hydrate',
          description: 'Protect joints and speed recovery.',
          trackingType: QuestTrackingType.check,
          targetValue: 1,
          unitLabel: 'done',
          scheduleType: QuestScheduleType.daily,
          statXpByKey: {'vitality': 25},
        ),
      ],
      bosses: [
        BossTemplate(
          title: 'Conquer a 5K Run',
          description: 'Build endurance to complete 5 kilometers non-stop.',
          rank: BossRank.c,
          statXpByKey: {'agility': 160, 'vitality': 80},
          steps: [
            'Run 2 km continuously',
            'Run 3.5 km continuously',
            'Complete full 5K timed run',
          ],
        ),
      ],
    ),
    StarterPack(
      id: 'blank',
      name: 'Blank Slate',
      subtitle: 'Start with zero presets — design 100% of your own stats & quests.',
      badge: 'CUSTOM',
      stats: [],
      quests: [],
      bosses: [],
    ),
  ];
}
