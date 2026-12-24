<p align="center">
  <img src="assets/icons/arise_logo.png" alt="ARISE App Logo" width="140" />
</p>

# ARISE: Level Up Yourself

A *Solo Leveling*-inspired **Android & iOS** real-life progression app built with **Flutter**. Create fully customizable real-life stats (Coding, Fitness, Strength, Reading, Focus, or anything you want), level them up directly through recurring quests and multi-step Dungeon/Boss goals, and stay accountable with a forgiving **Rolling Window Consistency Engine** instead of brittle streak counters.

---

## Key Features

- **Fully Customizable Stats & Direct Stat XP**
  - Create unlimited custom stats with custom short codes, icons, and neon colors.
  - Quests support **multi-stat XP rewards**, automatically leveling linked stats, your overall **Player Level**, **Player Ranks** (`E-RANK` → `MONARCH`), and unlockable/custom **Titles**.
- **Rolling Window Consistency Engine (Not a Streak System)**
  - Evaluates scheduled completions over a configurable rolling window (default `14 days`) against a customizable failure threshold (default `70%`).
  - Miss occasional days with clear **`OPTIMAL` → `AT RISK`** status and exact miss-buffer counts (`2 MISSES BUFFER`, `NEXT MISS FAILS`).
  - Includes a **Ramp-Up Grace** period for new quests (`CALIBRATING`) and **Vacation / Rest Freeze Mode** to pause consistency windows cleanly during travel or illness.
  - Dropping below threshold triggers a crimson **`[FAILED]`** alert with three recovery options: complete a customizable Solo Leveling **Penalty / Recovery Quest**, rebuild naturally over upcoming days, or reset the window (with zero permanent stat loss).
- **Flexible Quests & Dungeon / Boss Goals**
  - **Recurring Quests**: Check-off, numeric counter targets (e.g., `100 reps`, `20 pages`), or timed sessions with a built-in live **System Timer**; scheduled daily, on specific weekdays, or `X times/week`.
  - **One-Time Dungeon / Boss Milestones**: Multi-step projects with rank badges (`E`–`S`), floor checkpoints, deadlines, and large multi-stat XP bounties.
- **Holographic System HUD & Analytics**
  - Toggleable **System Cyan** and **Shadow Monarch Violet** HUD themes.
  - Dynamic **Stat Radar Chart** and interactive **12-Week Consistency Heatmap**.
  - Pure-Dart synthesized HUD sound effects, haptic feedback, and local `[SYSTEM]` reminder notifications.
- **100% Offline-First**
  - Stored locally in SQLite with full **JSON Backup & Restore**.

---

## Running Locally

### Prerequisites
- Flutter SDK `3.32+` / Dart `3.8+`

### Install Dependencies & Run Tests
```bash
flutter pub get
flutter analyze
flutter test
```

### Run on Android
```bash
flutter run
```

### Run on iOS (macOS + Xcode)
```bash
cd ios && pod install && cd ..
flutter run -d ios
```
