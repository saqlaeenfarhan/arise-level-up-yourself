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
  String? _selectedDateKey;

  HeatmapDayCell? _resolveSelected() {
    if (_selectedDateKey == null) return null;
    for (final cell in widget.cells) {
      if (cell.dateKey == _selectedDateKey) return cell;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final weeks = (widget.cells.length / 7).ceil();
    final selected = _resolveSelected();
    const cellSize = 20.0;
    const cellGap = 4.0;
    const rowPitch = cellSize + cellGap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Column(
                children: const ['M', '', 'W', '', 'F', '', 'S']
                    .map(
                      (lbl) => SizedBox(
                        height: rowPitch,
                        width: 18,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              lbl,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: hud.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  children: List.generate(weeks, (weekIndex) {
                    return Padding(
                      padding: const EdgeInsets.only(right: cellGap),
                      child: Column(
                        children: List.generate(7, (dayIndex) {
                          final idx = weekIndex * 7 + dayIndex;
                          if (idx >= widget.cells.length) {
                            return const SizedBox(
                              width: cellSize,
                              height: cellSize,
                            );
                          }
                          final cell = widget.cells[idx];
                          final isSelected = _selectedDateKey == cell.dateKey;
                          final cellDesc = cell.isFuture
                              ? '${cell.dateKey}, upcoming'
                              : cell.isFrozen
                                  ? '${cell.dateKey}, Freeze Mode active'
                                  : '${cell.dateKey}, ${cell.completedQuests} of ${cell.scheduledQuests} quests completed'
                                      '${cell.hasFailureEvent ? ', failure recorded' : ''}';

                          return Padding(
                            padding: const EdgeInsets.only(bottom: cellGap),
                            child: Semantics(
                              button: !cell.isFuture,
                              selected: isSelected,
                              enabled: !cell.isFuture,
                              label: cellDesc,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(4),
                                  onTap: cell.isFuture
                                      ? null
                                      : () => setState(
                                            () => _selectedDateKey = cell.dateKey,
                                          ),
                                  child: _buildCell(
                                    cell,
                                    hud,
                                    isSelected: isSelected,
                                    size: cellSize,
                                  ),
                                ),
                              ),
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
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendDot(color: hud.surfaceElevated, label: 'None'),
            _LegendDot(
              color: hud.primary.withValues(alpha: 0.45),
              label: 'Partial',
            ),
            _LegendDot(color: hud.primary, label: 'Full'),
            _LegendDot(
              color: hud.frozen.withValues(alpha: 0.65),
              showCenterDot: true,
              label: 'Freeze',
            ),
            _LegendDot(
              color: Colors.transparent,
              borderColor: hud.danger,
              label: 'Failed',
            ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 10),
          Semantics(
            container: true,
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: hud.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: hud.borderInteractive),
              ),
              child: Row(
                children: [
                  Text(
                    selected.dateKey,
                    style: TextStyle(
                      color: hud.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      selected.isFrozen
                          ? 'Freeze Mode Active — Protected from decay'
                          : '${selected.completedQuests} / ${selected.scheduledQuests} quests completed'
                              '${selected.hasFailureEvent ? ' • Failure recorded' : ''}',
                      style: TextStyle(
                        color: hud.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCell(
    HeatmapDayCell cell,
    SystemHudPalette hud, {
    required bool isSelected,
    required double size,
  }) {
    Color fill;
    if (cell.isFuture) {
      fill = hud.canvas.withValues(alpha: 0.35);
    } else if (cell.isFrozen) {
      fill = hud.frozen.withValues(alpha: 0.55);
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
            : hud.borderMuted.withValues(alpha: 0.55));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: borderColor,
          width: (cell.hasFailureEvent || isSelected) ? 1.8 : 0.7,
        ),
      ),
      child: cell.isFrozen
          ? Center(
              child: Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: hud.canvas,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
    this.showCenterDot = false,
  });

  final Color color;
  final Color? borderColor;
  final bool showCenterDot;
  final String label;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: borderColor ?? hud.borderInteractive,
              width: borderColor != null ? 1.6 : 0.8,
            ),
          ),
          child: showCenterDot
              ? Center(
                  child: Container(
                    width: 3.5,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: hud.canvas,
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(color: hud.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}
