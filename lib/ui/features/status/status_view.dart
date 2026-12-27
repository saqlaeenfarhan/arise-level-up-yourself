import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../../../domain/models/custom_stat.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/hud_badges.dart';
import '../../core/widgets/stat_radar_chart.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';
import 'stat_editor_sheet.dart';
import 'titles_sheet.dart';

class StatusView extends StatefulWidget {
  const StatusView({
    super.key,
    required this.controller,
    required this.onNavigateToQuests,
  });

  final SystemController controller;
  final VoidCallback onNavigateToQuests;

  @override
  State<StatusView> createState() => _StatusViewState();
}

class _StatusViewState extends State<StatusView> {
  bool _isReordering = false;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final profile = controller.profile;
        final level = controller.playerLevel;
        final rank = controller.playerRank;
        final overall = controller.overallConsistency;
        final activeStats = controller.activeStats;
        final archivedStats = controller.archivedStats;
        final isReordering = _isReordering && activeStats.length > 1;
        final failedQuests = controller.activeQuests
            .where(
              (q) =>
                  controller.reportForQuest(q.id)?.status ==
                  ConsistencyStatus.failed,
            )
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('STATUS'),
            actions: [
              IconButton(
                key: const Key('status_freeze_toggle_btn'),
                tooltip: overall.isCurrentlyFrozen
                    ? 'Disable Freeze Mode'
                    : 'Activate Rest Freeze Today',
                onPressed: () => controller.toggleFreezeToday(),
                icon: Icon(
                  overall.isCurrentlyFrozen
                      ? Icons.ac_unit_rounded
                      : Icons.ac_unit_outlined,
                  color: overall.isCurrentlyFrozen
                      ? hud.frozen
                      : hud.textSecondary,
                ),
              ),
              IconButton(
                key: const Key('add_stat_appbar_btn'),
                tooltip: 'Add Custom Stat',
                onPressed: () =>
                    StatEditorSheet.show(context, controller: controller),
                icon: Icon(Icons.add_box_outlined, color: hud.primary),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
            children: [
              // Player Status Card
              SystemFrame(
                elevated: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Player Level Core Box (scales cleanly at 200% text scale & 3-digit levels)
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 68,
                            minHeight: 68,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: hud.canvas.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hud.primary.withValues(alpha: 0.75),
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'LV.',
                                  style: TextStyle(
                                    color: hud.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${level.level}',
                                    style: TextStyle(
                                      color: hud.textPrimary,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      height: 1.05,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      profile.playerName,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: hud.textPrimary,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  RankEmblemBadge(
                                    label: rank.label,
                                    color: Color(rank.colorHex),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Semantics(
                                button: true,
                                label:
                                    'Equipped title: ${profile.activeTitle}. Tap to change',
                                child: InkWell(
                                  onTap: () => TitlesSheet.show(
                                    context,
                                    controller: controller,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.military_tech_rounded,
                                          size: 16,
                                          color: hud.secondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            'TITLE: ${profile.activeTitle}',
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: hud.secondary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 16,
                                          color: hud.textSecondary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'TOTAL XP: ${controller.totalPlayerXp}',
                                style: TextStyle(
                                  color: hud.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'PLAYER XP TO LV.${level.level + 1}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${level.currentLevelXp} / ${level.xpForNextLevel} XP',
                          style: TextStyle(
                            color: hud.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    NeonProgressBar(
                      value: level.progress,
                      color: hud.primary,
                      height: 9,
                    ),
                    const SizedBox(height: 14),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _HudMetricTile(
                              label: 'OVERALL CONSISTENCY',
                              value: overall.isCurrentlyFrozen
                                  ? 'FROZEN (${overall.overallPercent}%)'
                                  : '${overall.overallPercent}%',
                              color: overall.isCurrentlyFrozen
                                  ? hud.frozen
                                  : (overall.failedCount > 0
                                      ? hud.dangerText
                                      : (overall.atRiskCount > 0
                                          ? hud.atRisk
                                          : hud.optimal)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _HudMetricTile(
                              label: 'QUEST STATUS',
                              value:
                                  '${overall.optimalCount} OPT · ${overall.atRiskCount} RISK · ${overall.failedCount} FAIL',
                              color: hud.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Active Freeze Banner
              if (overall.isCurrentlyFrozen) ...[
                const SizedBox(height: 12),
                SystemFrame(
                  accentColor: hud.frozen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.ac_unit_rounded, color: hud.frozen, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'FREEZE MODE ACTIVE — Today is protected from consistency decay.',
                          style: TextStyle(
                            color: hud.frozen,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => controller.toggleFreezeToday(),
                        child: const Text('END'),
                      ),
                    ],
                  ),
                ),
              ],

              // Failed Quest Alert Banner
              if (failedQuests.isNotEmpty) ...[
                const SizedBox(height: 12),
                SystemFrame(
                  isAlert: true,
                  onTap: widget.onNavigateToQuests,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: hud.danger,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '[ ! ] ${failedQuests.length} QUEST${failedQuests.length == 1 ? '' : 'S'} FAILED',
                              semanticsLabel:
                                  'Alert: ${failedQuests.length} quest${failedQuests.length == 1 ? '' : 's'} failed',
                              style: TextStyle(
                                color: hud.dangerText,
                                fontWeight: FontWeight.w900,
                                fontSize: 12.5,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap to open Quests and accept a Penalty Quest to restore standing.',
                              style: TextStyle(
                                color: hud.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: hud.danger),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              const SystemSectionHeader(title: 'Stat Balance Radar'),
              const SizedBox(height: 10),
              SystemFrame(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: StatRadarChart(
                  stats: activeStats,
                  progressionEngine: controller.progressionEngine,
                ),
              ),

              const SizedBox(height: 18),
              SystemSectionHeader(
                title: 'Custom Stats (${activeStats.length})',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (activeStats.length > 1)
                      IconButton(
                        key: const Key('toggle_reorder_stats_btn'),
                        tooltip: isReordering
                            ? 'Done reordering stats'
                            : 'Reorder stats',
                        onPressed: () => setState(() {
                          _isReordering = !_isReordering;
                        }),
                        icon: Icon(
                          isReordering
                              ? Icons.check_rounded
                              : Icons.swap_vert_rounded,
                          size: 20,
                          color: isReordering ? hud.optimal : hud.textSecondary,
                        ),
                      ),
                    TextButton.icon(
                      onPressed: () =>
                          StatEditorSheet.show(context, controller: controller),
                      icon: Icon(Icons.add, size: 16, color: hud.primary),
                      label: Text(
                        'ADD',
                        style: TextStyle(
                          color: hud.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              if (activeStats.isEmpty)
                SystemFrame(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        color: hud.primary,
                        size: 32,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No custom stats yet',
                        style: TextStyle(
                          color: hud.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Create any real-life stat you want to level up — Coding, Strength, Chess, Guitar, Finance, anything.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: hud.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => StatEditorSheet.show(
                          context,
                          controller: controller,
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('CREATE FIRST STAT'),
                      ),
                    ],
                  ),
                )
              else if (isReordering)
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: activeStats.length,
                  onReorder: (oldIndex, newIndex) {
                    controller.reorderActiveStats(oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final stat = activeStats[index];
                    final color = Color(stat.colorHex);
                    final lp = controller.progressionEngine
                        .statLevelProgress(stat.totalXp);
                    return Padding(
                      key: ValueKey('reorder_stat_${stat.id}'),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SystemFrame(
                        accentColor: color,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: color,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              StatVisualCatalog.iconFor(stat.iconKey),
                              color: color,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${stat.name} (${stat.code.toUpperCase()})',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hud.textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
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
                    );
                  },
                )
              else
                ...activeStats.map(
                  (stat) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _StatCard(
                      stat: stat,
                      controller: controller,
                    ),
                  ),
                ),

              if (archivedStats.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: hud.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: hud.borderMuted),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      key: const Key('archived_stats_tile'),
                      tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      title: Text(
                        'Archived Stats (${archivedStats.length})',
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        'XP still counts toward Overall Player Level',
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      children: archivedStats.map((stat) {
                        final color = Color(stat.colorHex);
                        final lp = controller.progressionEngine
                            .statLevelProgress(stat.totalXp);
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Icon(
                                StatVisualCatalog.iconFor(stat.iconKey),
                                color: color,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${stat.name} · LV.${lp.level}',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: hud.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                key: Key('restore_stat_${stat.id}'),
                                onPressed: () =>
                                    controller.toggleArchiveStat(stat),
                                child: const Text('RESTORE'),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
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

class _HudMetricTile extends StatelessWidget {
  const _HudMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: hud.canvas.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: hud.borderMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: hud.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.stat,
    required this.controller,
  });

  final CustomStat stat;
  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final color = Color(stat.colorHex);
    final lp = controller.progressionEngine.statLevelProgress(stat.totalXp);

    return SystemFrame(
      accentColor: color,
      onTap: () => StatEditorSheet.show(
        context,
        controller: controller,
        existingStat: stat,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color.withValues(alpha: 0.6)),
                ),
                child: Icon(
                  StatVisualCatalog.iconFor(stat.iconKey),
                  color: color,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          stat.code.toUpperCase(),
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            stat.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: hud.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (stat.description.isNotEmpty)
                      Text(
                        stat.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'LV.${lp.level}',
                    style: TextStyle(
                      color: color,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '${lp.currentLevelXp}/${lp.xpForNextLevel} XP',
                    style: TextStyle(
                      color: hud.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          NeonProgressBar(
            value: lp.progress,
            color: color,
            height: 6,
          ),
        ],
      ),
    );
  }
}
