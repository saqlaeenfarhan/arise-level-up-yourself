import 'dart:async';

import 'package:flutter/material.dart';

import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class QuestTimerSheet extends StatefulWidget {
  const QuestTimerSheet({
    super.key,
    required this.controller,
    required this.quest,
  });

  final SystemController controller;
  final Quest quest;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    required Quest quest,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuestTimerSheet(
        controller: controller,
        quest: quest,
      ),
    );
  }

  @override
  State<QuestTimerSheet> createState() => _QuestTimerSheetState();
}

class _QuestTimerSheetState extends State<QuestTimerSheet> {
  Timer? _ticker;
  bool _running = false;
  int _sessionSeconds = 0;
  DateTime? _startedAt;
  late int _baseLoggedMinutes;
  final TextEditingController _manualController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _baseLoggedMinutes =
        widget.controller.todayLogForQuest(widget.quest.id)?.progressValue ?? 0;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _manualController.dispose();
    super.dispose();
  }

  int get _currentElapsedSeconds {
    if (!_running || _startedAt == null) return _sessionSeconds;
    return _sessionSeconds +
        DateTime.now().difference(_startedAt!).inSeconds;
  }

  int get _totalMinutes =>
      _baseLoggedMinutes + (_currentElapsedSeconds ~/ 60);

  void _toggleTimer() {
    setState(() {
      if (_running) {
        _sessionSeconds = _currentElapsedSeconds;
        _startedAt = null;
        _running = false;
        _ticker?.cancel();
      } else {
        _startedAt = DateTime.now();
        _running = true;
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      }
    });
  }

  Future<void> _saveLoggedMinutes(int minutes) async {
    _ticker?.cancel();
    await widget.controller.updateQuestProgress(widget.quest, minutes);
    if (mounted) Navigator.of(context).pop();
  }

  String _formatClock(int totalSeconds) {
    final hrs = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final totalSecondsDisplay =
        _baseLoggedMinutes * 60 + _currentElapsedSeconds;
    final targetSeconds = widget.quest.targetValue * 60;
    final ratio = targetSeconds <= 0
        ? 1.0
        : (totalSecondsDisplay / targetSeconds).clamp(0.0, 1.0);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SystemSectionHeader(title: 'System Session Timer'),
            const SizedBox(height: 8),
            Text(
              widget.quest.title,
              style: TextStyle(
                color: hud.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 170,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 170,
                    height: 170,
                    child: CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 9,
                      backgroundColor: hud.surfaceElevated,
                      valueColor: AlwaysStoppedAnimation(
                        ratio >= 1.0 ? hud.optimal : hud.primary,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatClock(totalSecondsDisplay),
                        style: TextStyle(
                          color: hud.textPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'TARGET: ${widget.quest.targetValue} MIN',
                        style: TextStyle(
                          color: hud.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggleTimer,
                  icon: Icon(
                    _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(_running ? 'PAUSE' : 'START TIMER'),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () {
                    final addedMinutes = _currentElapsedSeconds > 0
                        ? (_currentElapsedSeconds / 60).ceil()
                        : 0;
                    _saveLoggedMinutes(_baseLoggedMinutes + addedMinutes);
                  },
                  child: const Text('SAVE SESSION'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: hud.borderMuted),
            const SizedBox(height: 10),
            Text(
              'QUICK LOG OR MANUAL MINUTES',
              style: TextStyle(
                color: hud.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: {5, 15, 30, widget.quest.targetValue}.map((min) {
                return OutlinedButton(
                  onPressed: () =>
                      _saveLoggedMinutes(_totalMinutes + min),
                  child: Text('+$min min'),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Set exact total minutes today',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final parsed =
                        int.tryParse(_manualController.text.trim());
                    if (parsed != null && parsed >= 0) {
                      _saveLoggedMinutes(parsed);
                    }
                  },
                  child: const Text('SET'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
