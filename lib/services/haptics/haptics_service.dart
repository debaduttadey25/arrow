import 'package:flutter/services.dart';

/// Semantic haptic events.
enum HapticType {
  /// Small UI selection tick.
  selection,

  /// Arrow escaped / light action.
  light,

  /// Blocked tap.
  medium,

  /// Level completed.
  heavy,
}

/// Haptic feedback wrapper honouring the user's vibration setting.
class HapticsService {
  HapticsService({this.enabled = true});

  bool enabled;

  Future<void> play(HapticType type) async {
    if (!enabled) return;
    try {
      switch (type) {
        case HapticType.selection:
          await HapticFeedback.selectionClick();
        case HapticType.light:
          await HapticFeedback.lightImpact();
        case HapticType.medium:
          await HapticFeedback.mediumImpact();
        case HapticType.heavy:
          await HapticFeedback.heavyImpact();
      }
    } catch (_) {
      // Some devices/OEMs do not implement haptics; never let it break a tap.
    }
  }
}
