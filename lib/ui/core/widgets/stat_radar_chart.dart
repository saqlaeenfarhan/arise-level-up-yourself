import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/engines/progression_engine.dart';
import '../../../domain/models/custom_stat.dart';
import '../theme/system_theme.dart';

/// Multi-axis holographic radar polygon chart supporting 3+ custom stats,
/// with graceful compact gauge display when fewer than 3 stats exist.
class StatRadarChart extends StatelessWidget {
  const StatRadarChart({
    super.key,
    required this.stats,
    required this.progressionEngine,
    this.height = 230,
  });

  final List<CustomStat> stats;
  final ProgressionEngine progressionEngine;
  final double height;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final active = stats.where((s) => !s.isArchived).toList();

    if (active.isEmpty) {
      return SizedBox(
        height: 110,
        child: Center(
          child: Text(
            'Add custom stats to generate your Player Radar.',
            style: TextStyle(color: hud.textSecondary, fontSize: 13),
          ),
        ),
      );
    }

    if (active.length < 3) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: active.map((stat) {
                final lp = progressionEngine.statLevelProgress(stat.totalXp);
                final color = Color(stat.colorHex);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 68,
                      height: 68,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: lp.progress.clamp(0.06, 1.0),
                            strokeWidth: 6,
                            backgroundColor: hud.borderMuted,
                            valueColor: AlwaysStoppedAnimation(color),
                          ),
                          Text(
                            'LV.${lp.level}',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      stat.code.toUpperCase(),
                      style: TextStyle(
                        color: hud.textPrimary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Text(
              'Add ${3 - active.length} more stat${3 - active.length == 1 ? '' : 's'} to unlock the full Holographic Radar.',
              style: TextStyle(color: hud.textSecondary, fontSize: 11),
            ),
          ],
        ),
      );
    }

    // Display up to 8 highest-order stats cleanly on the radar polygon.
    final displayed = active.take(8).toList();
    final values = displayed.map((s) {
      final lp = progressionEngine.statLevelProgress(s.totalXp);
      return lp.level + lp.progress;
    }).toList();
    final maxVal = values.fold<double>(3.0, math.max);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _RadarPainter(
          stats: displayed,
          normalizedValues:
              values.map((v) => (v / maxVal).clamp(0.16, 1.0)).toList(),
          levels: displayed
              .map((s) => progressionEngine.statLevelProgress(s.totalXp).level)
              .toList(),
          primaryColor: hud.primary,
          gridColor: hud.borderMuted,
          labelColor: hud.textPrimary,
          sublabelColor: hud.textSecondary,
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({
    required this.stats,
    required this.normalizedValues,
    required this.levels,
    required this.primaryColor,
    required this.gridColor,
    required this.labelColor,
    required this.sublabelColor,
  });

  final List<CustomStat> stats;
  final List<double> normalizedValues;
  final List<int> levels;
  final Color primaryColor;
  final Color gridColor;
  final Color labelColor;
  final Color sublabelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.34;
    final count = stats.length;
    final angleStep = (2 * math.pi) / count;
    const startAngle = -math.pi / 2;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 4 concentric rings
    for (var ring = 1; ring <= 4; ring++) {
      final r = radius * (ring / 4);
      final ringPath = Path();
      for (var i = 0; i < count; i++) {
        final angle = startAngle + i * angleStep;
        final pt = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          ringPath.moveTo(pt.dx, pt.dy);
        } else {
          ringPath.lineTo(pt.dx, pt.dy);
        }
      }
      ringPath.close();
      canvas.drawPath(ringPath, gridPaint);
    }

    // Radial spokes
    for (var i = 0; i < count; i++) {
      final angle = startAngle + i * angleStep;
      final end = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, end, gridPaint);
    }

    // Data polygon
    final dataPath = Path();
    final vertices = <Offset>[];
    for (var i = 0; i < count; i++) {
      final angle = startAngle + i * angleStep;
      final r = radius * normalizedValues[i];
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      vertices.add(pt);
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }
    }
    dataPath.close();

    final fillPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    canvas.drawPath(dataPath, fillPaint);

    final strokePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(dataPath, strokePaint);

    // Vertices & Labels
    for (var i = 0; i < count; i++) {
      final statColor = Color(stats[i].colorHex);
      canvas.drawCircle(
        vertices[i],
        4.0,
        Paint()..color = statColor,
      );

      final angle = startAngle + i * angleStep;
      final labelRadius = radius + 24;
      final anchor = Offset(
        center.dx + labelRadius * math.cos(angle),
        center.dy + labelRadius * math.sin(angle),
      );

      final tp = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: '${stats[i].code.toUpperCase()}\n',
              style: TextStyle(
                color: labelColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
            TextSpan(
              text: 'LV.${levels[i]}',
              style: TextStyle(
                color: statColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(anchor.dx - tp.width / 2, anchor.dy - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.stats != stats ||
        oldDelegate.normalizedValues != normalizedValues ||
        oldDelegate.primaryColor != primaryColor;
  }
}
