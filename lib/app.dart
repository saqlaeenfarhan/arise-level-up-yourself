import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'domain/models/player_profile.dart';
import 'ui/core/theme/system_theme.dart';
import 'ui/core/widgets/system_notification_dialog.dart';
import 'ui/features/analytics/analytics_view.dart';
import 'ui/features/onboarding/awakening_view.dart';
import 'ui/features/quests/quests_view.dart';
import 'ui/features/settings/settings_view.dart';
import 'ui/features/status/status_view.dart';
import 'ui/features/system_controller.dart';

class AriseApp extends StatefulWidget {
  const AriseApp({
    super.key,
    required this.controller,
  });

  final SystemController controller;

  @override
  State<AriseApp> createState() => _AriseAppState();
}

class _AriseAppState extends State<AriseApp> with WidgetsBindingObserver {
  late GoRouter _router;
  final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();
  bool _showingPopup = false;
  late HudThemeMode _cachedThemeMode;
  late ThemeData _cachedTheme;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cachedThemeMode = widget.controller.profile.themeMode;
    _cachedTheme = SystemTheme.build(_cachedThemeMode);
    _router = _buildRouter();
    widget.controller.addListener(_onControllerChanged);
    if (widget.controller.hasPendingPopup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _drainPopups();
      });
    }
  }

  @override
  void didUpdateWidget(covariant AriseApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _router.dispose();
      _cachedThemeMode = widget.controller.profile.themeMode;
      _cachedTheme = SystemTheme.build(_cachedThemeMode);
      _router = _buildRouter();
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshForCurrentDate();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    _router.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final nextMode = widget.controller.profile.themeMode;
    if (nextMode != _cachedThemeMode) {
      setState(() {
        _cachedThemeMode = nextMode;
        _cachedTheme = SystemTheme.build(nextMode);
      });
    }
    if (widget.controller.hasPendingPopup && !_showingPopup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _drainPopups();
      });
    }
  }

  Future<void> _drainPopups() async {
    if (_showingPopup || !mounted) return;
    if (!widget.controller.profile.onboardingCompleted) return;
    final navContext = _rootNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) {
      if (widget.controller.hasPendingPopup) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _drainPopups();
        });
      }
      return;
    }

    _showingPopup = true;
    try {
      while (mounted &&
          widget.controller.hasPendingPopup &&
          widget.controller.profile.onboardingCompleted) {
        final ctx = _rootNavigatorKey.currentContext;
        if (ctx == null || !ctx.mounted) break;
        final next = widget.controller.peekNextPopup();
        if (next == null) break;
        widget.controller.dequeuePopup();
        await SystemNotificationDialog.show(ctx, next);
      }
    } finally {
      _showingPopup = false;
    }
  }

  GoRouter _buildRouter() {
    return GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: '/status',
      refreshListenable: widget.controller,
      redirect: (context, state) {
        if (!widget.controller.isInitialized) {
          return null;
        }
        final onboarded = widget.controller.profile.onboardingCompleted;
        final isOnboardingRoute = state.matchedLocation == '/onboarding';
        if (!onboarded && !isOnboardingRoute) {
          return '/onboarding';
        }
        if (onboarded && isOnboardingRoute) {
          return '/status';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (context, state) =>
              AwakeningView(controller: widget.controller),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return _SystemShellScaffold(
              navigationShell: navigationShell,
              controller: widget.controller,
            );
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/status',
                  builder: (context, state) => StatusView(
                    controller: widget.controller,
                    onNavigateToQuests: () => context.go('/quests'),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/quests',
                  builder: (context, state) =>
                      QuestsView(controller: widget.controller),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/analytics',
                  builder: (context, state) =>
                      AnalyticsView(controller: widget.controller),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (context, state) =>
                      SettingsView(controller: widget.controller),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ARISE',
      debugShowCheckedModeBanner: false,
      theme: _cachedTheme,
      routerConfig: _router,
    );
  }
}

class _SystemShellScaffold extends StatelessWidget {
  const _SystemShellScaffold({
    required this.navigationShell,
    required this.controller,
  });

  final StatefulNavigationShell navigationShell;
  final SystemController controller;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final failedCount = controller.overallConsistency.failedCount;
        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: hud.surface,
              border: Border(
                top: BorderSide(
                  color: hud.primary.withValues(alpha: 0.28),
                ),
              ),
            ),
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              indicatorColor: hud.primary.withValues(alpha: 0.18),
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              destinations: [
                NavigationDestination(
                  icon: Icon(Icons.radar_outlined, color: hud.textSecondary),
                  selectedIcon: Icon(Icons.radar_rounded, color: hud.primary),
                  label: 'Status',
                ),
                NavigationDestination(
                  tooltip: failedCount > 0
                      ? 'Quests ($failedCount failed)'
                      : 'Quests',
                  icon: Badge(
                    isLabelVisible: failedCount > 0,
                    backgroundColor: hud.dangerSolid,
                    textColor: Colors.white,
                    label: Text(
                      '$failedCount',
                      semanticsLabel: '$failedCount failed quests',
                    ),
                    child: Icon(Icons.assignment_outlined,
                        color: hud.textSecondary),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: failedCount > 0,
                    backgroundColor: hud.dangerSolid,
                    textColor: Colors.white,
                    label: Text(
                      '$failedCount',
                      semanticsLabel: '$failedCount failed quests',
                    ),
                    child: Icon(Icons.assignment_turned_in_rounded,
                        color: hud.primary),
                  ),
                  label: 'Quests',
                ),
                NavigationDestination(
                  icon:
                      Icon(Icons.insights_outlined, color: hud.textSecondary),
                  selectedIcon:
                      Icon(Icons.insights_rounded, color: hud.primary),
                  label: 'Consistency',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined, color: hud.textSecondary),
                  selectedIcon: Icon(Icons.tune_rounded, color: hud.primary),
                  label: 'System',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
