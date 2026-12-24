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
    if (!_formKey.currentState!.validate()) return;
    await widget.controller.saveStat(
      existingId: widget.existingStat?.id,
      name: _nameController.text,
      code: _codeController.text,
      iconKey: _iconKey,
      colorHex: _colorHex,
      description: _descController.text,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final stat = widget.existingStat;
    if (stat == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DELETE STAT?'),
        content: Text(
          'Deleting "${stat.name}" removes it from your Status HUD and unlinks its XP rewards from quests.',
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
      await widget.controller.deleteStat(stat.id);
      if (mounted) Navigator.of(context).pop();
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
                    ? IconButton(
                        icon: Icon(Icons.delete_outline, color: hud.danger),
                        onPressed: _delete,
                        tooltip: 'Delete stat',
                      )
                    : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      key: const Key('stat_name_input'),
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: StatVisualCatalog.colors.map((hex) {
                  final selected = hex == _colorHex;
                  final color = Color(hex);
                  return GestureDetector(
                    onTap: () => setState(() => _colorHex = hex),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                        border: Border.all(
                          color: selected ? Colors.white : Colors.transparent,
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
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'ICON',
                style: TextStyle(
                  color: hud.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: StatVisualCatalog.icons.entries.map((entry) {
                  final selected = entry.key == _iconKey;
                  final color = Color(_colorHex);
                  return GestureDetector(
                    onTap: () => setState(() => _iconKey = entry.key),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.18)
                            : hud.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected ? color : hud.borderMuted,
                        ),
                      ),
                      child: Icon(
                        entry.value,
                        color: selected ? color : hud.textSecondary,
                        size: 20,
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
                  onPressed: _save,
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
