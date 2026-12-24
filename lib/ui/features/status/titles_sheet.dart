import 'package:flutter/material.dart';

import '../../core/theme/system_theme.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class TitlesSheet extends StatefulWidget {
  const TitlesSheet({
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
      useSafeArea: true,
      builder: (_) => TitlesSheet(controller: controller),
    );
  }

  @override
  State<TitlesSheet> createState() => _TitlesSheetState();
}

class _TitlesSheetState extends State<TitlesSheet> {
  final _titleController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _addCustomTitle() async {
    if (_submitting) return;
    final text = _titleController.text.trim();
    if (text.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await widget.controller.createCustomTitle(text, '');
      if (!mounted) return;
      _titleController.clear();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final titles = widget.controller.titles;
        final active = widget.controller.profile.activeTitle;

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SystemSectionHeader(title: 'Player Titles'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addCustomTitle(),
                          decoration: const InputDecoration(
                            hintText: 'Create a custom title (e.g. Night Coder)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _submitting ? null : _addCustomTitle,
                        child: const Text('ADD'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: titles.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = titles[index];
                        final isEquipped = item.title == active;
                        return SystemFrame(
                          accentColor:
                              isEquipped ? hud.primary : hud.borderMuted,
                          elevated: isEquipped,
                          selected: isEquipped,
                          onTap: () => widget.controller.equipTitle(item.title),
                          child: Row(
                            children: [
                              Icon(
                                isEquipped
                                    ? Icons.verified_rounded
                                    : Icons.military_tech_outlined,
                                color: isEquipped
                                    ? hud.primary
                                    : hud.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        color: hud.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.description,
                                      style: TextStyle(
                                        color: hud.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isEquipped)
                                Text(
                                  'EQUIPPED',
                                  style: TextStyle(
                                    color: hud.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              if (item.isCustom)
                                IconButton(
                                  tooltip: 'Delete custom title ${item.title}',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: hud.dangerText,
                                  ),
                                  onPressed: () =>
                                      widget.controller.deleteCustomTitle(item),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
