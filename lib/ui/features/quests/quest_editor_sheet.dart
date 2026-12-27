import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/date_utils.dart';
import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class QuestEditorSheet extends StatefulWidget {
  const QuestEditorSheet({
    super.key,
    required this.controller,
    this.existingQuest,
  });

  final SystemController controller;
  final Quest? existingQuest;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    Quest? existingQuest,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuestEditorSheet(
        controller: controller,
        existingQuest: existingQuest,
      ),
    );
  }

  @override
  State<QuestEditorSheet> createState() => _QuestEditorSheetState();
}

class _QuestEditorSheetState extends State<QuestEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _targetController;
  late final TextEditingController _unitController;
  late final TextEditingController _penaltyController;

  late QuestTrackingType _trackingType;
  late QuestScheduleType _scheduleType;
  late int _weekdaysMask;
  late int _weeklyTarget;
  late int _windowDays;
  late double _minThreshold;
  late int _graceDays;
  late int _penaltyXp;
  int? _reminderMinutes;
  late Map<String, int> _selectedStatXp;
  String? _scheduleError;
  bool _submitting = false;

  static const List<_QuestPreset> _presets = [
    _QuestPreset(
      label: 'Deep Work 45m',
      title: 'Deep Work Session',
      trackingType: QuestTrackingType.timer,
      targetValue: 45,
      unitLabel: 'min',
    ),
    _QuestPreset(
      label: '50 Push-Ups',
      title: '50 Push-Ups',
      trackingType: QuestTrackingType.counter,
      targetValue: 50,
      unitLabel: 'reps',
    ),
    _QuestPreset(
      label: 'Read 15 Pages',
      title: 'Read 15 Pages',
      trackingType: QuestTrackingType.counter,
      targetValue: 15,
      unitLabel: 'pages',
    ),
    _QuestPreset(
      label: 'Walk 30m',
      title: '30-Minute Walk',
      trackingType: QuestTrackingType.timer,
      targetValue: 30,
      unitLabel: 'min',
    ),
    _QuestPreset(
      label: 'Hydrate',
      title: 'Hit Daily Hydration Goal',
      trackingType: QuestTrackingType.check,
      targetValue: 1,
      unitLabel: '',
    ),
  ];

  bool get _hasCustomConsistencyRules {
    final q = widget.existingQuest;
    if (q == null) return false;
    final profile = widget.controller.profile;
    return q.windowDays != profile.defaultWindowDays ||
        (q.minThreshold - profile.defaultThreshold).abs() > 0.005 ||
        q.graceDays != profile.defaultGraceDays ||
        q.penaltyTitle.trim().isNotEmpty;
  }

  void _applyPreset(_QuestPreset preset) {
    setState(() {
      _titleController.text = preset.title;
      _trackingType = preset.trackingType;
      _targetController.text = preset.targetValue.toString();
      _unitController.text = preset.unitLabel;
    });
  }

  Future<void> _toggleArchive() async {
    final q = widget.existingQuest;
    if (q == null || _submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.controller.toggleArchiveQuest(q);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final q = widget.existingQuest;
    final profile = widget.controller.profile;

    _titleController = TextEditingController(text: q?.title ?? '');
    _descController = TextEditingController(text: q?.description ?? '');
    _trackingType = q?.trackingType ?? QuestTrackingType.check;
    _targetController = TextEditingController(
      text: (q?.targetValue ?? 1).toString(),
    );
    _unitController = TextEditingController(text: q?.unitLabel ?? '');
    _penaltyController = TextEditingController(text: q?.penaltyTitle ?? '');
    _scheduleType = q?.scheduleType ?? QuestScheduleType.daily;
    _weekdaysMask = q?.weekdaysMask ?? SystemDateUtils.allWeekdaysMask;
    _weeklyTarget = (q?.weeklyTarget ?? 5).clamp(1, 7);
    _windowDays = (q?.windowDays ?? profile.defaultWindowDays).clamp(7, 60);
    _minThreshold =
        (q?.minThreshold ?? profile.defaultThreshold).clamp(0.40, 0.95);
    _graceDays = (q?.graceDays ?? profile.defaultGraceDays).clamp(0, 10);
    _penaltyXp = (q?.penaltyXp ?? 30).clamp(0, 500);
    _reminderMinutes = q?.reminderMinutes;

    _selectedStatXp = {
      if (q != null)
        for (final r in q.statRewards) r.statId: r.xpAmount,
    };
    // Only auto-attach default stat when creating a brand-new quest.
    if (q == null &&
        _selectedStatXp.isEmpty &&
        widget.controller.activeStats.isNotEmpty) {
      _selectedStatXp[widget.controller.activeStats.first.id] = 30;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _targetController.dispose();
    _unitController.dispose();
    _penaltyController.dispose();
    super.dispose();
  }

  Future<void> _pickReminderTime() async {
    final initial = _reminderMinutes != null
        ? TimeOfDay(
            hour: _reminderMinutes! ~/ 60,
            minute: _reminderMinutes! % 60,
          )
        : const TimeOfDay(hour: 19, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (!mounted || picked == null) return;
    setState(() => _reminderMinutes = picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    if (_submitting) return;
    final formValid = _formKey.currentState!.validate();
    if (_scheduleType == QuestScheduleType.weekdays && _weekdaysMask == 0) {
      setState(() => _scheduleError = 'Select at least one weekday.');
      return;
    }
    setState(() => _scheduleError = null);
    if (!formValid) return;

    setState(() => _submitting = true);
    try {
      final parsedTarget = _trackingType == QuestTrackingType.check
          ? 1
          : (int.tryParse(_targetController.text.trim()) ?? 1).clamp(1, 100000);
      final unit = _trackingType == QuestTrackingType.timer
          ? 'min'
          : _unitController.text.trim();

      final rewards = _selectedStatXp.entries
          .where((e) => e.value > 0)
          .map((e) => QuestStatReward(statId: e.key, xpAmount: e.value))
          .toList();

      await widget.controller.saveQuest(
        existingId: widget.existingQuest?.id,
        title: _titleController.text,
        description: _descController.text,
        trackingType: _trackingType,
        targetValue: parsedTarget,
        unitLabel: unit,
        scheduleType: _scheduleType,
        weekdaysMask: _weekdaysMask,
        weeklyTarget: _weeklyTarget,
        windowDays: _windowDays,
        minThreshold: _minThreshold,
        graceDays: _graceDays,
        penaltyTitle: _penaltyController.text,
        penaltyXp: _penaltyXp,
        statRewards: rewards,
        reminderMinutes: _reminderMinutes,
      );

      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _delete() async {
    final q = widget.existingQuest;
    if (q == null || _submitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DELETE QUEST?'),
        content: Text(
          'Delete "${q.title}"? Past XP earned in your stats is preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.hud.dangerSolid,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => _submitting = true);
      try {
        await widget.controller.deleteQuest(q.id);
        if (mounted) Navigator.of(context).pop();
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final stats = widget.controller.activeStats;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
          child: Form(
            key: _formKey,
            child: ListView(
              controller: scrollController,
              children: [
                SystemSectionHeader(
                  title: widget.existingQuest == null
                      ? 'Create Recurring Quest'
                      : 'Edit Quest',
                  trailing: widget.existingQuest != null
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: const Key('archive_quest_btn'),
                              tooltip: widget.existingQuest!.isArchived
                                  ? 'Restore quest'
                                  : 'Archive / Pause quest',
                              icon: Icon(
                                widget.existingQuest!.isArchived
                                    ? Icons.unarchive_outlined
                                    : Icons.archive_outlined,
                                color: hud.secondary,
                              ),
                              onPressed: _submitting ? null : _toggleArchive,
                            ),
                            IconButton(
                              tooltip: 'Delete quest',
                              icon: Icon(
                                Icons.delete_outline,
                                color: hud.dangerText,
                              ),
                              onPressed: _submitting ? null : _delete,
                            ),
                          ],
                        )
                      : null,
                ),
                if (widget.existingQuest == null) ...[
                  const SizedBox(height: 12),
                  const _SubLabel('QUICK PRESETS'),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _presets.map((preset) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            key: Key('quest_preset_${preset.label}'),
                            label: Text(
                              preset.label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: _submitting
                                ? null
                                : () => _applyPreset(preset),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('quest_title_input'),
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Quest Name',
                    hintText: 'e.g., 100 Push-Ups, 60m Coding, Read 20 Pages',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Notes / Details (optional)',
                  ),
                ),

                const SizedBox(height: 18),
                const _SubLabel('TRACKING MODE'),
                const SizedBox(height: 8),
                SegmentedButton<QuestTrackingType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: QuestTrackingType.check,
                      label: Text('Check', maxLines: 1, overflow: TextOverflow.ellipsis),
                      icon: Icon(Icons.check_circle_outline, size: 16),
                    ),
                    ButtonSegment(
                      value: QuestTrackingType.counter,
                      label: Text('Count', maxLines: 1, overflow: TextOverflow.ellipsis),
                      icon: Icon(Icons.pin_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: QuestTrackingType.timer,
                      label: Text('Timer', maxLines: 1, overflow: TextOverflow.ellipsis),
                      icon: Icon(Icons.timer_outlined, size: 16),
                    ),
                  ],
                  selected: {_trackingType},
                  onSelectionChanged: (set) {
                    setState(() {
                      _trackingType = set.first;
                      if (_trackingType == QuestTrackingType.counter &&
                          (_targetController.text == '1' ||
                              _targetController.text.isEmpty)) {
                        _targetController.text = '50';
                        if (_unitController.text.isEmpty) {
                          _unitController.text = 'reps';
                        }
                      } else if (_trackingType == QuestTrackingType.timer &&
                          (_targetController.text == '1' ||
                              _targetController.text.isEmpty)) {
                        _targetController.text = '30';
                        _unitController.text = 'min';
                      }
                    });
                  },
                ),
                if (_trackingType != QuestTrackingType.check) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _targetController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: _trackingType == QuestTrackingType.timer
                                ? 'Target Minutes'
                                : 'Target Amount',
                          ),
                          validator: (v) {
                            final n = int.tryParse((v ?? '').trim());
                            if (n == null || n < 1) return 'Enter >= 1';
                            return null;
                          },
                        ),
                      ),
                      if (_trackingType == QuestTrackingType.counter) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _unitController,
                            decoration: const InputDecoration(
                              labelText: 'Unit',
                              hintText: 'reps, pages, km',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],

                const SizedBox(height: 18),
                const _SubLabel('SCHEDULE'),
                const SizedBox(height: 8),
                SegmentedButton<QuestScheduleType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: QuestScheduleType.daily,
                      label: Text('Daily', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    ButtonSegment(
                      value: QuestScheduleType.weekdays,
                      label: Text('Days', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    ButtonSegment(
                      value: QuestScheduleType.weeklyTarget,
                      label: Text('X/Wk', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  selected: {_scheduleType},
                  onSelectionChanged: (set) => setState(() {
                    _scheduleType = set.first;
                    _scheduleError = null;
                  }),
                ),
                if (_scheduleType == QuestScheduleType.weekdays) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(7, (idx) {
                      final day = idx + 1;
                      final bit = SystemDateUtils.weekdayBit(day);
                      final active = (_weekdaysMask & bit) != 0;
                      return FilterChip(
                        label: Text(SystemDateUtils.weekdayShortLabel(day)),
                        selected: active,
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              _weekdaysMask |= bit;
                            } else {
                              _weekdaysMask &= ~bit;
                            }
                            if (_weekdaysMask != 0) _scheduleError = null;
                          });
                        },
                      );
                    }),
                  ),
                  if (_scheduleError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _scheduleError!,
                      style: TextStyle(
                        color: hud.dangerText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
                if (_scheduleType == QuestScheduleType.weeklyTarget) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Target Completions / Week',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: hud.textSecondary, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_weeklyTarget days / week',
                        style: TextStyle(
                          color: hud.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    label: 'Target completions per week',
                    child: Slider(
                      value: _weeklyTarget.toDouble(),
                      min: 1,
                      max: 7,
                      divisions: 6,
                      label: '$_weeklyTarget days/week',
                      semanticFormatterCallback: (v) =>
                          '${v.round()} days per week',
                      onChanged: (v) => setState(() => _weeklyTarget = v.round()),
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                const _SubLabel('LINKED STATS & DIRECT XP (MULTI-STAT SUPPORTED)'),
                const SizedBox(height: 8),
                if (stats.isEmpty)
                  Text(
                    'Create custom stats in the Status tab to award Direct Stat XP.',
                    style: TextStyle(color: hud.textSecondary, fontSize: 12.5),
                  )
                else
                  ...stats.map((stat) {
                    final selected = _selectedStatXp.containsKey(stat.id);
                    final xp = _selectedStatXp[stat.id] ?? 30;
                    final color = Color(stat.colorHex);
                    void toggleStat() {
                      setState(() {
                        if (selected) {
                          _selectedStatXp.remove(stat.id);
                        } else {
                          _selectedStatXp[stat.id] = 30;
                        }
                      });
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? hud.canvas.withValues(alpha: 0.65)
                              : hud.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected ? color : hud.borderInteractive,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: toggleStat,
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: selected,
                                      activeColor: color,
                                      onChanged: (_) => toggleStat(),
                                    ),
                                    Icon(
                                      StatVisualCatalog.iconFor(stat.iconKey),
                                      color: color,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${stat.name} (${stat.code})',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: hud.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (selected) ...[
                              IconButton(
                                tooltip: 'Decrease ${stat.name} XP by 5',
                                icon: const Icon(
                                  Icons.remove_circle_outline,
                                  size: 20,
                                ),
                                onPressed: xp > 5
                                    ? () => setState(
                                          () => _selectedStatXp[stat.id] =
                                              xp - 5,
                                        )
                                    : null,
                              ),
                              Text(
                                '+$xp',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Increase ${stat.name} XP by 5',
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                  () => _selectedStatXp[stat.id] = xp + 5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: hud.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: hud.borderInteractive),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      key: const Key('consistency_rules_tile'),
                      initiallyExpanded: _hasCustomConsistencyRules,
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      iconColor: hud.primary,
                      collapsedIconColor: hud.textSecondary,
                      title: Text(
                        'Consistency & Penalty Rules',
                        style: TextStyle(
                          color: hud.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        '${_windowDays}d window · ${(_minThreshold * 100).round()}% min · ${_graceDays}d grace',
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Rolling Window',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hud.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$_windowDays days',
                              style: TextStyle(
                                color: hud.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Rolling window days',
                          child: Slider(
                            value: _windowDays.toDouble(),
                            min: 7,
                            max: 60,
                            divisions: 53,
                            label: '$_windowDays days',
                            semanticFormatterCallback: (v) =>
                                '${v.round()} days',
                            onChanged: (v) =>
                                setState(() => _windowDays = v.round()),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Failure Threshold (Below = FAILED)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hud.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${(_minThreshold * 100).round()}%',
                              style: TextStyle(
                                color: hud.dangerText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Failure threshold percentage',
                          child: Slider(
                            value: _minThreshold,
                            min: 0.40,
                            max: 0.95,
                            divisions: 11,
                            label: '${(_minThreshold * 100).round()}%',
                            semanticFormatterCallback: (v) =>
                                '${(v * 100).round()}%',
                            onChanged: (v) =>
                                setState(() => _minThreshold = v),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Ramp-Up Grace Days',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hud.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$_graceDays days',
                              style: TextStyle(
                                color: hud.secondary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Ramp-up grace days',
                          child: Slider(
                            value: _graceDays.toDouble(),
                            min: 0,
                            max: 10,
                            divisions: 10,
                            label: '$_graceDays days',
                            semanticFormatterCallback: (v) =>
                                '${v.round()} days',
                            onChanged: (v) =>
                                setState(() => _graceDays = v.round()),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _penaltyController,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Custom Penalty Challenge (optional)',
                            hintText:
                                'Leave blank for automatic recovery task',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.notifications_outlined, color: hud.primary),
                  title: const Text('Per-Quest Reminder'),
                  subtitle: Text(
                    _reminderMinutes == null
                        ? 'None (uses global daily briefing)'
                        : TimeOfDay(
                            hour: _reminderMinutes! ~/ 60,
                            minute: _reminderMinutes! % 60,
                          ).format(context),
                  ),
                  trailing: _reminderMinutes != null
                      ? IconButton(
                          tooltip: 'Clear quest reminder',
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => _reminderMinutes = null),
                        )
                      : TextButton(
                          onPressed: _pickReminderTime,
                          child: const Text('SET'),
                        ),
                  onTap: _pickReminderTime,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('save_quest_btn'),
                    onPressed: _submitting ? null : _save,
                    child: Text(
                      widget.existingQuest == null
                          ? 'DEPLOY QUEST'
                          : 'UPDATE QUEST',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SubLabel extends StatelessWidget {
  const _SubLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.hud.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
      ),
    );
  }
}

class _QuestPreset {
  const _QuestPreset({
    required this.label,
    required this.title,
    required this.trackingType,
    required this.targetValue,
    required this.unitLabel,
  });

  final String label;
  final String title;
  final QuestTrackingType trackingType;
  final int targetValue;
  final String unitLabel;
}
