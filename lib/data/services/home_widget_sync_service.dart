import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Syncs live ARISE Player HUD summary to native Android AppWidget / iOS UserDefaults.
class HomeWidgetSyncService {
  HomeWidgetSyncService({bool enabled = true}) : _enabled = enabled;

  static const MethodChannel _channel = MethodChannel('com.arise.arise/widget');
  final bool _enabled;

  bool get _isMobilePlatform =>
      _enabled &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> syncHud({
    required String playerName,
    required int playerLevel,
    required String playerRank,
    required int overallConsistencyPercent,
    required int completedToday,
    required int totalScheduledToday,
    required int failedCount,
    required bool isFrozenToday,
    required bool isMonarchTheme,
  }) async {
    if (!_isMobilePlatform) return;
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'playerName': playerName,
        'playerLevel': playerLevel,
        'playerRank': playerRank,
        'overallConsistencyPercent': overallConsistencyPercent,
        'completedToday': completedToday,
        'totalScheduledToday': totalScheduledToday,
        'failedCount': failedCount,
        'isFrozenToday': isFrozenToday,
        'isMonarchTheme': isMonarchTheme,
      });
    } catch (_) {
      // Gracefully no-op in headless tests or unsupported platforms.
    }
  }
}
