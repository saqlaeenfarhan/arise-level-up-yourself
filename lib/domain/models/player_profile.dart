enum HudThemeMode {
  cyan,
  monarch;

  static HudThemeMode fromName(String? value) {
    return value == 'monarch' ? HudThemeMode.monarch : HudThemeMode.cyan;
  }
}

class PlayerProfile {
  const PlayerProfile({
    required this.playerName,
    required this.activeTitle,
    required this.themeMode,
    required this.defaultWindowDays,
    required this.defaultThreshold,
    required this.defaultGraceDays,
    required this.soundEnabled,
    required this.hapticsEnabled,
    required this.notificationsEnabled,
    required this.dailyReminderMinutes,
    required this.onboardingCompleted,
    required this.bonusXp,
    this.lastDailyBonusDate,
    required this.createdAt,
  });

  factory PlayerProfile.initial({DateTime? now}) {
    return PlayerProfile(
      playerName: 'Player',
      activeTitle: 'The Awakened',
      themeMode: HudThemeMode.cyan,
      defaultWindowDays: 14,
      defaultThreshold: 0.70,
      defaultGraceDays: 3,
      soundEnabled: true,
      hapticsEnabled: true,
      notificationsEnabled: false,
      dailyReminderMinutes: 20 * 60, // 8:00 PM
      onboardingCompleted: false,
      bonusXp: 0,
      lastDailyBonusDate: null,
      createdAt: now ?? DateTime.now(),
    );
  }

  final String playerName;
  final String activeTitle;
  final HudThemeMode themeMode;
  final int defaultWindowDays;
  final double defaultThreshold;
  final int defaultGraceDays;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool notificationsEnabled;

  /// Minutes since midnight (e.g., 20 * 60 = 1200 for 20:00).
  final int dailyReminderMinutes;
  final bool onboardingCompleted;

  /// Extra XP from penalty recoveries or daily clear bonuses.
  final int bonusXp;

  /// `YYYY-MM-DD` date key when the "All Daily Quests Cleared" bonus was last claimed.
  final String? lastDailyBonusDate;
  final DateTime createdAt;

  int get reminderHour => dailyReminderMinutes ~/ 60;
  int get reminderMinute => dailyReminderMinutes % 60;

  PlayerProfile copyWith({
    String? playerName,
    String? activeTitle,
    HudThemeMode? themeMode,
    int? defaultWindowDays,
    double? defaultThreshold,
    int? defaultGraceDays,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? notificationsEnabled,
    int? dailyReminderMinutes,
    bool? onboardingCompleted,
    int? bonusXp,
    String? lastDailyBonusDate,
    bool clearLastDailyBonusDate = false,
    DateTime? createdAt,
  }) {
    return PlayerProfile(
      playerName: playerName ?? this.playerName,
      activeTitle: activeTitle ?? this.activeTitle,
      themeMode: themeMode ?? this.themeMode,
      defaultWindowDays: defaultWindowDays ?? this.defaultWindowDays,
      defaultThreshold: defaultThreshold ?? this.defaultThreshold,
      defaultGraceDays: defaultGraceDays ?? this.defaultGraceDays,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      dailyReminderMinutes: dailyReminderMinutes ?? this.dailyReminderMinutes,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      bonusXp: bonusXp ?? this.bonusXp,
      lastDailyBonusDate: clearLastDailyBonusDate
          ? null
          : (lastDailyBonusDate ?? this.lastDailyBonusDate),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': 1,
      'player_name': playerName,
      'active_title': activeTitle,
      'theme_mode': themeMode.name,
      'default_window_days': defaultWindowDays,
      'default_threshold': defaultThreshold,
      'default_grace_days': defaultGraceDays,
      'sound_enabled': soundEnabled ? 1 : 0,
      'haptics_enabled': hapticsEnabled ? 1 : 0,
      'notifications_enabled': notificationsEnabled ? 1 : 0,
      'daily_reminder_minutes': dailyReminderMinutes,
      'onboarding_completed': onboardingCompleted ? 1 : 0,
      'bonus_xp': bonusXp,
      'last_daily_bonus_date': lastDailyBonusDate,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory PlayerProfile.fromMap(Map<String, dynamic> map) {
    return PlayerProfile(
      playerName: (map['player_name'] as String?) ?? 'Player',
      activeTitle: (map['active_title'] as String?) ?? 'The Awakened',
      themeMode: HudThemeMode.fromName(map['theme_mode'] as String?),
      defaultWindowDays: (map['default_window_days'] as num?)?.toInt() ?? 14,
      defaultThreshold: (map['default_threshold'] as num?)?.toDouble() ?? 0.70,
      defaultGraceDays: (map['default_grace_days'] as num?)?.toInt() ?? 3,
      soundEnabled: (map['sound_enabled'] as num?)?.toInt() != 0,
      hapticsEnabled: (map['haptics_enabled'] as num?)?.toInt() != 0,
      notificationsEnabled: (map['notifications_enabled'] as num?)?.toInt() == 1,
      dailyReminderMinutes:
          (map['daily_reminder_minutes'] as num?)?.toInt() ?? 1200,
      onboardingCompleted: (map['onboarding_completed'] as num?)?.toInt() == 1,
      bonusXp: (map['bonus_xp'] as num?)?.toInt() ?? 0,
      lastDailyBonusDate: map['last_daily_bonus_date'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
