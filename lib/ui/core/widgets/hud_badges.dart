import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../theme/system_theme.dart';

class RankEmblemBadge extends StatelessWidget {
  const RankEmblemBadge({
    super.key,
    required this.label,
    required this.color,
    this.compact = false,
  });

  final String label;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 3.5 : 5,
      ),
      decoration: BoxDecoration(
        color: hud.canvas.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.85), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.22),
            blurRadius: 8,
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class ConsistencyStatusPill extends StatelessWidget {
  const ConsistencyStatusPill({
    super.key,
    required this.report,
  });

  final QuestConsistencyReport report;

  static Color colorFor(QuestConsistencyReport report, SystemHudPalette hud) {
    if (report.isFrozenToday && report.status != ConsistencyStatus.failed) {
      return hud.frozen;
    }
    switch (report.status) {
      case ConsistencyStatus.optimal:
        return hud.optimal;
      case ConsistencyStatus.atRisk:
        return hud.atRisk;
      case ConsistencyStatus.failed:
        return hud.dangerText;
      case ConsistencyStatus.calibrating:
        return hud.secondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final color = colorFor(report, hud);
    final label =
        report.isFrozenToday && report.status != ConsistencyStatus.failed
            ? 'FROZEN • ${report.scorePercent}%'
            : '${report.status.label} • ${report.scorePercent}%';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: hud.canvas.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.75)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Neon progress bar with optional failure threshold marker and full accessibility semantics.
class NeonProgressBar extends StatelessWidget {
  const NeonProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.thresholdMarker,
    this.semanticLabel,
  });

  final double value;
  final Color color;
  final double height;
  final double? thresholdMarker;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final clamped = value.clamp(0.0, 1.0);
    final pct = (clamped * 100).round();
    final thresholdText = thresholdMarker != null
        ? ', minimum threshold ${(thresholdMarker! * 100).round()}%'
        : '';

    return Semantics(
      label: semanticLabel ?? 'Progress',
      value: '$pct%$thresholdText',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: height + (thresholdMarker != null ? 4 : 0),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: height,
                    width: width,
                    decoration: BoxDecoration(
                      color: hud.surfaceElevated,
                      borderRadius: BorderRadius.circular(height / 2),
                      border: Border.all(
                        color: hud.borderInteractive.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    height: height,
                    width: width * clamped,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      gradient: LinearGradient(
                        colors: [
                          color.withValues(alpha: 0.75),
                          color,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.45),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  if (thresholdMarker != null)
                    Positioned(
                      left: (width * thresholdMarker!.clamp(0.0, 1.0)) - 1,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        decoration: BoxDecoration(
                          color: hud.danger,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
