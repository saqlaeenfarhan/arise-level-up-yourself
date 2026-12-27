import 'package:flutter/material.dart';

import '../theme/system_theme.dart';
import 'system_frame.dart';

enum SystemAlertTone {
  info,
  levelUp,
  bossCleared,
  danger,
}

class SystemPopupEvent {
  const SystemPopupEvent({
    required this.header,
    required this.title,
    required this.message,
    this.tone = SystemAlertTone.info,
    this.highlights = const [],
    this.buttonLabel = 'CONFIRM',
  });

  final String header;
  final String title;
  final String message;
  final SystemAlertTone tone;
  final List<String> highlights;
  final String buttonLabel;
}

class SystemNotificationDialog extends StatelessWidget {
  const SystemNotificationDialog({
    super.key,
    required this.event,
  });

  final SystemPopupEvent event;

  static Future<void> show(BuildContext context, SystemPopupEvent event) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (_) => SystemNotificationDialog(event: event),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final bool isDanger = event.tone == SystemAlertTone.danger;
    final Color accent;
    final Color textAccent;
    final IconData icon;
    switch (event.tone) {
      case SystemAlertTone.info:
        accent = hud.primary;
        textAccent = hud.primary;
        icon = Icons.priority_high_rounded;
      case SystemAlertTone.levelUp:
        accent = hud.primary;
        textAccent = hud.primary;
        icon = Icons.keyboard_double_arrow_up_rounded;
      case SystemAlertTone.bossCleared:
        accent = hud.optimal;
        textAccent = hud.optimal;
        icon = Icons.workspace_premium_rounded;
      case SystemAlertTone.danger:
        accent = hud.danger;
        textAccent = hud.dangerText;
        icon = Icons.warning_amber_rounded;
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SystemFrame(
        accentColor: accent,
        isAlert: isDanger,
        elevated: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: textAccent, width: 1.8),
                            color: hud.canvas.withValues(alpha: 0.6),
                          ),
                          child: Icon(icon, color: textAccent, size: 17),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Semantics(
                            header: true,
                            child: Text(
                              event.header.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: textAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2.0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            accent.withValues(alpha: 0.8),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      event.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: hud.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      event.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: hud.textSecondary,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    if (event.highlights.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: event.highlights
                            .map(
                              (item) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: hud.canvas.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: textAccent.withValues(alpha: 0.65),
                                  ),
                                ),
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    color: textAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: isDanger ? hud.dangerSolid : accent,
                  foregroundColor: isDanger ? Colors.white : hud.canvas,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(event.buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
