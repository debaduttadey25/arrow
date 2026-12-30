import 'puzzle.dart';
import 'grid_pos.dart';

/// The game mode a session belongs to.
enum GameMode {
  /// Standard campaign levels. Relaxing: no move or time limit.
  classic,

  /// Daily challenge: move limit and countdown timer, one attempt per day.
  daily,
}

/// Result of tapping an arrow.
enum TapStatus {
  /// The arrow escaped the board.
  escaped,

  /// The arrow's path was blocked; nothing was removed.
  blocked,

  /// The tap did not hit an arrow on the board.
  invalid,

  /// The session has already ended (completed or failed).
  finished,
}

/// Detailed outcome of a tap.
class TapOutcome {
  const TapOutcome({
    required this.status,
    this.arrowId,
    this.blockerId,
    this.completed = false,
    this.failed = false,
    this.movesLeft,
  });

  final TapStatus status;
  final int? arrowId;

  /// The first arrow blocking the tapped arrow (only for [TapStatus.blocked]).
  final int? blockerId;

  final bool completed;
  final bool failed;

  /// Remaining moves in move-limited modes, null otherwise.
  final int? movesLeft;

  bool get escaped => status == TapStatus.escaped;
  bool get blocked => status == TapStatus.blocked;

  @override
  String toString() => 'TapOutcome($status, arrow: $arrowId, blocker: $blockerId, completed: $completed, failed: $failed)';
}

/// Mutable rules engine for one playthrough of a puzzle. Pure Dart, no UI.
class GameSession {
  GameSession({
    required Puzzle puzzle,
    this.mode = GameMode.classic,
    this.moveLimit,
    this.timeLimitSeconds,
    this.mistakeLimit,
    List<int>? preferredSolution,
  })  : initialPuzzle = puzzle,
        _current = puzzle,
        preferredSolution = preferredSolution == null ? null : List<int>.unmodifiable(preferredSolution);

  final Puzzle initialPuzzle;
  final GameMode mode;

  /// Maximum number of taps (successful or blocked) before the session fails.
  int? moveLimit;

  /// Countdown budget for timed modes.
  final int? timeLimitSeconds;

  /// A known full solution, used only to make hints follow a reliable order.
  final List<int>? preferredSolution;

  /// Blocked taps allowed before the session fails (the campaign hearts).
  int? mistakeLimit;

  Puzzle _current;
  final List<int> _removedOrder = [];

  /// Arrows removed by [releaseArrow]; undo takes them back with the tap that
  /// freed them.
  final Set<int> _autoReleased = {};

  int _movesUsed = 0;
  int _blockedTaps = 0;
  int _hintsUsed = 0;
  int _undosUsed = 0;

  Puzzle get puzzle => _current;
  List<int> get removedOrder => List<int>.unmodifiable(_removedOrder);

  /// Every tap on an arrow that still exists (escaped or blocked).
  int get movesUsed => _movesUsed;

  /// Number of arrows removed so far.
  int get escapes => _removedOrder.length;

  int get arrowsRemaining => _current.arrows.length;
  int get totalArrows => initialPuzzle.arrows.length;

  int get blockedTaps => _blockedTaps;
  int get hintsUsed => _hintsUsed;
  int get undosUsed => _undosUsed;

  bool get isComplete => _current.isEmpty;

  int? get movesLeft => moveLimit == null ? null : (moveLimit! - _movesUsed).clamp(0, moveLimit!);

  /// Hearts remaining, or null when mistakes are unlimited.
  int? get livesLeft => mistakeLimit == null ? null : (mistakeLimit! - _blockedTaps).clamp(0, mistakeLimit!);

  bool get isFailed =>
      !isComplete &&
      ((moveLimit != null && _movesUsed >= moveLimit!) || (mistakeLimit != null && _blockedTaps >= mistakeLimit!));

  /// Gives back hearts after a fail.
  void addLives(int extra) {
    if (extra <= 0 || mistakeLimit == null) return;
    mistakeLimit = mistakeLimit! + extra;
  }

