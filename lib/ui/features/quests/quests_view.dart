import 'package:flutter/material.dart';

import '../../../domain/models/boss_goal.dart';
import '../../../domain/models/consistency_report.dart';
import '../../../domain/models/date_utils.dart';
import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/hud_badges.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';
import 'boss_editor_sheet.dart';
import 'penalty_quest_dialog.dart';
import 'quest_editor_sheet.dart';
import 'quest_timer_sheet.dart';

enum _QuestTab { recurring, dungeons }

enum _QuestFilter { today, all, failed }

class QuestsView extends StatefulWidget {
  const QuestsView({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  @override
  State<QuestsView> createState() => _QuestsViewState();
}

class _QuestsViewState extends State<QuestsView> {
  _QuestTab _tab = _QuestTab.recurring;
  _QuestFilter _filter = _QuestFilter.today;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final quests = widget.controller.activeQuests;
        final failedCount = quests
            .where(
              (q) =>
                  widget.controller.reportForQuest(q.id)?.status ==
                  ConsistencyStatus.failed,
            )
            .length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('QUESTS'),
            actions: [
              IconButton(
                key: const Key('create_quest_or_boss_btn'),
                tooltip: _tab == _QuestTab.recurring
                    ? 'New Recurring Quest'
                    : 'New Dungeon / Boss Goal',
                onPressed: () {
                  if (_tab == _QuestTab.recurring) {
                    QuestEditorSheet.show(
                      context,
                      controller: widget.controller,
                    );
                  } else {
                    BossEditorSheet.show(
                      context,
                      controller: widget.controller,
                    );
                  }
                },
                icon: Icon(Icons.add_box_outlined, color: hud.primary),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_QuestTab>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _QuestTab.recurring,
                        label: Text(
                          'DAILY QUESTS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: Icon(Icons.repeat_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: _QuestTab.dungeons,
                        label: Text(
                          'DUNGEONS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: Icon(Icons.castle_outlined, size: 17),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (set) =>
                        setState(() => _tab = set.first),
                  ),
                ),
              ),
              if (_tab == _QuestTab.recurring)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Today'),
                            selected: _filter == _QuestFilter.today,
                            onSelected: (_) =>
                                setState(() => _filter = _QuestFilter.today),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text('All (${quests.length})'),
                            selected: _filter == _QuestFilter.all,
                            onSelected: (_) =>
                                setState(() => _filter = _QuestFilter.all),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(
                              'Failed ($failedCount)',
                              style: TextStyle(
                                color: failedCount > 0 ? hud.danger : null,
                                fontWeight:
                                    failedCount > 0 ? FontWeight.w800 : null,
                              ),
                            ),
                            selected: _filter == _QuestFilter.failed,
                            onSelected: (_) =>
                                setState(() => _filter = _QuestFilter.failed),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _tab == _QuestTab.recurring
                    ? _buildRecurringList(context, quests)
                    : _buildDungeonsList(context, widget.controller.bosses),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('quests_fab'),
            backgroundColor: hud.primary,
            foregroundColor: hud.canvas,
            onPressed: () {
              if (_tab == _QuestTab.recurring) {
                QuestEditorSheet.show(context, controller: widget.controller);
              } else {
                BossEditorSheet.show(context, controller: widget.controller);
              }
            },
            icon: const Icon(Icons.add),
            label: Text(
              _tab == _QuestTab.recurring ? 'NEW QUEST' : 'NEW DUNGEON',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecurringList(BuildContext context, List<Quest> allQuests) {
    final hud = context.hud;
    final filtered = allQuests.where((q) {
      final report = widget.controller.reportForQuest(q.id);
      switch (_filter) {
        case _QuestFilter.today:
          return (report?.isScheduledToday ?? true) ||
              (report?.status == ConsistencyStatus.failed);
        case _QuestFilter.all:
          return true;
        case _QuestFilter.failed:
          return report?.status == ConsistencyStatus.failed;
      }
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SystemFrame(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _filter == _QuestFilter.failed
                      ? Icons.verified_rounded
                      : Icons.assignment_outlined,
                  color: _filter == _QuestFilter.failed
                      ? hud.optimal
                      : hud.primary,
                  size: 34,
                ),
                const SizedBox(height: 10),
                Text(
                  _filter == _QuestFilter.failed
                      ? 'Zero Failed Quests'
                      : 'No quests in this view',
                  style: TextStyle(
                    color: hud.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _filter == _QuestFilter.failed
                      ? 'Your rolling consistency is holding strong.'
                      : 'Create custom daily, weekday, or X-per-week quests linked to your stats.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: hud.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 112),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final quest = filtered[index];
        final report = widget.controller.reportForQuest(quest.id)!;
        final todayLog = widget.controller.todayLogForQuest(quest.id);
        return _QuestCard(
          quest: quest,
          report: report,
          todayLog: todayLog,
          controller: widget.controller,
        );
      },
    );
  }

  Widget _buildDungeonsList(BuildContext context, List<BossGoal> bosses) {
    final hud = context.hud;
    if (bosses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SystemFrame(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.castle_outlined, color: hud.primary, size: 34),
                const SizedBox(height: 10),
                Text(
                  'No Dungeon / Boss Goals yet',
                  style: TextStyle(
                    color: hud.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Create big one-time milestones with dungeon floor steps and large Direct Stat XP bounties.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: hud.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 112),
      itemCount: bosses.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _BossGoalCard(
          boss: bosses[index],
          controller: widget.controller,
        );
      },
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({
    required this.quest,
    required this.report,
    required this.todayLog,
    required this.controller,
  });

  final Quest quest;
  final QuestConsistencyReport report;
  final QuestLog? todayLog;
  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final isFailed = report.status == ConsistencyStatus.failed;
    final isDoneToday = todayLog?.isCompleted ?? false;
    final progressValue = todayLog?.progressValue ?? 0;
    final statusColor = ConsistencyStatusPill.colorFor(report, hud);

    return SystemFrame(
      isAlert: isFailed,
      accentColor: isDoneToday && !isFailed ? hud.optimal : statusColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConsistencyStatusPill(report: report),
                        Text(
                          report.bufferSummary,
                          style: TextStyle(
                            color: isFailed
                                ? hud.dangerText
                                : hud.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      quest.title,
                      style: TextStyle(
                        color: hud.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        decoration:
                            isDoneToday ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (quest.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        quest.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hud.textSecondary, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 19, color: hud.textSecondary),
                tooltip: 'Edit quest',
                onPressed: () => QuestEditorSheet.show(
                  context,
                  controller: controller,
                  existingQuest: quest,
                ),
              ),
            ],
          ),

          // Multi-stat XP reward chips
          if (quest.statRewards.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: quest.statRewards.map((reward) {
                final stat = controller.statById(reward.statId);
                if (stat == null) return const SizedBox.shrink();
                final color = Color(stat.colorHex);
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: color.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    '${stat.code} +${reward.xpAmount} XP',
                    style: TextStyle(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 10),
          // Rolling Window Bar with Threshold Marker
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${report.windowDays}D ROLLING: ${report.completedCount}/${report.scheduledCount}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'THRESHOLD: ${report.thresholdPercent}%',
                style: TextStyle(
                  color: hud.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          NeonProgressBar(
            value: report.score,
            color: statusColor,
            height: 6,
            thresholdMarker: report.threshold,
          ),

          const SizedBox(height: 12),
          // Mode-specific interaction controls
          _buildActionRow(context, isDoneToday, progressValue),

          // Penalty Quest CTA when FAILED
          if (isFailed) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: Key('penalty_btn_${quest.id}'),
                style: FilledButton.styleFrom(
                  backgroundColor: hud.dangerSolid,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => PenaltyQuestDialog.show(
                  context,
                  controller: controller,
                  quest: quest,
                  report: report,
                ),
                icon: const Icon(Icons.warning_amber_rounded, size: 18),
                label: const Text(
                  '[ ACCEPT PENALTY QUEST ]',
                  semanticsLabel: 'Accept Penalty Quest',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionRow(
    BuildContext context,
    bool isDoneToday,
    int progressValue,
  ) {
    final hud = context.hud;

    switch (quest.trackingType) {
      case QuestTrackingType.check:
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: Key('check_quest_${quest.id}'),
            style: FilledButton.styleFrom(
              backgroundColor:
                  isDoneToday ? hud.optimal.withValues(alpha: 0.18) : hud.primary,
              foregroundColor: isDoneToday ? hud.optimal : hud.canvas,
              side: isDoneToday ? BorderSide(color: hud.optimal) : null,
            ),
            onPressed: () => controller.toggleCheckQuest(quest),
            icon: Icon(
              isDoneToday
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
            ),
            label: Text(isDoneToday ? 'COMPLETED TODAY' : 'COMPLETE QUEST'),
          ),
        );

      case QuestTrackingType.counter:
        final unit = quest.unitLabel.isNotEmpty ? ' ${quest.unitLabel}' : '';
        final stepBig = quest.targetValue >= 20 ? 10 : 5;
        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'TODAY: $progressValue / ${quest.targetValue}$unit',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDoneToday ? hud.optimal : hud.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${((progressValue / quest.targetValue) * 100).clamp(0, 100).round()}%',
                  style: TextStyle(
                    color: isDoneToday ? hud.optimal : hud.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            NeonProgressBar(
              value: progressValue / quest.targetValue,
              color: isDoneToday ? hud.optimal : hud.primary,
              height: 6,
              semanticLabel: '${quest.title} progress today',
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Semantics(
                  label: 'Decrease ${quest.title} by 1',
                  child: OutlinedButton(
                    onPressed: progressValue > 0
                        ? () => controller.incrementQuestProgress(quest, -1)
                        : null,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('-1'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    label: 'Increase ${quest.title} by 1',
                    child: OutlinedButton(
                      key: Key('counter_inc1_${quest.id}'),
                      onPressed: () =>
                          controller.incrementQuestProgress(quest, 1),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('+1'),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    label: 'Increase ${quest.title} by $stepBig',
                    child: OutlinedButton(
                      onPressed: () =>
                          controller.incrementQuestProgress(quest, stepBig),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text('+$stepBig'),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Semantics(
                  label: isDoneToday
                      ? 'Reset ${quest.title} progress'
                      : 'Complete ${quest.title} target',
                  child: FilledButton(
                    key: Key('counter_complete_${quest.id}'),
                    onPressed: () => controller.updateQuestProgress(
                      quest,
                      isDoneToday ? 0 : quest.targetValue,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDoneToday ? hud.optimal : hud.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(isDoneToday ? 'DONE' : 'MAX'),
                  ),
                ),
              ],
            ),
          ],
        );

      case QuestTrackingType.timer:
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TODAY: $progressValue / ${quest.targetValue} min',
                    style: TextStyle(
                      color: isDoneToday ? hud.optimal : hud.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  NeonProgressBar(
                    value: progressValue / quest.targetValue,
                    color: isDoneToday ? hud.optimal : hud.primary,
                    height: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              key: Key('timer_quest_${quest.id}'),
              style: FilledButton.styleFrom(
                backgroundColor: isDoneToday ? hud.optimal : hud.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: () => QuestTimerSheet.show(
                context,
                controller: controller,
                quest: quest,
              ),
              icon: const Icon(Icons.timer_rounded, size: 18),
              label: Text(isDoneToday ? 'LOGGED' : 'TIMER'),
            ),
          ],
        );
    }
  }
}

class _BossGoalCard extends StatelessWidget {
  const _BossGoalCard({
    required this.boss,
    required this.controller,
  });

  final BossGoal boss;
  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final rankColor = Color(boss.rank.colorHex);

    return SystemFrame(
      accentColor: boss.isCompleted ? hud.optimal : rankColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RankEmblemBadge(
                label: boss.isCompleted ? 'CLEARED' : boss.rank.label,
                color: boss.isCompleted
                    ? hud.optimal
                    : (boss.rank == BossRank.s ? hud.dangerText : rankColor),
                compact: true,
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  '+${boss.totalXp} XP',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hud.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit dungeon goal',
                icon: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: hud.textSecondary,
                ),
                onPressed: () => BossEditorSheet.show(
                  context,
                  controller: controller,
                  existingBoss: boss,
                ),
              ),
            ],
          ),
          if (boss.deadlineAt != null) ...[
            const SizedBox(height: 2),
            Text(
              'DUE ${SystemDateUtils.toDateKey(boss.deadlineAt!)}',
              style: TextStyle(
                color: hud.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            boss.title,
            style: TextStyle(
              color: hud.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (boss.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              boss.description,
              style: TextStyle(color: hud.textSecondary, fontSize: 12.5),
            ),
          ],
          if (boss.steps.isNotEmpty) ...[
            const SizedBox(height: 10),
            NeonProgressBar(
              value: boss.stepProgress,
              color: boss.isCompleted ? hud.optimal : rankColor,
              height: 6,
            ),
            const SizedBox(height: 8),
            ...boss.steps.map(
              (step) => Semantics(
                checked: step.isCompleted,
                label: step.title,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: boss.isCompleted
                      ? null
                      : () => controller.toggleBossStep(boss, step.id),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: Icon(
                              step.isCompleted
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              size: 20,
                              color: step.isCompleted
                                  ? hud.optimal
                                  : hud.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              step.title,
                              style: TextStyle(
                                color: step.isCompleted
                                    ? hud.textSecondary
                                    : hud.textPrimary,
                                fontSize: 13.5,
                                decoration: step.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (!boss.isCompleted) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: Key('clear_boss_${boss.id}'),
                style: FilledButton.styleFrom(
                  backgroundColor: rankColor,
                  foregroundColor: hud.canvas,
                ),
                onPressed: () => controller.clearBossGoal(boss),
                icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                label: const Text('CLEAR DUNGEON & CLAIM XP'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
