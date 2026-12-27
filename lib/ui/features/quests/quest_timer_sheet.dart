import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/quest.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class QuestTimerSheet extends StatefulWidget {
  const QuestTimerSheet({
    super.key,
    required this.controller,
    required this.quest,
    this.dateKey,
  });

  final SystemController controller;
  final Quest quest;
  final String? dateKey;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
    required Quest quest,
    String? dateKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuestTimerSheet(
        controller: controller,
        quest: quest,
        dateKey: dateKey,
      ),
    );
  }

  @override
  State<QuestTimerSheet> createState() => _QuestTimerSheetState();
}

class _QuestTimerSheetState extends State<QuestTimerSheet> {
  Timer? _ticker;
  bool _running = false;
  bool _submitting = false;
  int _sessionSeconds = 0;
  DateTime? _startedAt;
  late String _openedDateKey;
  late int _baseLoggedMinutes;
  String? _manualError;
  final TextEditingController _manualController = TextEditingController();

  String get _effectiveDateKey => widget.dateKey ?? widget.controller.todayKey;

  bool get _isYesterday => _effectiveDateKey == widget.controller.yesterdayKey;

  @override
  void initState() {
    super.initState();
    _openedDateKey = _effectiveDateKey;
    _baseLoggedMinutes = widget.controller
            .logForQuestOnDate(widget.quest.id, _effectiveDateKey)
            ?.progressValue ??
        0;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _manualController.dispose();
    super.dispose();
  }

  int get _currentElapsedSeconds {
    if (!_running || _startedAt == null) return _sessionSeconds;
    final delta = DateTime.now().difference(_startedAt!).inSeconds;
    return _sessionSeconds + math.max(0, delta);
  }

  int get _effectiveBaseMinutes {
    // Guard against stale baseline if a "Today" timer stayed open past midnight.
    if (widget.dateKey == null && widget.controller.todayKey != _openedDateKey) {
      return widget.controller
              .todayLogForQuest(widget.quest.id)
              ?.progressValue ??
          0;
    }
    return _baseLoggedMinutes;
  }

  int get _loggedPlusElapsedMinutes {
    final added =
        _currentElapsedSeconds > 0 ? (_currentElapsedSeconds / 60).ceil() : 0;
    return _effectiveBaseMinutes + added;
  }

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
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _running = false;
      _startedAt = null;
    });
    _ticker?.cancel();
    try {
      await widget.controller.updateQuestProgress(
        widget.quest,
        minutes.clamp(0, 999999),
        dateKey: widget.dateKey,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _submitManual() {
    final parsed = int.tryParse(_manualController.text.trim());
    if (parsed == null || parsed < 0) {
      setState(() => _manualError = 'Enter a whole number of minutes (0 or more).');
      return;
    }
    setState(() => _manualError = null);
    _saveLoggedMinutes(parsed);
  }

  String _formatClock(int totalSeconds) {
    final safe = math.max(0, totalSeconds);
    final hrs = safe ~/ 3600;
    final mins = (safe % 3600) ~/ 60;
    final secs = safe % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final ringSize = (170 * textScale).clamp(170.0, 230.0);
    final totalSecondsDisplay =
        _effectiveBaseMinutes * 60 + _currentElapsedSeconds;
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
            const SystemSectionHeader(title: 'System Session Timer'),
            const SizedBox(height: 8),
            Text(
              widget.quest.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: hud.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (_isYesterday) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: hud.atRisk.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: hud.atRisk.withValues(alpha: 0.65)),
                ),
                child: Text(
                  'YESTERDAY GRACE LOG · $_effectiveDateKey',
                  style: TextStyle(
                    color: hud.atRisk,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Semantics(
              label:
                  'Timer ${_formatClock(totalSecondsDisplay)}, target ${widget.quest.targetValue} minutes',
              child: SizedBox(
                width: ringSize,
                height: ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        width: ringSize,
                        height: ringSize,
                        child: CircularProgressIndicator(
                          value: ratio,
                          strokeWidth: 9,
                          backgroundColor: hud.surfaceElevated,
                          valueColor: AlwaysStoppedAnimation(
                            ratio >= 1.0 ? hud.optimal : hud.primary,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _formatClock(totalSecondsDisplay),
                              style: TextStyle(
                                color: hud.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'TARGET: ${widget.quest.targetValue} MIN',
                              style: TextStyle(
                                color: hud.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _submitting ? null : _toggleTimer,
                  icon: Icon(
                    _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(_running ? 'PAUSE' : 'START TIMER'),
                ),
                OutlinedButton(
                  onPressed: _submitting
                      ? null
                      : () => _saveLoggedMinutes(_loggedPlusElapsedMinutes),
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
                fontSize: 11,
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
                  onPressed: _submitting
                      ? null
                      : () => _saveLoggedMinutes(
                            _loggedPlusElapsedMinutes + min,
                          ),
                  child: Text('+$min min'),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => _submitManual(),
                    decoration: InputDecoration(
                      hintText: _isYesterday
                          ? 'Set exact minutes for yesterday'
                          : 'Set exact total minutes today',
                      errorText: _manualError,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submitManual,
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
