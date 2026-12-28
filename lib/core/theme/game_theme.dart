import 'package:material_ui/material_ui.dart';

/// Visual identity of a playable theme: background gradient, board surfaces
/// and the six-colour arrow palette.
@immutable
class GameTheme {
  const GameTheme({
    required this.id,
    required this.name,
    required this.tagline,
    required this.isPremium,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.glow,
    required this.boardFill,
    required this.boardBorder,
    required this.cellDot,
    required this.arrowColors,
  });

  final String id;
  final String name;
  final String tagline;
  final bool isPremium;
  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color glow;
  final Color boardFill;
  final Color boardBorder;
  final Color cellDot;

  /// Six arrow colours. Every arrow's colorIndex is taken modulo this length.
  final List<Color> arrowColors;

  Color arrowColor(int index) => arrowColors[index % arrowColors.length];

  Gradient get backgroundGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bgTop, bgMid, bgBottom],
        stops: const [0.0, 0.45, 1.0],
      );
}

/// Built-in themes. Two are free, four are premium exclusives.
abstract final class GameThemes {
  static const GameTheme midnight = GameTheme(
    id: 'midnight',
    name: 'Midnight',
    tagline: 'The classic deep-space board',
    isPremium: false,
    bgTop: Color(0xFF150F45),
    bgMid: Color(0xFF231866),
    bgBottom: Color(0xFF3A1D8A),
    glow: Color(0x66FF8A4C),
    boardFill: Color(0x24FFFFFF),
    boardBorder: Color(0x40FFFFFF),
    cellDot: Color(0x1AFFFFFF),
    arrowColors: [
      Color(0xFFFF6B57),
      Color(0xFFFFB23F),
      Color(0xFF2EE6A8),
      Color(0xFF38BDF8),
      Color(0xFFA78BFA),
      Color(0xFFFF5D8F),
    ],
  );

  static const GameTheme sunrise = GameTheme(
    id: 'sunrise',
    name: 'Sunrise',
    tagline: 'Warm plum and golden light',
    isPremium: false,
    bgTop: Color(0xFF2A1245),
    bgMid: Color(0xFF5B1E63),
    bgBottom: Color(0xFF9A3B5C),
    glow: Color(0x66FFD166),
    boardFill: Color(0x24FFFFFF),
    boardBorder: Color(0x40FFFFFF),
    cellDot: Color(0x1AFFFFFF),
    arrowColors: [
      Color(0xFFFFD166),
      Color(0xFFFF8A5B),
      Color(0xFFFF5D8F),
      Color(0xFFC084FC),
      Color(0xFF4ADE80),
      Color(0xFF38BDF8),
    ],
  );

  static const GameTheme ocean = GameTheme(
    id: 'ocean',
    name: 'Ocean',
    tagline: 'Cool currents of deep blue',
    isPremium: true,
    bgTop: Color(0xFF071E3D),
    bgMid: Color(0xFF0B3B66),
    bgBottom: Color(0xFF0E6B8A),
    glow: Color(0x5522D3EE),
    boardFill: Color(0x22FFFFFF),
    boardBorder: Color(0x3DFFFFFF),
    cellDot: Color(0x1AFFFFFF),
    arrowColors: [
      Color(0xFF22D3EE),
      Color(0xFF60A5FA),
      Color(0xFF34D399),
      Color(0xFFFDE047),
      Color(0xFFFB7185),
      Color(0xFFC4B5FD),
    ],
  );

  static const GameTheme forest = GameTheme(
    id: 'forest',
    name: 'Forest',
    tagline: 'Fresh greens and dappled light',
    isPremium: true,
    bgTop: Color(0xFF0B2416),
    bgMid: Color(0xFF123D26),
    bgBottom: Color(0xFF1F603C),
    glow: Color(0x554ADE80),
    boardFill: Color(0x22FFFFFF),
    boardBorder: Color(0x3DFFFFFF),
    cellDot: Color(0x1AFFFFFF),
    arrowColors: [
      Color(0xFF4ADE80),
      Color(0xFFA3E635),
      Color(0xFFFDE047),
      Color(0xFFFB923C),
      Color(0xFF38BDF8),
      Color(0xFFF472B6),
    ],
  );

  static const GameTheme sunset = GameTheme(
    id: 'sunset',
    name: 'Sunset',
    tagline: 'Violet dusk over amber hills',
    isPremium: true,
    bgTop: Color(0xFF2B0B3F),
    bgMid: Color(0xFF651B55),
    bgBottom: Color(0xFFB33B4E),
    glow: Color(0x66FFB23F),
    boardFill: Color(0x22FFFFFF),
    boardBorder: Color(0x3DFFFFFF),
    cellDot: Color(0x1AFFFFFF),
    arrowColors: [
      Color(0xFFFFB23F),
      Color(0xFFFF6B57),
      Color(0xFFFF5D8F),
      Color(0xFFF472B6),
      Color(0xFFFDE047),
      Color(0xFFA78BFA),
    ],
  );

  static const GameTheme neon = GameTheme(
    id: 'neon',
    name: 'Neon',
    tagline: 'Electric glow on velvet black',
    isPremium: true,
    bgTop: Color(0xFF05050F),
    bgMid: Color(0xFF120A2E),
    bgBottom: Color(0xFF24104D),
    glow: Color(0x4422D3EE),
    boardFill: Color(0x14FFFFFF),
    boardBorder: Color(0x3DFFFFFF),
    cellDot: Color(0x1FFFFFFF),
    arrowColors: [
      Color(0xFF00F5D4),
      Color(0xFF00BBF9),
      Color(0xFFFEE440),
      Color(0xFFF15BB5),
      Color(0xFF9B5DE5),
      Color(0xFFFF5E5B),
    ],
  );

  static const List<GameTheme> all = [midnight, sunrise, ocean, forest, sunset, neon];

  static const GameTheme fallback = midnight;

  static GameTheme byId(String id) {
    for (final theme in all) {
      if (theme.id == id) return theme;
    }
    return fallback;
  }

  static List<GameTheme> get premiumThemes => all.where((t) => t.isPremium).toList(growable: false);
}

/// Resolves the theme the player is allowed to use right now.
GameTheme resolveActiveTheme(String themeId, {required bool isPremium}) {
  final theme = GameThemes.byId(themeId);
  if (theme.isPremium && !isPremium) return GameThemes.fallback;
  return theme;
}
