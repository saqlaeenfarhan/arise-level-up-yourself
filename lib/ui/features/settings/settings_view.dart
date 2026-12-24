import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/services/sound_service.dart';
import '../../../domain/models/player_profile.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../status/titles_sheet.dart';
import '../system_controller.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  double? _draftWindowDays;
  double? _draftThreshold;
  double? _draftGraceDays;

  SystemController get controller => widget.controller;

  Future<void> _editPlayerName(BuildContext context) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => _EditPlayerNameDialog(
        initialName: controller.profile.playerName,
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      await controller
          .updateProfile(controller.profile.copyWith(playerName: updated));
    }
  }

  Future<void> _pickDailyReminderTime(BuildContext context) async {
    final profile = controller.profile;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: profile.reminderHour,
        minute: profile.reminderMinute,
      ),
    );
    if (!mounted || picked == null) return;
    await controller.updateProfile(
      profile.copyWith(
        dailyReminderMinutes: picked.hour * 60 + picked.minute,
      ),
    );
  }

  Future<void> _exportBackup(BuildContext tileContext) async {
    Rect? origin;
    final renderObj = tileContext.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      origin = renderObj.localToGlobal(Offset.zero) & renderObj.size;
    }
    try {
      await controller.exportBackupAndShare(sharePositionOrigin: origin);
    } catch (_) {
      final jsonText = await controller.generateBackupJson();
      await Clipboard.setData(ClipboardData(text: jsonText));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Backup JSON copied to clipboard.'),
          ),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    try {
      final imported = await controller.pickAndImportBackupFile();
      if (imported && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('[SYSTEM] Backup restored successfully.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup restore failed: $e')),
        );
      }
    }
  }

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('RESET SYSTEM DATA?'),
        content: const Text(
          'This permanently erases all local stats, quests, logs, and bosses on this device. Export a JSON backup first if you want to keep your progress.',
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
            child: const Text('ERASE ALL'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.resetAllData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final profile = controller.profile;
        final windowVal = (_draftWindowDays ?? profile.defaultWindowDays.toDouble())
            .clamp(7.0, 60.0);
        final thresholdVal =
            (_draftThreshold ?? profile.defaultThreshold).clamp(0.40, 0.95);
        final graceVal = (_draftGraceDays ?? profile.defaultGraceDays.toDouble())
            .clamp(0.0, 10.0);

        return Scaffold(
          appBar: AppBar(title: const Text('SYSTEM')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              const SystemSectionHeader(title: 'Player Identity & HUD Theme'),
              const SizedBox(height: 8),
              SystemFrame(
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('edit_player_name_tile'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_outline, color: hud.primary),
                      title: const Text('Player Name'),
                      subtitle: Text(profile.playerName),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _editPlayerName(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.military_tech_outlined,
                        color: hud.secondary,
                      ),
                      title: const Text('Equipped Title'),
                      subtitle: Text(profile.activeTitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          TitlesSheet.show(context, controller: controller),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('monarch_theme_switch'),
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.auto_awesome_rounded,
                        color: profile.themeMode == HudThemeMode.monarch
                            ? SystemHudPalette.monarch.primary
                            : SystemHudPalette.cyan.primary,
                      ),
                      title: const Text('Shadow Monarch Violet HUD'),
                      subtitle: Text(
                        profile.themeMode == HudThemeMode.monarch
                            ? 'Active: Shadow Monarch Violet'
                            : 'Active: System Holographic Cyan',
                      ),
                      value: profile.themeMode == HudThemeMode.monarch,
                      onChanged: (isMonarch) => controller.updateProfile(
                        profile.copyWith(
                          themeMode: isMonarch
                              ? HudThemeMode.monarch
                              : HudThemeMode.cyan,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const SystemSectionHeader(
                title: 'Global Consistency Defaults (For New Quests)',
              ),
              const SizedBox(height: 8),
              SystemFrame(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'Default Rolling Window',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${windowVal.round()} days',
                          style: TextStyle(
                            color: hud.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Semantics(
                      label: 'Default rolling window days',
                      child: Slider(
                        value: windowVal,
                        min: 7,
                        max: 60,
                        divisions: 53,
                        label: '${windowVal.round()} days',
                        semanticFormatterCallback: (v) => '${v.round()} days',
                        onChanged: (v) => setState(() => _draftWindowDays = v),
                        onChangeEnd: (v) async {
                          setState(() => _draftWindowDays = null);
                          await controller.updateProfile(
                            profile.copyWith(defaultWindowDays: v.round()),
                          );
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'Default Failure Threshold',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(thresholdVal * 100).round()}%',
                          style: TextStyle(
                            color: hud.dangerText,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Semantics(
                      label: 'Default failure threshold percentage',
                      child: Slider(
                        value: thresholdVal,
                        min: 0.40,
                        max: 0.95,
                        divisions: 11,
                        label: '${(thresholdVal * 100).round()}%',
                        semanticFormatterCallback: (v) =>
                            '${(v * 100).round()}%',
                        onChanged: (v) => setState(() => _draftThreshold = v),
                        onChangeEnd: (v) async {
                          setState(() => _draftThreshold = null);
                          await controller.updateProfile(
                            profile.copyWith(defaultThreshold: v),
                          );
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'Default Ramp-Up Grace',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${graceVal.round()} days',
                          style: TextStyle(
                            color: hud.secondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Semantics(
                      label: 'Default ramp-up grace days',
                      child: Slider(
                        value: graceVal,
                        min: 0,
                        max: 10,
                        divisions: 10,
                        label: '${graceVal.round()} days',
                        semanticFormatterCallback: (v) => '${v.round()} days',
                        onChanged: (v) => setState(() => _draftGraceDays = v),
                        onChangeEnd: (v) async {
                          setState(() => _draftGraceDays = null);
                          await controller.updateProfile(
                            profile.copyWith(defaultGraceDays: v.round()),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const SystemSectionHeader(title: 'Notifications, Audio & Haptics'),
              const SizedBox(height: 8),
              SystemFrame(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.notifications_active_outlined,
                        color: hud.primary,
                      ),
                      title: const Text('System Reminder Notifications'),
                      subtitle: Text(
                        profile.notificationsEnabled
                            ? 'Daily briefing at ${TimeOfDay(hour: profile.reminderHour, minute: profile.reminderMinute).format(context)}'
                            : 'Disabled',
                      ),
                      value: profile.notificationsEnabled,
                      onChanged: (v) async {
                        final ok = await controller.updateProfile(
                          profile.copyWith(notificationsEnabled: v),
                        );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Notification permission denied. Enable notifications in OS Settings.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    if (profile.notificationsEnabled)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const SizedBox(width: 24),
                        title: const Text('Daily Briefing Time'),
                        trailing: TextButton(
                          onPressed: () => _pickDailyReminderTime(context),
                          child: Text(
                            TimeOfDay(
                              hour: profile.reminderHour,
                              minute: profile.reminderMinute,
                            ).format(context),
                          ),
                        ),
                      ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.volume_up_outlined,
                        color: hud.secondary,
                      ),
                      title: const Text('Synthesized System Sound Effects'),
                      subtitle:
                          const Text('Level-up chime, quest complete & alerts'),
                      value: profile.soundEnabled,
                      onChanged: (v) async {
                        await controller
                            .updateProfile(profile.copyWith(soundEnabled: v));
                        if (v) {
                          await controller.soundService
                              .play(SystemSoundCue.questComplete);
                        }
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary:
                          Icon(Icons.vibration_rounded, color: hud.secondary),
                      title: const Text('Haptic Feedback'),
                      value: profile.hapticsEnabled,
                      onChanged: (v) => controller.updateProfile(
                        profile.copyWith(hapticsEnabled: v),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const SystemSectionHeader(title: 'Offline SQLite Backup & Restore'),
              const SizedBox(height: 8),
              SystemFrame(
                child: Column(
                  children: [
                    Builder(
                      builder: (tileCtx) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.upload_file_rounded,
                          color: hud.primary,
                        ),
                        title: const Text('Export JSON Backup'),
                        subtitle: const Text(
                          'Save or share a full snapshot of your stats, quests & history',
                        ),
                        onTap: () => _exportBackup(tileCtx),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.download_rounded, color: hud.optimal),
                      title: const Text('Import JSON Backup'),
                      subtitle: const Text(
                        'Restore a previously exported arise_backup.json file',
                      ),
                      onTap: () => _importBackup(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_forever_outlined,
                        color: hud.dangerText,
                      ),
                      title: Text(
                        'Reset All Local Data',
                        style: TextStyle(color: hud.dangerText),
                      ),
                      subtitle: const Text('Return to the Awakening sequence'),
                      onTap: () => _confirmReset(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EditPlayerNameDialog extends StatefulWidget {
  const _EditPlayerNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditPlayerNameDialog> createState() => _EditPlayerNameDialogState();
}

class _EditPlayerNameDialogState extends State<_EditPlayerNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('EDIT PLAYER NAME'),
      content: TextField(
        key: const Key('edit_player_name_field'),
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(labelText: 'Player Name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          key: const Key('save_player_name_btn'),
          onPressed: _submit,
          child: const Text('SAVE'),
        ),
      ],
    );
  }
}