  /// Grants extra moves (used by the "+3 moves" continue option after a fail).
  void addMoves(int extra) {
    if (extra <= 0) return;
    moveLimit = (moveLimit ?? 0) + extra;
  }

  bool get isFinished => isComplete || isFailed;

  bool get canUndo => _removedOrder.isNotEmpty && !isComplete;

  double get completionRatio =>
      totalArrows == 0 ? 1 : escapes / totalArrows;

  Set<int> get freeArrowIds => _current.freeArrowIds();

  /// Processes a tap on [cell].
  TapOutcome tapCell(GridPos cell) {
    final id = _current.arrowIdAt(cell);
    if (id == null) {
      return const TapOutcome(status: TapStatus.invalid);
    }
    return tapArrow(id);
  }

  /// Processes a tap on the arrow with [arrowId].
  TapOutcome tapArrow(int arrowId) {
    if (isFinished) {
      return TapOutcome(status: TapStatus.finished, completed: isComplete, failed: isFailed, movesLeft: movesLeft);
    }
    final arrow = _current.arrowById(arrowId);
    if (arrow == null) {
      return TapOutcome(status: TapStatus.invalid, movesLeft: movesLeft);
    }

    _movesUsed++;
    final blocker = _current.firstBlocker(arrow);
    if (blocker != null) {
      _blockedTaps++;
      return TapOutcome(
        status: TapStatus.blocked,
        arrowId: arrowId,
        blockerId: blocker,
        failed: isFailed,
        movesLeft: movesLeft,
      );
    }

    _current = _current.withoutArrow(arrowId);
    _removedOrder.add(arrowId);
    return TapOutcome(
      status: TapStatus.escaped,
      arrowId: arrowId,
      completed: isComplete,
      failed: false,
      movesLeft: movesLeft,
    );
  }

  /// Removes a previously blocked arrow once its path is clear. The tap that
  /// queued it already paid the move, so none is consumed here.
  bool releaseArrow(int arrowId) {
    final arrow = _current.arrowById(arrowId);
    if (arrow == null || _current.firstBlocker(arrow) != null) return false;
    _current = _current.withoutArrow(arrowId);
    _removedOrder.add(arrowId);
    _autoReleased.add(arrowId);
    return true;
  }

  /// Takes back the most recent escape. Restores the arrow and refunds the
  /// move it consumed. Blocked taps and used hints are not refunded.
  bool undo() {
    if (!canUndo) return false;
    while (_removedOrder.isNotEmpty && _autoReleased.remove(_removedOrder.last)) {
      _removedOrder.removeLast();
    }
    if (_removedOrder.isNotEmpty) _removedOrder.removeLast();
    _current = initialPuzzle.withoutIds(_removedOrder.toSet());
    if (_movesUsed > 0) _movesUsed--;
    _undosUsed++;
    return true;
  }

  /// Picks an escapable arrow to highlight as a hint. The returned arrow is
  /// still on the board; tapping it removes it normally. Increments
  /// [hintsUsed]. Returns null if the game is over.
  int? requestHint() {
    if (isFinished) return null;
    final free = _current.freeArrowIds();
    if (free.isEmpty) return null;
    int chosen = free.reduce((a, b) => a < b ? a : b);
    final preferred = preferredSolution;
    if (preferred != null) {
      for (final id in preferred) {
        if (free.contains(id)) {
          chosen = id;
          break;
        }
      }
    }
    _hintsUsed++;
    return chosen;
  }

  /// Star rating for the current result: 3 stars when no hint was used and at
  /// most 2 taps were blocked, 2 stars when at most one hint was used, and 1
  /// star for any completed level. Only meaningful once [isComplete].
  int computeStars() {
    if (!isComplete) return 0;
    if (_hintsUsed == 0 && _blockedTaps <= 2) return 3;
    if (_hintsUsed <= 1) return 2;
    return 1;
  }
}
