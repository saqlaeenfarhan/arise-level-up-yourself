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
    if (_selectedStatXp.isEmpty && widget.controller.activeStats.isNotEmpty) {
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
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadlineAt ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (picked != null) {
      setState(() => _deadlineAt = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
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
                          icon: Icon(Icons.delete_outline, color: hud.danger),
                          onPressed: () async {
                            await widget.controller
                                .deleteBossGoal(widget.existingBoss!.id);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('boss_title_input'),
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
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
                    final color = Color(r.colorHex);
                    return ChoiceChip(
                      label: Text(r.label),
                      selected: selected,
                      selectedColor: color.withValues(alpha: 0.22),
                      labelStyle: TextStyle(
                        color: selected ? color : hud.textSecondary,
                        fontWeight: FontWeight.w800,
                      ),
                      side: BorderSide(
                        color: selected ? color : hud.borderMuted,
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
                      dense: true,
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
                        icon: const Icon(Icons.close, size: 18),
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
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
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
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedStatXp[stat.id] = 150;
                                } else {
                                  _selectedStatXp.remove(stat.id);
                                }
                              });
                            },
                          ),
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
                              onPressed: xp > 25
                                  ? () => setState(
                                      () => _selectedStatXp[stat.id] = xp - 25)
                                  : null,
                            ),
                            Text(
                              '+$xp XP',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            IconButton(
                              icon:
                                  const Icon(Icons.add_circle_outline, size: 18),
                              visualDensity: VisualDensity.compact,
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
                    onPressed: _save,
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
