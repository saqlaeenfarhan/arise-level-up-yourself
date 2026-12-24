import 'package:flutter/material.dart';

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
    _weeklyTarget = q?.weeklyTarget ?? 5;
    _windowDays = q?.windowDays ?? profile.defaultWindowDays;
    _minThreshold = q?.minThreshold ?? profile.defaultThreshold;
    _graceDays = q?.graceDays ?? profile.defaultGraceDays;
    _penaltyXp = q?.penaltyXp ?? 30;
    _reminderMinutes = q?.reminderMinutes;

    _selectedStatXp = {
      if (q != null)
        for (final r in q.statRewards) r.statId: r.xpAmount,
    };
    if (_selectedStatXp.isEmpty && widget.controller.activeStats.isNotEmpty) {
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
    if (picked != null) {
      setState(() => _reminderMinutes = picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_scheduleType == QuestScheduleType.weekdays && _weekdaysMask == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one weekday.')),
      );
      return;
    }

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
  }

  Future<void> _delete() async {
    final q = widget.existingQuest;
    if (q == null) return;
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
            style: FilledButton.styleFrom(backgroundColor: context.hud.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.deleteQuest(q.id);
      if (mounted) Navigator.of(context).pop();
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
                      ? IconButton(
                          icon: Icon(Icons.delete_outline, color: hud.danger),
                          onPressed: _delete,
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('quest_title_input'),
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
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
                  decoration: const InputDecoration(
                    labelText: 'Notes / Details (optional)',
                  ),
                ),

                const SizedBox(height: 18),
                _SubLabel('TRACKING MODE'),
                const SizedBox(height: 8),
                SegmentedButton<QuestTrackingType>(
                  segments: const [
                    ButtonSegment(
                      value: QuestTrackingType.check,
                      label: Text('Check'),
                      icon: Icon(Icons.check_circle_outline, size: 16),
                    ),
                    ButtonSegment(
                      value: QuestTrackingType.counter,
                      label: Text('Counter'),
                      icon: Icon(Icons.pin_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: QuestTrackingType.timer,
                      label: Text('Timer'),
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
                _SubLabel('SCHEDULE'),
                const SizedBox(height: 8),
                SegmentedButton<QuestScheduleType>(
                  segments: const [
                    ButtonSegment(
                      value: QuestScheduleType.daily,
                      label: Text('Daily'),
                    ),
                    ButtonSegment(
                      value: QuestScheduleType.weekdays,
                      label: Text('Weekdays'),
                    ),
                    ButtonSegment(
                      value: QuestScheduleType.weeklyTarget,
                      label: Text('X / Week'),
                    ),
                  ],
                  selected: {_scheduleType},
                  onSelectionChanged: (set) =>
                      setState(() => _scheduleType = set.first),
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
                          });
                        },
                      );
                    }),
                  ),
                ],
                if (_scheduleType == QuestScheduleType.weeklyTarget) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Target Completions / Week',
                        style: TextStyle(color: hud.textSecondary, fontSize: 13),
                      ),
                      Text(
                        '$_weeklyTarget days / week',
                        style: TextStyle(
                          color: hud.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _weeklyTarget.toDouble(),
                    min: 1,
                    max: 7,
                    divisions: 6,
                    onChanged: (v) => setState(() => _weeklyTarget = v.round()),
                  ),
                ],

                const SizedBox(height: 18),
                _SubLabel('LINKED STATS & DIRECT XP (MULTI-STAT SUPPORTED)'),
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
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? color.withValues(alpha: 0.12)
                              : hud.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected ? color : hud.borderMuted,
                          ),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: selected,
                              activeColor: color,
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedStatXp[stat.id] = 30;
                                  } else {
                                    _selectedStatXp.remove(stat.id);
                                  }
                                });
                              },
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
                                style: TextStyle(
                                  color: hud.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (selected) ...[
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline,
                                    size: 18),
                                visualDensity: VisualDensity.compact,
                                onPressed: xp > 5
                                    ? () => setState(
                                        () => _selectedStatXp[stat.id] = xp - 5)
                                    : null,
                              ),
                              Text(
                                '+$xp XP',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.add_circle_outline, size: 18),
                                visualDensity: VisualDensity.compact,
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
                _SubLabel('ROLLING CONSISTENCY RULES'),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Rolling Window',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hud.textSecondary, fontSize: 13),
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
                Slider(
                  value: _windowDays.toDouble(),
                  min: 7,
                  max: 60,
                  divisions: 53,
                  onChanged: (v) => setState(() => _windowDays = v.round()),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Failure Threshold (Below = FAILED)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hud.textSecondary, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(_minThreshold * 100).round()}%',
                      style: TextStyle(
                        color: hud.danger,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _minThreshold,
                  min: 0.40,
                  max: 0.95,
                  divisions: 11,
                  onChanged: (v) => setState(() => _minThreshold = v),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Ramp-Up Grace Days',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hud.textSecondary, fontSize: 13),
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
                Slider(
                  value: _graceDays.toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  onChanged: (v) => setState(() => _graceDays = v.round()),
                ),

                const SizedBox(height: 14),
                _SubLabel('PENALTY / RECOVERY QUEST (OPTIONAL)'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _penaltyController,
                  decoration: const InputDecoration(
                    labelText: 'Custom Penalty Challenge',
                    hintText:
                        'Leave blank for automatic Solo Leveling recovery task',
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
                    onPressed: _save,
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
