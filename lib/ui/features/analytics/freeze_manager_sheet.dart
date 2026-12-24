import 'package:flutter/material.dart';

import '../../../domain/models/date_utils.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class FreezeManagerSheet extends StatefulWidget {
  const FreezeManagerSheet({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  static Future<void> show(
    BuildContext context, {
    required SystemController controller,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FreezeManagerSheet(controller: controller),
    );
  }

  @override
  State<FreezeManagerSheet> createState() => _FreezeManagerSheetState();
}

class _FreezeManagerSheetState extends State<FreezeManagerSheet> {
  final TextEditingController _reasonController =
      TextEditingController(text: 'Vacation / Rest');
  DateTime _startDate = SystemDateUtils.dateOnly(DateTime.now());
  DateTime _endDate =
      SystemDateUtils.addDays(SystemDateUtils.dateOnly(DateTime.now()), 2);

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 60)),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null) {
      setState(() {
        _startDate = SystemDateUtils.dateOnly(picked.start);
        _endDate = SystemDateUtils.dateOnly(picked.end);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final freezes = widget.controller.freezes;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SystemSectionHeader(
                  title: 'Vacation / Rest Freeze Mode',
                  accentColor: hud.frozen,
                ),
                const SizedBox(height: 8),
                Text(
                  'Frozen dates are completely excluded from rolling consistency denominators so travel, exams, or illness never trigger FAILED.',
                  style: TextStyle(color: hud.textSecondary, fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                SystemFrame(
                  accentColor: hud.frozen,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.date_range_rounded, color: hud.frozen),
                        title: Text(
                          '${SystemDateUtils.toDateKey(_startDate)}  →  ${SystemDateUtils.toDateKey(_endDate)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text('Tap to select freeze date range'),
                        onTap: _pickRange,
                      ),
                      TextField(
                        controller: _reasonController,
                        decoration: const InputDecoration(
                          labelText: 'Reason (optional)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: hud.frozen,
                            foregroundColor: hud.canvas,
                          ),
                          onPressed: () async {
                            await widget.controller.addFreezePeriod(
                              start: _startDate,
                              end: _endDate,
                              reason: _reasonController.text,
                            );
                          },
                          icon: const Icon(Icons.ac_unit_rounded, size: 18),
                          label: const Text('SCHEDULE FREEZE PERIOD'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (freezes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'SCHEDULED & ACTIVE FREEZES',
                    style: TextStyle(
                      color: hud.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...freezes.map(
                    (f) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.ac_unit_rounded,
                          color: hud.frozen, size: 18),
                      title: Text(
                        f.startDateKey == f.endDateKey
                            ? f.startDateKey
                            : '${f.startDateKey} → ${f.endDateKey}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(f.reason),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline,
                            size: 18, color: hud.danger),
                        onPressed: () =>
                            widget.controller.deleteFreezePeriod(f.id),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
