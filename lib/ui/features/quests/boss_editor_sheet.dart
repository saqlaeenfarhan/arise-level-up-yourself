import 'package:flutter/material.dart';

import '../../../domain/models/boss_goal.dart';
import '../../../domain/models/date_utils.dart';
import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class BossEditorSheet extends StatefulWidget {
  const BossEditorSheet({
    super.key,
    required this.controller,
    this.existingBoss,
  });

  final SystemController controller;
  final BossGoal? existingBoss;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    BossGoal? existingBoss,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BossEditorSheet(
        controller: controller,
        existingBoss: existingBoss,
      ),
    );
  }

  @override
  State<BossEditorSheet> createState() => _BossEditorSheetState();
}

class _BossEditorSheetState extends State<BossEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  final TextEditingController _newStepController = TextEditingController();

  late BossRank _rank;
  DateTime? _deadlineAt;
  late Map<String, int> _selectedStatXp;
  late List<String> _steps;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final b = widget.existingBoss;
    _titleController = TextEditingController(text: b?.title ?? '');
    _descController = TextEditingController(text: b?.description ?? '');
    _rank = b?.rank ?? BossRank.b;
    _deadlineAt = b?.deadlineAt;
    _steps = b?.steps.map((s) => s.title).toList() ?? [];
    _selectedStatXp = {
      if (b != null)
        for (final r in b.statRewards) r.statId: r.xpAmount,
    };
    // Only auto-attach default stat when creating a brand-new boss goal.
    if (b == null &&
        _selectedStatXp.isEmpty &&
        widget.controller.activeStats.isNotEmpty) {
      _selectedStatXp[widget.controller.activeStats.first.id] = 150;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _newStepController.dispose();
    super.dispose();
  }

  void _addStep() {
    final text = _newStepController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _steps.add(text);
      _newStepController.clear();
    });
  }

  Future<void> _pickDeadline() async {
    final today = SystemDateUtils.dateOnly(DateTime.now());
    final existingDeadline =
        _deadlineAt != null ? SystemDateUtils.dateOnly(_deadlineAt!) : null;
    final firstDate =
        (existingDeadline != null && existingDeadline.isBefore(today))
            ? existingDeadline
            : today;
    final lastDate = SystemDateUtils.addDays(today, 365 * 3);
    final rawInitial = existingDeadline ?? SystemDateUtils.addDays(today, 30);
    final initialDate = rawInitial.isAfter(lastDate)
        ? lastDate
        : (rawInitial.isBefore(firstDate) ? firstDate : rawInitial);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (!mounted || picked == null) return;
    setState(() => _deadlineAt = SystemDateUtils.dateOnly(picked));
  }

  Future<void> _save() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final rewards = _selectedStatXp.entries
          .where((e) => e.value > 0)
          .map((e) => QuestStatReward(statId: e.key, xpAmount: e.value))
          .toList();

      await widget.controller.saveBossGoal(
        existingId: widget.existingBoss?.id,
        title: _titleController.text,
        description: _descController.text,
        rank: _rank,
        deadlineAt: _deadlineAt,
        statRewards: rewards,
        stepTitles: _steps,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _delete() async {
    final boss = widget.existingBoss;
    if (boss == null || _submitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DELETE DUNGEON GOAL?'),
        content: Text(
          'Delete "${boss.title}" and all its checkpoints? Any XP already earned in your stats is preserved.',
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
        await widget.controller.deleteBossGoal(boss.id);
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
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
          child: Form(
            key: _formKey,
            child: ListView(
              controller: scrollController,
              children: [
                SystemSectionHeader(
                  title: widget.existingBoss == null
                      ? 'Create Dungeon / Boss Goal'
                      : 'Edit Boss Goal',
                  trailing: widget.existingBoss != null
                      ? IconButton(
                          tooltip: 'Delete dungeon goal',
                          icon:
                              Icon(Icons.delete_outline, color: hud.dangerText),
                          onPressed: _submitting ? null : _delete,
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('boss_title_input'),
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Boss / Milestone Title',
                    hintText: 'e.g., Launch Portfolio App, Run a 10K',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Objective Details (optional)',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'DUNGEON DIFFICULTY RANK',
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: BossRank.values.map((r) {
                    final selected = r == _rank;
                    final color =
                        r == BossRank.s ? hud.dangerText : Color(r.colorHex);
                    return ChoiceChip(
                      label: Text(r.label),
                      selected: selected,
                      selectedColor: hud.canvas.withValues(alpha: 0.78),
                      labelStyle: TextStyle(
                        color: selected ? color : hud.textSecondary,
                        fontWeight: FontWeight.w800,
                      ),
                      side: BorderSide(
                        color: selected ? color : hud.borderInteractive,
                      ),
                      onSelected: (_) => setState(() => _rank = r),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.event_outlined, color: hud.primary),
                  title: const Text('Target Deadline (Optional)'),
                  subtitle: Text(
                    _deadlineAt == null
                        ? 'No deadline set'
                        : SystemDateUtils.toDateKey(_deadlineAt!),
                  ),
                  trailing: _deadlineAt != null
                      ? IconButton(
                          tooltip: 'Clear deadline',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _deadlineAt = null),
                        )
                      : TextButton(
                          onPressed: _pickDeadline,
                          child: const Text('PICK'),
                        ),
                  onTap: _pickDeadline,
                ),
                const SizedBox(height: 14),
                Text(
                  'DUNGEON FLOORS / CHECKPOINTS',
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newStepController,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          hintText: 'Add milestone step...',
                          isDense: true,
                        ),
                        onSubmitted: (_) => _addStep(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _addStep,
                      child: const Text('ADD'),
                    ),
                  ],
                ),
                if (_steps.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._steps.asMap().entries.map((entry) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text(
                        'F${entry.key + 1}',
                        style: TextStyle(
                          color: hud.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      title: Text(entry.value),
                      trailing: IconButton(
                        tooltip: 'Remove checkpoint ${entry.value}',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () =>
                            setState(() => _steps.removeAt(entry.key)),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 14),
                Text(
                  'CLEAR BOUNTY XP (MULTI-STAT)',
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                ...stats.map((stat) {
                  final selected = _selectedStatXp.containsKey(stat.id);
                  final xp = _selectedStatXp[stat.id] ?? 150;
                  final color = Color(stat.colorHex);
                  void toggleStat() {
                    setState(() {
                      if (selected) {
                        _selectedStatXp.remove(stat.id);
                      } else {
                        _selectedStatXp[stat.id] = 150;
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
                              tooltip: 'Decrease ${stat.name} XP by 25',
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                size: 20,
                              ),
                              onPressed: xp > 25
                                  ? () => setState(
                                        () => _selectedStatXp[stat.id] =
                                            xp - 25,
                                      )
                                  : null,
                            ),
                            Text(
                              '+$xp',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Increase ${stat.name} XP by 25',
                              icon: const Icon(
                                Icons.add_circle_outline,
                                size: 20,
                              ),
                              onPressed: () => setState(
                                () => _selectedStatXp[stat.id] = xp + 25,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('save_boss_btn'),
                    onPressed: _submitting ? null : _save,
                    child: Text(
                      widget.existingBoss == null
                          ? 'OPEN DUNGEON GATE'
                          : 'UPDATE DUNGEON',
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
