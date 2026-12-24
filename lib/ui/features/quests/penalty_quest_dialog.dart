import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class PenaltyQuestDialog extends StatelessWidget {
  const PenaltyQuestDialog({
    super.key,
    required this.controller,
    required this.quest,
    required this.report,
  });

  final SystemController controller;
  final Quest quest;
  final QuestConsistencyReport report;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    required Quest quest,
    required QuestConsistencyReport report,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      builder: (_) => PenaltyQuestDialog(
        controller: controller,
        quest: quest,
        report: report,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SystemFrame(
        isAlert: true,
        elevated: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: hud.danger, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '[ ! ] PENALTY ZONE',
                    style: TextStyle(
                      color: hud.danger,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              quest.title,
              style: TextStyle(
                color: hud.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Consistency fell to ${report.scorePercent}% (${report.completedCount}/${report.scheduledCount}) — below your ${report.thresholdPercent}% threshold. Your stats remain intact, and you have 3 recovery paths:',
              style: TextStyle(
                color: hud.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: hud.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: hud.danger.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PENALTY / RECOVERY CHALLENGE',
                    style: TextStyle(
                      color: hud.danger,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    quest.effectivePenaltyTitle,
                    style: TextStyle(
                      color: hud.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (quest.penaltyXp > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'REWARD: Clear FAILED status immediately + ${quest.penaltyXp} Bonus XP',
                      style: TextStyle(
                        color: hud.optimal,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('complete_penalty_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: hud.danger,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await controller.completePenaltyQuest(quest);
                },
                child: const Text('COMPLETE PENALTY & RESTORE'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await controller.resetQuestWindow(quest);
                    },
                    child: const Text('RESET WINDOW'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('RECOVER NATURALLY'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
