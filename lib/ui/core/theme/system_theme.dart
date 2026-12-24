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
    required this.dangerSolid,
    required this.dangerText,
    required this.frozen,
    required this.textPrimary,
    required this.textSecondary,
    required this.borderMuted,
    required this.borderInteractive,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color primary;
  final Color secondary;
  final Color optimal;
  final Color atRisk;

  /// Vivid crimson for borders, glows, and alert accents.
  final Color danger;

  /// Deep crimson background achieving >= 5.0:1 contrast with white text.
  final Color dangerSolid;

  /// High-contrast rose-crimson text achieving >= 5.4:1 on dark/tinted alert cards.
  final Color dangerText;

  final Color frozen;
  final Color textPrimary;
  final Color textSecondary;
  final Color borderMuted;
  final Color borderInteractive;

  static const SystemHudPalette cyan = SystemHudPalette(
    canvas: Color(0xFF050814),
    surface: Color(0xFF0B1224),
    surfaceElevated: Color(0xFF101C36),
    primary: Color(0xFF00E5FF),
    secondary: Color(0xFF38BDF8),
    optimal: Color(0xFF00F5A0),
    atRisk: Color(0xFFFFB020),
    danger: Color(0xFFFF2A5F),
    dangerSolid: Color(0xFFD9164B),
    dangerText: Color(0xFFFF6B8B),
    frozen: Color(0xFF7DD3FC),
    textPrimary: Color(0xFFEAF6FF),
    textSecondary: Color(0xFF9BB4D6),
    borderMuted: Color(0xFF1E3254),
    borderInteractive: Color(0xFF3D5D8F),
  );

  static const SystemHudPalette monarch = SystemHudPalette(
    canvas: Color(0xFF070512),
    surface: Color(0xFF120D24),
    surfaceElevated: Color(0xFF1B1338),
    primary: Color(0xFFC084FC),
    secondary: Color(0xFF93A5FD),
    optimal: Color(0xFF34D399),
    atRisk: Color(0xFFFBBF24),
    danger: Color(0xFFFF2A5F),
    dangerSolid: Color(0xFFD9164B),
    dangerText: Color(0xFFFF6B8B),
    frozen: Color(0xFF93C5FD),
    textPrimary: Color(0xFFF5F0FF),
    textSecondary: Color(0xFFB6A6DB),
    borderMuted: Color(0xFF312257),
    borderInteractive: Color(0xFF5D4499),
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
    Color? dangerSolid,
    Color? dangerText,
    Color? frozen,
    Color? textPrimary,
    Color? textSecondary,
    Color? borderMuted,
    Color? borderInteractive,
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
      dangerSolid: dangerSolid ?? this.dangerSolid,
      dangerText: dangerText ?? this.dangerText,
      frozen: frozen ?? this.frozen,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      borderMuted: borderMuted ?? this.borderMuted,
      borderInteractive: borderInteractive ?? this.borderInteractive,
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
      dangerSolid: Color.lerp(dangerSolid, other.dangerSolid, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      frozen: Color.lerp(frozen, other.frozen, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      borderMuted: Color.lerp(borderMuted, other.borderMuted, t)!,
      borderInteractive:
          Color.lerp(borderInteractive, other.borderInteractive, t)!,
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
      error: palette.dangerSolid,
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
      focusColor: palette.primary.withValues(alpha: 0.24),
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
        hintStyle: TextStyle(color: palette.textSecondary.withValues(alpha: 0.88)),
        labelStyle: TextStyle(color: palette.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.borderInteractive),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.borderInteractive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.canvas,
          minimumSize: const Size(48, 48),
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
          minimumSize: const Size(48, 48),
          side: BorderSide(color: palette.primary.withValues(alpha: 0.75)),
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
          return palette.textPrimary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.surfaceElevated;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return palette.borderInteractive;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.primary,
        inactiveTrackColor: palette.borderInteractive,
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

  static const Map<int, String> colorNames = {
    0xFF00E5FF: 'Electric Cyan',
    0xFF38BDF8: 'Ice Blue',
    0xFF00F5A0: 'Emerald Pulse',
    0xFFC084FC: 'Monarch Violet',
    0xFFFF6B8B: 'Crimson Rose',
    0xFFFFB020: 'Solar Gold',
    0xFFFB7185: 'Neon Coral',
    0xFF2DD4BF: 'Teal Aura',
    0xFF93A5FD: 'Astral Indigo',
    0xFFFB923C: 'Ember Orange',
  };

  static List<int> get colors => colorNames.keys.toList(growable: false);

  static String colorNameFor(int hex) => colorNames[hex] ?? 'Custom Color';

  static IconData iconFor(String key) => icons[key] ?? Icons.bolt_rounded;
}
