import 'level_definition.dart';

/// A chapter groups levels for the level select screen.
class LevelChapter {
  const LevelChapter({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.fromId,
    required this.toId,
    required this.isPremium,
  });

  final int index;
  final String title;
  final String subtitle;
  final int fromId;
  final int toId;
  final bool isPremium;

  int get levelCount => toId - fromId + 1;
}

/// The full campaign catalog loaded from `assets/levels/levels.json`.
class LevelCatalog {
  LevelCatalog(List<LevelDefinition> levels)
      : levels = List<LevelDefinition>.unmodifiable(
          [...levels]..sort((a, b) => a.id.compareTo(b.id)),
        ) {
    for (var i = 0; i < this.levels.length; i++) {
      if (this.levels[i].id != i + 1) {
        throw FormatException('Level ids must be contiguous starting at 1 (got ${this.levels[i].id} at index $i)');
      }
      _byId[this.levels[i].id] = this.levels[i];
    }
  }

  final List<LevelDefinition> levels;
  final Map<int, LevelDefinition> _byId = {};

  static const List<LevelChapter> chapters = [
    LevelChapter(index: 0, title: 'First Steps', subtitle: 'Learn the escape', fromId: 1, toId: 12, isPremium: false),
    LevelChapter(index: 1, title: 'Getting Sharp', subtitle: 'Spot the open path', fromId: 13, toId: 32, isPremium: false),
    LevelChapter(index: 2, title: 'Twists & Turns', subtitle: 'Bent arrows join in', fromId: 33, toId: 56, isPremium: false),
    LevelChapter(index: 3, title: 'Mind Benders', subtitle: 'Long blocking chains', fromId: 57, toId: 84, isPremium: false),
    LevelChapter(index: 4, title: 'Grand Master', subtitle: 'The full board', fromId: 85, toId: 100, isPremium: false),
    LevelChapter(index: 5, title: 'Premium Vault', subtitle: 'Exclusive expert boards', fromId: 101, toId: 120, isPremium: true),
  ];

  int get length => levels.length;

  int get freeLevelCount => levels.where((l) => !l.isPremium).length;

  int get premiumLevelCount => levels.where((l) => l.isPremium).length;

  LevelDefinition byId(int id) {
    final level = _byId[id];
    if (level == null) throw RangeError.value(id, 'id', 'No level with this id');
    return level;
  }

  bool contains(int id) => _byId.containsKey(id);

  List<LevelDefinition> inChapter(LevelChapter chapter) => [
        for (var id = chapter.fromId; id <= chapter.toId; id++)
          if (_byId.containsKey(id)) _byId[id]!,
      ];

  static LevelCatalog fromJson(Map<String, dynamic> json) => LevelCatalog([
        for (final l in (json['levels'] as List<dynamic>)) LevelDefinition.fromJson(l as Map<String, dynamic>),
      ]);

  Map<String, dynamic> toJson() => {
        'version': 1,
        'levels': [for (final l in levels) l.toJson()],
      };
}
