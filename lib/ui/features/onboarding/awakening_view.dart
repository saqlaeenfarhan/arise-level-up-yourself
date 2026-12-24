import 'package:flutter/material.dart';

import '../../../domain/engines/starter_packs.dart';
import '../../../domain/models/player_profile.dart';
import '../../core/theme/system_theme.dart';
import '../../core/widgets/hud_badges.dart';
import '../../core/widgets/system_frame.dart';
import '../system_controller.dart';

class AwakeningView extends StatefulWidget {
  const AwakeningView({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  @override
  State<AwakeningView> createState() => _AwakeningViewState();
}

class _AwakeningViewState extends State<AwakeningView> {
  int _step = 0;
  final TextEditingController _nameController = TextEditingController();
  HudThemeMode _selectedTheme = HudThemeMode.cyan;
  StarterPack _selectedPack = StarterPacks.all.first;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _finishAwakening() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.controller.completeAwakening(
        playerName: _nameController.text,
        themeMode: _selectedTheme,
        starterPack: _selectedPack,
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hud = SystemHudPalette.forMode(_selectedTheme);

    return Theme(
      data: SystemTheme.build(_selectedTheme),
      child: Scaffold(
        backgroundColor: hud.canvas,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: switch (_step) {
                    0 => _buildNotificationStep(hud),
                    1 => _buildIdentityStep(hud),
                    _ => _buildStarterPackStep(hud),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationStep(SystemHudPalette hud) {
    return SingleChildScrollView(
      key: const ValueKey('step_0'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            header: true,
            label: 'ARISE',
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'A R I S E',
                  style: TextStyle(
                    color: hud.primary,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 10,
                    shadows: [
                      Shadow(
                        color: hud.primary.withValues(alpha: 0.6),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'REAL-LIFE PLAYER PROGRESSION SYSTEM',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: hud.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 28),
          SystemFrame(
            accentColor: hud.primary,
            elevated: true,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: hud.primary, width: 1.8),
                        color: hud.primary.withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        Icons.priority_high_rounded,
                        color: hud.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'SYSTEM NOTIFICATION',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: hud.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: hud.primary.withValues(alpha: 0.35)),
                const SizedBox(height: 18),
                Text(
                  'You have acquired the qualifications to be a Player.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: hud.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Build fully customizable real-life stats, complete daily quests & dungeon milestones, and stay accountable with a forgiving Rolling Consistency Engine instead of fragile streaks.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: hud.textSecondary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Will you accept?',
                  style: TextStyle(
                    color: hud.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('awakening_accept_btn'),
                    onPressed: () => setState(() => _step = 1),
                    child: const Text(
                      '[ ACCEPT ]',
                      semanticsLabel: 'Accept',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityStep(SystemHudPalette hud) {
    return SingleChildScrollView(
      key: const ValueKey('step_1'),
      child: SystemFrame(
        accentColor: hud.primary,
        elevated: true,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SystemSectionHeader(title: 'Step 1 / 2 • Player Registration'),
            const SizedBox(height: 18),
            Text(
              'Identify yourself, Player.',
              style: TextStyle(
                color: hud.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'All data stays 100% private and offline on your device.',
              style: TextStyle(color: hud.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            TextField(
              key: const Key('player_name_input'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Player Name',
                hintText: 'Enter your name (e.g., Jinwoo)',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'SELECT HUD INTERFACE',
              style: TextStyle(
                color: hud.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ThemeOptionCard(
                    title: 'SYSTEM CYAN',
                    subtitle: 'Classic Holographic HUD',
                    accent: SystemHudPalette.cyan.primary,
                    selected: _selectedTheme == HudThemeMode.cyan,
                    onTap: () =>
                        setState(() => _selectedTheme = HudThemeMode.cyan),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ThemeOptionCard(
                    title: 'MONARCH',
                    subtitle: 'Shadow Violet Aura',
                    accent: SystemHudPalette.monarch.primary,
                    selected: _selectedTheme == HudThemeMode.monarch,
                    onTap: () =>
                        setState(() => _selectedTheme = HudThemeMode.monarch),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () => setState(() => _step = 0),
                  child: const Text('BACK'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('awakening_next_btn'),
                    onPressed: () => setState(() => _step = 2),
                    child: const Text('CONTINUE'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStarterPackStep(SystemHudPalette hud) {
    return Column(
      key: const ValueKey('step_2'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SystemSectionHeader(title: 'Step 2 / 2 • Choose Starting Loadout'),
        const SizedBox(height: 8),
        Text(
          'Pick an editable starter pack or begin from a completely blank slate. Every stat, quest, and threshold can be customized anytime.',
          style: TextStyle(color: hud.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.separated(
            itemCount: StarterPacks.all.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final pack = StarterPacks.all[index];
              final selected = pack.id == _selectedPack.id;
              return SystemFrame(
                accentColor: selected ? hud.primary : hud.borderMuted,
                elevated: selected,
                selected: selected,
                onTap: () => setState(() => _selectedPack = pack),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pack.name,
                            style: TextStyle(
                              color: hud.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        RankEmblemBadge(
                          label: pack.badge,
                          color: selected ? hud.primary : hud.textSecondary,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pack.subtitle,
                      style: TextStyle(color: hud.textSecondary, fontSize: 12),
                    ),
                    if (pack.stats.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: pack.stats
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(s.colorHex).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: Color(s.colorHex).withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  '${s.code} • ${s.name}',
                                  style: TextStyle(
                                    color: Color(s.colorHex),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            OutlinedButton(
              onPressed: _submitting ? null : () => setState(() => _step = 1),
              child: const Text('BACK'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                key: const Key('awakening_arise_btn'),
                onPressed: _submitting ? null : _finishAwakening,
                child: Text(_submitting ? 'INITIALIZING...' : '[ ARISE ]'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? hud.canvas.withValues(alpha: 0.7)
                : hud.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? accent : hud.borderInteractive,
              width: selected ? 1.8 : 1.0,
            ),
          ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                    boxShadow: [
                      BoxShadow(color: accent.withValues(alpha: 0.8), blurRadius: 6),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: selected ? accent : hud.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(color: hud.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
