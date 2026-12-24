import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../theme/system_theme.dart';

class ConsistencyHeatmap extends StatefulWidget {
  const ConsistencyHeatmap({
    super.key,
    required this.cells,
  });

  final List<HeatmapDayCell> cells;

  @override
  State<ConsistencyHeatmap> createState() => _ConsistencyHeatmapState();
}

class _ConsistencyHeatmapState extends State<ConsistencyHeatmap> {
  HeatmapDayCell? _selected;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final weeks = (widget.cells.length / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Weekday labels column
            Column(
              children: const ['M', '', 'W', '', 'F', '', 'S']
                  .map(
                    (lbl) => SizedBox(
                      height: 17,
                      width: 16,
                      child: Center(
                        child: Text(
                          lbl,
                          style: TextStyle(
                            fontSize: 9,
                            color: Color(0xFF7D93B2),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  children: List.generate(weeks, (weekIndex) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Column(
                        children: List.generate(7, (dayIndex) {
                          final idx = weekIndex * 7 + dayIndex;
                          if (idx >= widget.cells.length) {
                            return const SizedBox(width: 14, height: 14);
                          }
                          final cell = widget.cells[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: GestureDetector(
                              onTap: cell.isFuture
                                  ? null
                                  : () => setState(() => _selected = cell),
                              child: _buildCell(cell, hud),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            _LegendDot(color: hud.surfaceElevated, label: 'None'),
            _LegendDot(
              color: hud.primary.withValues(alpha: 0.45),
              label: 'Partial',
            ),
            _LegendDot(color: hud.primary, label: 'Full'),
            _LegendDot(color: hud.frozen, label: 'Freeze'),
            _LegendDot(
              color: Colors.transparent,
              borderColor: hud.danger,
              label: 'Failed',
            ),
          ],
        ),
        if (_selected != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: hud.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: hud.borderMuted),
            ),
            child: Row(
              children: [
                Text(
                  _selected!.dateKey,
                  style: TextStyle(
                    color: hud.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _selected!.isFrozen
                        ? 'Freeze Mode Active — Protected from decay'
                        : '${_selected!.completedQuests} / ${_selected!.scheduledQuests} quests completed'
                            '${_selected!.hasFailureEvent ? ' • Failure recorded' : ''}',
                    style: TextStyle(
                      color: hud.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCell(HeatmapDayCell cell, SystemHudPalette hud) {
    final isSelected = _selected?.dateKey == cell.dateKey;
    Color fill;
    if (cell.isFuture) {
      fill = hud.canvas.withValues(alpha: 0.35);
    } else if (cell.isFrozen) {
      fill = hud.frozen.withValues(alpha: 0.65);
    } else if (cell.completedQuests == 0) {
      fill = hud.surfaceElevated;
    } else if (cell.intensity < 0.45) {
      fill = hud.primary.withValues(alpha: 0.32);
    } else if (cell.intensity < 0.85) {
      fill = hud.primary.withValues(alpha: 0.62);
    } else {
      fill = hud.primary;
    }

    final borderColor = isSelected
        ? Colors.white
        : (cell.hasFailureEvent
            ? hud.danger
            : hud.borderMuted.withValues(alpha: 0.45));

    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: borderColor,
          width: (cell.hasFailureEvent || isSelected) ? 1.5 : 0.6,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: borderColor ?? hud.borderMuted,
              width: borderColor != null ? 1.4 : 0.7,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: hud.textSecondary, fontSize: 10),
        ),
      ],
    );
  }
}
