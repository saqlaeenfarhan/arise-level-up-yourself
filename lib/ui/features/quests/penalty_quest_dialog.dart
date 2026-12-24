import 'package:flutter/material.dart';

import '../../../domain/models/consistency_report.dart';
import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class PenaltyQuestDialog extends StatefulWidget {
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
  State<PenaltyQuestDialog> createState() => _PenaltyQuestDialogState();
}

class _PenaltyQuestDialogState extends State<PenaltyQuestDialog> {
  bool _submitting = false;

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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: hud.dangerText,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        '[ ! ] PENALTY ZONE',
                        semanticsLabel: 'Alert: Penalty Zone',
                        style: TextStyle(
                          color: hud.dangerText,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                widget.quest.title,
                style: TextStyle(
                  color: hud.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Consistency fell to ${widget.report.scorePercent}% (${widget.report.completedCount}/${widget.report.scheduledCount}) — below your ${widget.report.thresholdPercent}% threshold. Your stats remain intact, and you have 3 recovery paths:',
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
                  color: hud.canvas.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: hud.danger.withValues(alpha: 0.65)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PENALTY / RECOVERY CHALLENGE',
                      style: TextStyle(
                        color: hud.dangerText,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.quest.effectivePenaltyTitle,
                      style: TextStyle(
                        color: hud.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.quest.penaltyXp > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'REWARD: Clear FAILED status immediately + ${widget.quest.penaltyXp} Bonus XP',
                        style: TextStyle(
                          color: hud.optimal,
                          fontSize: 12,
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
                    backgroundColor: hud.dangerSolid,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _submitting
                      ? null
                      : () async {
                          setState(() => _submitting = true);
                          Navigator.of(context).pop();
                          await widget.controller
                              .completePenaltyQuest(widget.quest);
                        },
                  child: const Text('COMPLETE PENALTY & RESTORE'),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: _submitting
                        ? null
                        : () async {
                            setState(() => _submitting = true);
                            Navigator.of(context).pop();
                            await widget.controller
                                .resetQuestWindow(widget.quest);
                          },
                    child: const Text('RESET WINDOW'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('RECOVER NATURALLY'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
