import 'package:flutter/services.dart';

class HapticService {
  HapticService({
    bool enabled = true,
    bool platformSupported = true,
  })  : _enabled = enabled,
        _platformSupported = platformSupported;

  bool _enabled;
  final bool _platformSupported;
  bool get enabled => _enabled;

  void setEnabled(bool value) {
    _enabled = value;
  }

  Future<void> light() async {
    if (!_enabled || !_platformSupported) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> medium() async {
    if (!_enabled || !_platformSupported) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> heavy() async {
    if (!_enabled || !_platformSupported) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> selection() async {
    if (!_enabled || !_platformSupported) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
