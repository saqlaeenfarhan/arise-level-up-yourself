import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const int _schemaVersion = 3;
  static const String _dbName = 'arise_system.db';

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? customPath,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final String dbPath;
    if (customPath != null) {
      dbPath = customPath;
    } else {
      final dir = await dbFactory.getDatabasesPath();
      dbPath = p.join(dir, _dbName);
    }

    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        singleInstance: customPath == null,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              "ALTER TABLE quest_logs ADD COLUMN stat_xp_awarded_json TEXT NOT NULL DEFAULT '{}'",
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_consistency_events_quest ON consistency_events(quest_id)',
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_boss_steps_boss ON boss_steps(boss_id)',
            );
          }
          if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE player_profile ADD COLUMN last_daily_bonus_date TEXT',
            );
          }
        },
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE player_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        player_name TEXT NOT NULL,
        active_title TEXT NOT NULL,
        theme_mode TEXT NOT NULL,
        default_window_days INTEGER NOT NULL,
        default_threshold REAL NOT NULL,
        default_grace_days INTEGER NOT NULL,
        sound_enabled INTEGER NOT NULL,
        haptics_enabled INTEGER NOT NULL,
        notifications_enabled INTEGER NOT NULL,
        daily_reminder_minutes INTEGER NOT NULL,
        onboarding_completed INTEGER NOT NULL,
        bonus_xp INTEGER NOT NULL DEFAULT 0,
        last_daily_bonus_date TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE custom_stats (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        code TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color_hex INTEGER NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        total_xp INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE quests (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        tracking_type TEXT NOT NULL,
        target_value INTEGER NOT NULL DEFAULT 1,
        unit_label TEXT NOT NULL DEFAULT '',
        schedule_type TEXT NOT NULL,
        weekdays_mask INTEGER NOT NULL DEFAULT 127,
        weekly_target INTEGER NOT NULL DEFAULT 5,
        window_days INTEGER NOT NULL DEFAULT 14,
        min_threshold REAL NOT NULL DEFAULT 0.70,
        grace_days INTEGER NOT NULL DEFAULT 3,
        penalty_title TEXT NOT NULL DEFAULT '',
        penalty_xp INTEGER NOT NULL DEFAULT 30,
        reminder_minutes INTEGER,
        window_reset_at TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE quest_stat_rewards (
        quest_id TEXT NOT NULL,
        stat_id TEXT NOT NULL,
        xp_amount INTEGER NOT NULL,
        PRIMARY KEY (quest_id, stat_id),
        FOREIGN KEY (quest_id) REFERENCES quests(id) ON DELETE CASCADE,
        FOREIGN KEY (stat_id) REFERENCES custom_stats(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE quest_logs (
        id TEXT PRIMARY KEY,
        quest_id TEXT NOT NULL,
        date_key TEXT NOT NULL,
        progress_value INTEGER NOT NULL DEFAULT 0,
        is_completed INTEGER NOT NULL DEFAULT 0,
        xp_awarded INTEGER NOT NULL DEFAULT 0,
        stat_xp_awarded_json TEXT NOT NULL DEFAULT '{}',
        completed_at TEXT,
        UNIQUE (quest_id, date_key),
        FOREIGN KEY (quest_id) REFERENCES quests(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE consistency_events (
        id TEXT PRIMARY KEY,
        quest_id TEXT NOT NULL,
        event_type TEXT NOT NULL,
        date_key TEXT NOT NULL,
        score_snapshot REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (quest_id) REFERENCES quests(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_consistency_events_quest
      ON consistency_events(quest_id)
    ''');

    await db.execute('''
      CREATE TABLE boss_goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        rank_tier TEXT NOT NULL,
        deadline_at TEXT,
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE boss_stat_rewards (
        boss_id TEXT NOT NULL,
        stat_id TEXT NOT NULL,
        xp_amount INTEGER NOT NULL,
        PRIMARY KEY (boss_id, stat_id),
        FOREIGN KEY (boss_id) REFERENCES boss_goals(id) ON DELETE CASCADE,
        FOREIGN KEY (stat_id) REFERENCES custom_stats(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE boss_steps (
        id TEXT PRIMARY KEY,
        boss_id TEXT NOT NULL,
        title TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (boss_id) REFERENCES boss_goals(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_boss_steps_boss
      ON boss_steps(boss_id)
    ''');

    await db.execute('''
      CREATE TABLE freeze_periods (
        id TEXT PRIMARY KEY,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        reason TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE player_titles (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        is_custom INTEGER NOT NULL DEFAULT 0,
        unlocked_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() => db.close();
}
