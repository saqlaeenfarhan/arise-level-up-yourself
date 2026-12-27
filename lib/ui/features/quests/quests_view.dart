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

enum _QuestFilter { today, all, failed, archived }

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
  bool _isYesterdayMode = false;
  bool _isReordering = false;

  String get _activeDateKey => _isYesterdayMode
      ? widget.controller.yesterdayKey
      : widget.controller.todayKey;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final quests = widget.controller.activeQuests;
        final archivedQuests = widget.controller.archivedQuests;
        final failedCount = quests
            .where(
              (q) =>
                  widget.controller.reportForQuest(q.id)?.status ==
                  ConsistencyStatus.failed,
            )
            .length;
        final canReorder = _tab == _QuestTab.recurring &&
            _filter == _QuestFilter.all &&
            quests.length > 1;
        final isReordering = canReorder && _isReordering;
        final showDateSwitch = _tab == _QuestTab.recurring &&
            (_filter == _QuestFilter.today || _filter == _QuestFilter.all) &&
            !isReordering;

        return Scaffold(
          appBar: AppBar(
            title: const Text('QUESTS'),
            actions: [
              if (canReorder)
                IconButton(
                  key: const Key('toggle_reorder_quests_btn'),
                  tooltip:
                      isReordering ? 'Done reordering' : 'Reorder quests',
                  onPressed: () => setState(() {
                    _isReordering = !_isReordering;
                  }),
                  icon: Icon(
                    isReordering
                        ? Icons.check_rounded
                        : Icons.swap_vert_rounded,
                    color: isReordering ? hud.optimal : hud.primary,
                  ),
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
                    onSelectionChanged: (set) => setState(() {
                      _tab = set.first;
                      _isReordering = false;
                    }),
                  ),
                ),
              ),
              if (_tab == _QuestTab.recurring)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text(_isYesterdayMode ? 'Yesterday' : 'Today'),
                            selected: _filter == _QuestFilter.today,
                            onSelected: (_) => setState(() {
                              _filter = _QuestFilter.today;
                              _isReordering = false;
                            }),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text('All (${quests.length})'),
                            selected: _filter == _QuestFilter.all,
                            onSelected: (_) => setState(() {
                              _filter = _QuestFilter.all;
                            }),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(
                              'Failed ($failedCount)',
                              style: TextStyle(
                                color: failedCount > 0 ? hud.dangerText : null,
                                fontWeight:
                                    failedCount > 0 ? FontWeight.w800 : null,
                              ),
                            ),
                            selected: _filter == _QuestFilter.failed,
                            onSelected: (_) => setState(() {
                              _filter = _QuestFilter.failed;
                              _isReordering = false;
                            }),
                          ),
                          if (archivedQuests.isNotEmpty ||
                              _filter == _QuestFilter.archived) ...[
                            const SizedBox(width: 8),
                            ChoiceChip(
                              key: const Key('filter_archived_quests'),
                              label: Text('Archived (${archivedQuests.length})'),
                              selected: _filter == _QuestFilter.archived,
                              onSelected: (_) => setState(() {
                                _filter = _QuestFilter.archived;
                                _isReordering = false;
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (showDateSwitch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Text(
                            'LOG:',
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            key: const Key('date_mode_today'),
                            label: const Text('Today'),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            selected: !_isYesterdayMode,
                            onSelected: (_) =>
                                setState(() => _isYesterdayMode = false),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            key: const Key('date_mode_yesterday'),
                            label: const Text('Yesterday'),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            selected: _isYesterdayMode,
                            onSelected: (_) =>
                                setState(() => _isYesterdayMode = true),
                          ),
                          if (_isYesterdayMode) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Grace (${widget.controller.yesterdayKey})',
                              style: TextStyle(
                                color: hud.atRisk,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (isReordering)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SystemFrame(
                    accentColor: hud.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.drag_indicator_rounded,
                          color: hud.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Drag handles to reorder quests. Tap the check icon when done.',
                            style: TextStyle(
                              color: hud.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: _tab == _QuestTab.recurring
                    ? (_filter == _QuestFilter.archived
                        ? _buildArchivedList(context, archivedQuests)
                        : isReordering
                            ? _buildReorderableQuests(context, quests)
                            : _buildRecurringList(context, quests))
                    : _buildDungeonsList(context, widget.controller.bosses),
              ),
            ],
          ),
          floatingActionButton: isReordering
              ? null
              : FloatingActionButton.extended(
                  key: const Key('quests_fab'),
                  backgroundColor: hud.primary,
                  foregroundColor: hud.canvas,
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

  Widget _buildReorderableQuests(BuildContext context, List<Quest> quests) {
    final hud = context.hud;
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 36),
      buildDefaultDragHandles: false,
      itemCount: quests.length,
      onReorder: (oldIndex, newIndex) {
        widget.controller.reorderActiveQuests(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final quest = quests[index];
        return Padding(
          key: ValueKey('reorder_quest_${quest.id}'),
          padding: const EdgeInsets.only(bottom: 10),
          child: SystemFrame(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      color: hud.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        quest.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hud.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${quest.trackingType.name.toUpperCase()} · ${quest.scheduleType.name.toUpperCase()}',
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArchivedList(BuildContext context, List<Quest> archivedQuests) {
    final hud = context.hud;
    if (archivedQuests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SystemFrame(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.archive_outlined, color: hud.textSecondary, size: 34),
                const SizedBox(height: 10),
                Text(
                  'No Archived Quests',
                  style: TextStyle(
                    color: hud.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Archive any quest from its edit sheet to pause consistency tracking while keeping all past logs and XP.',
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
      itemCount: archivedQuests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final quest = archivedQuests[index];
        return SystemFrame(
          accentColor: hud.textSecondary,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quest.title,
                      style: TextStyle(
                        color: hud.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'PAUSED · History & XP preserved',
                      style: TextStyle(
                        color: hud.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: Key('restore_quest_${quest.id}'),
                onPressed: () => widget.controller.toggleArchiveQuest(quest),
                child: const Text('RESTORE'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecurringList(BuildContext context, List<Quest> allQuests) {
    final hud = context.hud;
    final yesterdayDate = SystemDateUtils.addDays(
      SystemDateUtils.dateOnly(widget.controller.now),
      -1,
    );
    final filtered = allQuests.where((q) {
      final report = widget.controller.reportForQuest(q.id);
      switch (_filter) {
        case _QuestFilter.today:
          if (_isYesterdayMode) {
            return q.isScheduledOnDate(yesterdayDate) ||
                (report?.status == ConsistencyStatus.failed);
          }
          return (report?.isScheduledToday ?? true) ||
              (report?.status == ConsistencyStatus.failed);
        case _QuestFilter.all:
          return true;
        case _QuestFilter.failed:
          return report?.status == ConsistencyStatus.failed;
        case _QuestFilter.archived:
          return false;
      }
    }).toList();

    final showDailyBonusBanner = _filter == _QuestFilter.today &&
        !_isYesterdayMode &&
        widget.controller.dailyBonusClaimedToday;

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

    final totalCount = filtered.length + (showDailyBonusBanner ? 1 : 0);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 112),
      itemCount: totalCount,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (showDailyBonusBanner && index == 0) {
          return SystemFrame(
            key: const Key('daily_clear_bonus_banner'),
            accentColor: hud.optimal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.verified_rounded, color: hud.optimal, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ALL DAILY QUESTS CLEARED · +${SystemController.dailyClearBonusXp} BONUS XP CLAIMED',
                    style: TextStyle(
                      color: hud.optimal,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final questIndex = showDailyBonusBanner ? index - 1 : index;
        final quest = filtered[questIndex];
        final report = widget.controller.reportForQuest(quest.id)!;
        final dateKey = _activeDateKey;
        final dateLog = widget.controller.logForQuestOnDate(quest.id, dateKey);
        return _QuestCard(
          quest: quest,
          report: report,
          dateLog: dateLog,
          dateKey: dateKey,
          isYesterday: _isYesterdayMode,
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
    required this.dateLog,
    required this.dateKey,
    required this.isYesterday,
    required this.controller,
  });

  final Quest quest;
  final QuestConsistencyReport report;
  final QuestLog? dateLog;
  final String dateKey;
  final bool isYesterday;
  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final isFailed = report.status == ConsistencyStatus.failed;
    final isDoneForDate = dateLog?.isCompleted ?? false;
    final progressValue = dateLog?.progressValue ?? 0;
    final statusColor = ConsistencyStatusPill.colorFor(report, hud);

    return SystemFrame(
      isAlert: isFailed,
      accentColor: isDoneForDate && !isFailed ? hud.optimal : statusColor,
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
                            isDoneForDate ? TextDecoration.lineThrough : null,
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
          _buildActionRow(context, isDoneForDate, progressValue),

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
    bool isDoneForDate,
    int progressValue,
  ) {
    final hud = context.hud;
    final dayLabel = isYesterday ? 'YESTERDAY' : 'TODAY';

    switch (quest.trackingType) {
      case QuestTrackingType.check:
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: Key('check_quest_${quest.id}'),
            style: FilledButton.styleFrom(
              backgroundColor: isDoneForDate
                  ? hud.optimal.withValues(alpha: 0.18)
                  : (isYesterday ? hud.atRisk : hud.primary),
              foregroundColor: isDoneForDate ? hud.optimal : hud.canvas,
              side: isDoneForDate ? BorderSide(color: hud.optimal) : null,
            ),
            onPressed: () =>
                controller.toggleCheckQuest(quest, dateKey: dateKey),
            icon: Icon(
              isDoneForDate
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
            ),
            label: Text(
              isDoneForDate
                  ? 'COMPLETED $dayLabel'
                  : (isYesterday ? 'LOG YESTERDAY' : 'COMPLETE QUEST'),
            ),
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
                    '$dayLabel: $progressValue / ${quest.targetValue}$unit',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDoneForDate ? hud.optimal : hud.textPrimary,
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
                    color: isDoneForDate ? hud.optimal : hud.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            NeonProgressBar(
              value: progressValue / quest.targetValue,
              color: isDoneForDate ? hud.optimal : hud.primary,
              height: 6,
              semanticLabel: '${quest.title} progress $dayLabel',
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Semantics(
                  label: 'Decrease ${quest.title} by 1',
                  child: OutlinedButton(
                    onPressed: progressValue > 0
                        ? () => controller.incrementQuestProgress(
                              quest,
                              -1,
                              dateKey: dateKey,
                            )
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
                      onPressed: () => controller.incrementQuestProgress(
                        quest,
                        1,
                        dateKey: dateKey,
                      ),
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
                      onPressed: () => controller.incrementQuestProgress(
                        quest,
                        stepBig,
                        dateKey: dateKey,
                      ),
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
                  label: isDoneForDate
                      ? 'Reset ${quest.title} progress'
                      : 'Complete ${quest.title} target',
                  child: FilledButton(
                    key: Key('counter_complete_${quest.id}'),
                    onPressed: () => controller.updateQuestProgress(
                      quest,
                      isDoneForDate ? 0 : quest.targetValue,
                      dateKey: dateKey,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDoneForDate ? hud.optimal : hud.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(isDoneForDate ? 'DONE' : 'MAX'),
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
                    '$dayLabel: $progressValue / ${quest.targetValue} min',
                    style: TextStyle(
                      color: isDoneForDate ? hud.optimal : hud.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  NeonProgressBar(
                    value: progressValue / quest.targetValue,
                    color: isDoneForDate ? hud.optimal : hud.primary,
                    height: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              key: Key('timer_quest_${quest.id}'),
              style: FilledButton.styleFrom(
                backgroundColor: isDoneForDate ? hud.optimal : hud.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: () => QuestTimerSheet.show(
                context,
                controller: controller,
                quest: quest,
                dateKey: isYesterday ? dateKey : null,
              ),
              icon: const Icon(Icons.timer_rounded, size: 18),
              label: Text(isDoneForDate ? 'LOGGED' : 'TIMER'),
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
