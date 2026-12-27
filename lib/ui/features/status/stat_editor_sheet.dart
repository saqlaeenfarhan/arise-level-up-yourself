import 'package:flutter/material.dart';

import '../../../domain/models/custom_stat.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class StatEditorSheet extends StatefulWidget {
  const StatEditorSheet({
    super.key,
    required this.controller,
    this.existingStat,
  });

  final SystemController controller;
  final CustomStat? existingStat;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    CustomStat? existingStat,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StatEditorSheet(
        controller: controller,
        existingStat: existingStat,
      ),
    );
  }

  @override
  State<StatEditorSheet> createState() => _StatEditorSheetState();
}

class _StatEditorSheetState extends State<StatEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _descController;
  late String _iconKey;
  late int _colorHex;
  final _formKey = GlobalKey<FormState>();
  bool _submitting = false;

  static const List<_StatPreset> _presets = [
    _StatPreset('Coding', 'COD', 'code', 0xFF00E5FF),
    _StatPreset('Strength', 'STR', 'fitness', 0xFFFF6B8B),
    _StatPreset('Fitness', 'FIT', 'run', 0xFF00F5A0),
    _StatPreset('Reading', 'INT', 'book', 0xFFC084FC),
    _StatPreset('Focus', 'FOC', 'bolt', 0xFFFFB020),
    _StatPreset('Mind', 'MND', 'brain', 0xFF38BDF8),
    _StatPreset('Finance', 'FIN', 'finance', 0xFF2DD4BF),
    _StatPreset('Music', 'MUS', 'music', 0xFFFB7185),
  ];

  void _applyPreset(_StatPreset preset) {
    setState(() {
      _nameController.text = preset.name;
      _codeController.text = preset.code;
      _iconKey = preset.iconKey;
      _colorHex = preset.colorHex;
    });
  }

  Future<void> _toggleArchive() async {
    final stat = widget.existingStat;
    if (stat == null || _submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.controller.toggleArchiveStat(stat);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final stat = widget.existingStat;
    _nameController = TextEditingController(text: stat?.name ?? '');
    _codeController = TextEditingController(text: stat?.code ?? '');
    _descController = TextEditingController(text: stat?.description ?? '');
    _iconKey = stat?.iconKey ?? 'code';
    _colorHex = stat?.colorHex ?? StatVisualCatalog.colors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await widget.controller.saveStat(
        existingId: widget.existingStat?.id,
        name: _nameController.text,
        code: _codeController.text,
        iconKey: _iconKey,
        colorHex: _colorHex,
        description: _descController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _delete() async {
    final stat = widget.existingStat;
    if (stat == null || _submitting) return;
    final xpNote = stat.totalXp > 0
        ? ' This stat has ${stat.totalXp} XP, which will also be subtracted from your Overall Player XP.'
        : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DELETE STAT?'),
        content: Text(
          'Deleting "${stat.name}" removes it from your Status HUD and unlinks its XP rewards from quests.$xpNote',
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
        await widget.controller.deleteStat(stat.id);
        if (mounted) Navigator.of(context).pop();
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SystemSectionHeader(
                title: widget.existingStat == null
                    ? 'Create Custom Stat'
                    : 'Edit Custom Stat',
                trailing: widget.existingStat != null
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: const Key('archive_stat_btn'),
                            icon: Icon(
                              widget.existingStat!.isArchived
                                  ? Icons.unarchive_outlined
                                  : Icons.archive_outlined,
                              color: hud.secondary,
                            ),
                            onPressed: _submitting ? null : _toggleArchive,
                            tooltip: widget.existingStat!.isArchived
                                ? 'Restore stat'
                                : 'Archive stat',
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline,
                              color: hud.dangerText,
                            ),
                            onPressed: _submitting ? null : _delete,
                            tooltip: 'Delete stat',
                          ),
                        ],
                      )
                    : null,
              ),
              if (widget.existingStat == null) ...[
                const SizedBox(height: 12),
                Text(
                  'QUICK PRESETS',
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _presets.map((preset) {
                      final color = Color(preset.colorHex);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          key: Key('stat_preset_${preset.name}'),
                          avatar: Icon(
                            StatVisualCatalog.iconFor(preset.iconKey),
                            size: 16,
                            color: color,
                          ),
                          label: Text(
                            preset.name,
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      key: const Key('stat_name_input'),
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Stat Name',
                        hintText: 'e.g. Coding, Fitness, Chess',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      key: const Key('stat_code_input'),
                      controller: _codeController,
                      maxLength: 4,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Code',
                        hintText: 'COD',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'What real-life skill does this stat measure?',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'ACCENT COLOR',
                style: TextStyle(
                  color: hud.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: StatVisualCatalog.colors.map((hex) {
                  final selected = hex == _colorHex;
                  final color = Color(hex);
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: 'Color ${StatVisualCatalog.colorNameFor(hex)}',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _colorHex = hex),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color,
                                border: Border.all(
                                  color: selected
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: color.withValues(alpha: 0.7),
                                          blurRadius: 10,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: hud.canvas,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'ICON',
                style: TextStyle(
                  color: hud.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: StatVisualCatalog.icons.entries.map((entry) {
                  final selected = entry.key == _iconKey;
                  final color = Color(_colorHex);
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: 'Icon ${entry.key}',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _iconKey = entry.key),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: selected
                                ? hud.canvas.withValues(alpha: 0.72)
                                : hud.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? color : hud.borderInteractive,
                              width: selected ? 1.8 : 1.0,
                            ),
                          ),
                          child: Icon(
                            entry.value,
                            color: selected ? color : hud.textSecondary,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('save_stat_btn'),
                  onPressed: _submitting ? null : _save,
                  child: Text(
                    widget.existingStat == null ? 'ADD STAT TO HUD' : 'SAVE STAT',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPreset {
  const _StatPreset(this.name, this.code, this.iconKey, this.colorHex);

  final String name;
  final String code;
  final String iconKey;
  final int colorHex;
}
