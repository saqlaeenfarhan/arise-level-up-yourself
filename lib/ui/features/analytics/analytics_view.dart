import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/consistency_heatmap.dart';
import '../../core/widgets/hud_badges.dart';
import '../../core/widgets/system_frame.dart';
import '../quests/penalty_quest_dialog.dart';
import '../system_controller.dart';
import 'freeze_manager_sheet.dart';

class AnalyticsView extends StatelessWidget {
  const AnalyticsView({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.overallConsistency;
        final activeQuests = controller.activeQuests;
        final events = controller.events;

        return Scaffold(
          appBar: AppBar(
            title: const Text('CONSISTENCY'),
            actions: [
              TextButton.icon(
                onPressed: () =>
                    FreezeManagerSheet.show(context, controller: controller),
                icon: Icon(Icons.ac_unit_rounded, color: hud.frozen, size: 18),
                label: Text(
                  'FREEZE',
                  style: TextStyle(
                    color: hud.frozen,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Overview KPI Grid
              Row(
                children: [
                  Expanded(
                    child: SystemFrame(
                      accentColor: summary.failedCount > 0
                          ? hud.danger
                          : (summary.atRiskCount > 0 ? hud.atRisk : hud.optimal),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OVERALL SCORE',
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${summary.overallPercent}%',
                            style: TextStyle(
                              color: hud.primary,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            summary.isCurrentlyFrozen
                                ? 'Freeze Active Today'
                                : '${summary.totalActiveQuests} active quests',
                            style: TextStyle(
                              color: summary.isCurrentlyFrozen
                                  ? hud.frozen
                                  : hud.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SystemFrame(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QUESTS CLEARED',
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${controller.totalCompletedQuestLogs}',
                            style: TextStyle(
                              color: hud.textPrimary,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${controller.penaltyRecoveriesCount} penalties survived',
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const SystemSectionHeader(title: '12-Week Activity Heatmap'),
              const SizedBox(height: 8),
              SystemFrame(
                child: ConsistencyHeatmap(cells: controller.heatmapCells),
              ),

              const SizedBox(height: 18),
              SystemSectionHeader(
                title: 'Vacation / Rest Freeze Mode',
                accentColor: hud.frozen,
                trailing: TextButton(
                  onPressed: () =>
                      FreezeManagerSheet.show(context, controller: controller),
                  child: const Text('MANAGE'),
                ),
              ),
              const SizedBox(height: 6),
              SystemFrame(
                accentColor: hud.frozen,
                child: Row(
                  children: [
                    Icon(Icons.ac_unit_rounded, color: hud.frozen, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        summary.isCurrentlyFrozen
                            ? 'Today is frozen — rolling windows are paused cleanly.'
                            : 'Need a sick day or travel break? Freeze today or schedule dates without losing consistency.',
                        style: TextStyle(color: hud.textSecondary, fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: summary.isCurrentlyFrozen,
                      onChanged: (_) => controller.toggleFreezeToday(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const SystemSectionHeader(title: 'Per-Quest Rolling Windows'),
              const SizedBox(height: 8),
              if (activeQuests.isEmpty)
                SystemFrame(
                  child: Text(
                    'Add recurring quests to track rolling consistency windows and miss buffers here.',
                    style: TextStyle(color: hud.textSecondary, fontSize: 13),
                  ),
                )
              else
                ...activeQuests.map((quest) {
                  final report = controller.reportForQuest(quest.id)!;
                  final statusColor = ConsistencyStatusPill.colorFor(report, hud);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SystemFrame(
                      isAlert: report.status == ConsistencyStatus.failed,
                      accentColor: statusColor,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  quest.title,
                                  style: TextStyle(
                                    color: hud.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              ConsistencyStatusPill(report: report),
                            ],
                          ),
                          const SizedBox(height: 8),
                          NeonProgressBar(
                            value: report.score,
                            color: statusColor,
                            height: 7,
                            thresholdMarker: report.threshold,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  '${report.completedCount}/${report.scheduledCount} in ${report.windowDays}d window (min ${report.thresholdPercent}%)',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: hud.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                report.bufferSummary,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (report.dailySnapshots.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: report.dailySnapshots.map((snap) {
                                Color dotColor;
                                switch (snap.state) {
                                  case DayCellState.completed:
                                    dotColor = hud.optimal;
                                  case DayCellState.missed:
                                    dotColor = hud.danger.withValues(alpha: 0.75);
                                  case DayCellState.frozen:
                                    dotColor = hud.frozen;
                                  case DayCellState.pendingToday:
                                    dotColor = hud.primary.withValues(alpha: 0.4);
                                  case DayCellState.unscheduled:
                                    dotColor = hud.borderMuted.withValues(alpha: 0.4);
                                }
                                return Tooltip(
                                  message: '${snap.dateKey}: ${snap.state.name}',
                                  child: Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      borderRadius: BorderRadius.circular(2.5),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          if (report.status == ConsistencyStatus.failed) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: hud.danger,
                                side: BorderSide(color: hud.danger),
                              ),
                              onPressed: () => PenaltyQuestDialog.show(
                                context,
                                controller: controller,
                                quest: quest,
                                report: report,
                              ),
                              icon: const Icon(Icons.warning_amber_rounded,
                                  size: 16),
                              label: const Text('OPEN PENALTY ZONE'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),

              if (events.isNotEmpty) ...[
                const SizedBox(height: 16),
                const SystemSectionHeader(title: 'Consistency Event Log'),
                const SizedBox(height: 8),
                SystemFrame(
                  child: Column(
                    children: events.take(10).map((e) {
                      final color = switch (e.eventType) {
                        ConsistencyEventType.failed => hud.danger,
                        ConsistencyEventType.penaltyRecovered => hud.optimal,
                        ConsistencyEventType.windowReset => hud.secondary,
                      };
                      final label = switch (e.eventType) {
                        ConsistencyEventType.failed => 'FAILED',
                        ConsistencyEventType.penaltyRecovered => 'PENALTY CLEARED',
                        ConsistencyEventType.windowReset => 'WINDOW RESET',
                      };
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$label • ${e.dateKey}',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (e.note.isNotEmpty)
                                    Text(
                                      e.note,
                                      style: TextStyle(
                                        color: hud.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
