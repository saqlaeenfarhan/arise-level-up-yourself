import 'package:flutter/material.dart';

import '../../../domain/models/player_profile.dart';

@immutable
class SystemHudPalette extends ThemeExtension<SystemHudPalette> {
  const SystemHudPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.primary,
    required this.secondary,
    required this.optimal,
    required this.atRisk,
    required this.danger,
    required this.frozen,
    required this.textPrimary,
    required this.textSecondary,
    required this.borderMuted,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color primary;
  final Color secondary;
  final Color optimal;
  final Color atRisk;
  final Color danger;
  final Color frozen;
  final Color textPrimary;
  final Color textSecondary;
  final Color borderMuted;

  static const SystemHudPalette cyan = SystemHudPalette(
    canvas: Color(0xFF050814),
    surface: Color(0xFF0B1224),
    surfaceElevated: Color(0xFF101C36),
    primary: Color(0xFF00E5FF),
    secondary: Color(0xFF38BDF8),
    optimal: Color(0xFF00F5A0),
    atRisk: Color(0xFFFFB020),
    danger: Color(0xFFFF2A5F),
    frozen: Color(0xFF7DD3FC),
    textPrimary: Color(0xFFEAF6FF),
    textSecondary: Color(0xFF8AA4C8),
    borderMuted: Color(0xFF1E3254),
  );

  static const SystemHudPalette monarch = SystemHudPalette(
    canvas: Color(0xFF070512),
    surface: Color(0xFF120D24),
    surfaceElevated: Color(0xFF1B1338),
    primary: Color(0xFFA855F7),
    secondary: Color(0xFF818CF8),
    optimal: Color(0xFF34D399),
    atRisk: Color(0xFFFBBF24),
    danger: Color(0xFFFF2A5F),
    frozen: Color(0xFF93C5FD),
    textPrimary: Color(0xFFF5F0FF),
    textSecondary: Color(0xFFA393C7),
    borderMuted: Color(0xFF312257),
  );

  static SystemHudPalette forMode(HudThemeMode mode) {
    return mode == HudThemeMode.monarch ? monarch : cyan;
  }

  @override
  SystemHudPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? primary,
    Color? secondary,
    Color? optimal,
    Color? atRisk,
    Color? danger,
    Color? frozen,
    Color? textPrimary,
    Color? textSecondary,
    Color? borderMuted,
  }) {
    return SystemHudPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      optimal: optimal ?? this.optimal,
      atRisk: atRisk ?? this.atRisk,
      danger: danger ?? this.danger,
      frozen: frozen ?? this.frozen,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      borderMuted: borderMuted ?? this.borderMuted,
    );
  }

  @override
  SystemHudPalette lerp(ThemeExtension<SystemHudPalette>? other, double t) {
    if (other is! SystemHudPalette) return this;
    return SystemHudPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      optimal: Color.lerp(optimal, other.optimal, t)!,
      atRisk: Color.lerp(atRisk, other.atRisk, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      frozen: Color.lerp(frozen, other.frozen, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      borderMuted: Color.lerp(borderMuted, other.borderMuted, t)!,
    );
  }
}

extension SystemHudContext on BuildContext {
  SystemHudPalette get hud =>
      Theme.of(this).extension<SystemHudPalette>() ?? SystemHudPalette.cyan;
}

class SystemTheme {
  SystemTheme._();

  static ThemeData build(HudThemeMode mode) {
    final palette = SystemHudPalette.forMode(mode);
    final colorScheme = ColorScheme.dark(
      primary: palette.primary,
      secondary: palette.secondary,
      surface: palette.surface,
      error: palette.danger,
      onPrimary: palette.canvas,
      onSecondary: palette.canvas,
      onSurface: palette.textPrimary,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.borderMuted),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        hintStyle: TextStyle(color: palette.textSecondary.withValues(alpha: 0.7)),
        labelStyle: TextStyle(color: palette.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.borderMuted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.canvas,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.primary,
          side: BorderSide(color: palette.primary.withValues(alpha: 0.7)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.canvas;
          return palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.surfaceElevated;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.primary,
        inactiveTrackColor: palette.borderMuted,
        thumbColor: palette.primary,
        overlayColor: palette.primary.withValues(alpha: 0.2),
        valueIndicatorColor: palette.surfaceElevated,
        valueIndicatorTextStyle: TextStyle(
          color: palette.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.primary.withValues(alpha: 0.6)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dividerColor: palette.borderMuted,
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
        titleLarge: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
        titleMedium: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(
          color: palette.textPrimary,
        ),
        bodySmall: TextStyle(
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

class StatVisualCatalog {
  StatVisualCatalog._();

  static const Map<String, IconData> icons = {
    'code': Icons.code_rounded,
    'fitness': Icons.fitness_center_rounded,
    'run': Icons.directions_run_rounded,
    'book': Icons.menu_book_rounded,
    'shield': Icons.shield_rounded,
    'brain': Icons.psychology_rounded,
    'bolt': Icons.bolt_rounded,
    'heart': Icons.favorite_rounded,
    'timer': Icons.timer_rounded,
    'music': Icons.music_note_rounded,
    'palette': Icons.palette_rounded,
    'work': Icons.work_rounded,
    'finance': Icons.account_balance_wallet_rounded,
    'language': Icons.translate_rounded,
    'target': Icons.track_changes_rounded,
    'flame': Icons.local_fire_department_rounded,
    'star': Icons.auto_awesome_rounded,
    'moon': Icons.bedtime_rounded,
  };

  static const List<int> colors = [
    0xFF00E5FF, // Electric Cyan
    0xFF38BDF8, // Ice Blue
    0xFF00F5A0, // Emerald Pulse
    0xFFA855F7, // Monarch Violet
    0xFFFF4D6D, // Crimson Blade
    0xFFFFB020, // Solar Gold
    0xFFFB7185, // Rose Neon
    0xFF2DD4BF, // Teal Aura
    0xFF818CF8, // Astral Indigo
    0xFFF97316, // Ember Orange
  ];

  static IconData iconFor(String key) => icons[key] ?? Icons.bolt_rounded;
}
