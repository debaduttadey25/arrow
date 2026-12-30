import 'package:meta/meta.dart';

/// User preferences stored in SharedPreferences.
@immutable
class AppSettings {
  const AppSettings({
    this.soundEnabled = true,
    this.musicEnabled = true,
    this.hapticsEnabled = true,
    this.notificationsEnabled = true,
    this.themeId = 'midnight',
    this.premiumArrowEffects = true,
    this.premiumGlossyArrows = true,
    this.schemaVersion = 1,
  });

  final bool soundEnabled;
  final bool musicEnabled;
  final bool hapticsEnabled;
  final bool notificationsEnabled;
  final String themeId;

  /// Premium: sparkle trails and bonus particles on escaping arrows.
  final bool premiumArrowEffects;

  /// Premium: glossy highlight stripe + soft glow on arrows.
  final bool premiumGlossyArrows;

  final int schemaVersion;

  AppSettings copyWith({
    bool? soundEnabled,
    bool? musicEnabled,
    bool? hapticsEnabled,
    bool? notificationsEnabled,
    String? themeId,
    bool? premiumArrowEffects,
    bool? premiumGlossyArrows,
  }) =>
      AppSettings(
        soundEnabled: soundEnabled ?? this.soundEnabled,
        musicEnabled: musicEnabled ?? this.musicEnabled,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        themeId: themeId ?? this.themeId,
        premiumArrowEffects: premiumArrowEffects ?? this.premiumArrowEffects,
        premiumGlossyArrows: premiumGlossyArrows ?? this.premiumGlossyArrows,
      );

  Map<String, dynamic> toJson() => {
        'v': schemaVersion,
        'sound': soundEnabled,
        'music': musicEnabled,
        'haptics': hapticsEnabled,
        'notifications': notificationsEnabled,
        'theme': themeId,
        'premiumArrowEffects': premiumArrowEffects,
        'premiumGlossyArrows': premiumGlossyArrows,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        soundEnabled: json['sound'] as bool? ?? true,
        musicEnabled: json['music'] as bool? ?? true,
        hapticsEnabled: json['haptics'] as bool? ?? true,
        notificationsEnabled: json['notifications'] as bool? ?? true,
        themeId: json['theme'] as String? ?? 'midnight',
        premiumArrowEffects: json['premiumArrowEffects'] as bool? ?? true,
        premiumGlossyArrows: json['premiumGlossyArrows'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.soundEnabled == soundEnabled &&
      other.musicEnabled == musicEnabled &&
      other.hapticsEnabled == hapticsEnabled &&
      other.notificationsEnabled == notificationsEnabled &&
      other.themeId == themeId &&
      other.premiumArrowEffects == premiumArrowEffects &&
      other.premiumGlossyArrows == premiumGlossyArrows;

  @override
  int get hashCode => Object.hash(
        soundEnabled,
        musicEnabled,
        hapticsEnabled,
        notificationsEnabled,
        themeId,
        premiumArrowEffects,
        premiumGlossyArrows,
      );
}
