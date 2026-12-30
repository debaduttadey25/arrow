import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../game_engine/arrow_piece.dart';
import '../../game_engine/daily_challenge.dart';
import '../../game_engine/game_session.dart';
import '../../game_engine/grid_pos.dart';
import '../../game_engine/level_definition.dart';
import '../../game_engine/puzzle_solver.dart';
import '../../state/game_progress_gateway.dart';

/// Phase of a playthrough.
enum GamePhase { playing, completed, failed }

/// Why an attempt failed: daily moves/time, or campaign hearts.
enum GameFailReason { moves, time, lives }

/// Callbacks for presentation effects (sound, haptics, particles).
abstract interface class GameFeedback {
  void onEscape(ArrowPiece arrow, TapOutcome outcome);
  void onBlocked(ArrowPiece arrow, TapOutcome outcome);

  /// A waiting arrow left on its own; [step] counts from 1 within one chain.
  void onRelease(ArrowPiece arrow, int step);
  void onCompleted(int stars);
  void onFailed(GameFailReason reason);
  void onUndo(ArrowPiece? restored);
  void onHint(int arrowId);
  void onResumedWithMoves();
  void onResumedWithTime();
}

/// Silent default used in tests.
class NoopGameFeedback implements GameFeedback {
  const NoopGameFeedback();

  @override
  void onEscape(ArrowPiece arrow, TapOutcome outcome) {}
  @override
  void onBlocked(ArrowPiece arrow, TapOutcome outcome) {}
  @override
  void onRelease(ArrowPiece arrow, int step) {}
  @override
  void onCompleted(int stars) {}
  @override
  void onFailed(GameFailReason reason) {}
  @override
  void onUndo(ArrowPiece? restored) {}
  @override
  void onHint(int arrowId) {}
  @override
  void onResumedWithMoves() {}
  @override
  void onResumedWithTime() {}
}

/// Result of asking for a hint.
class HintResult {
  const HintResult._(this.kind, [this.arrowId]);

  /// A new hint was shown (and a hint token was spent).
  const HintResult.shown(int arrowId) : this._(HintResultKind.shown, arrowId);

  /// The already highlighted arrow is still available; nothing was spent.
  const HintResult.alreadyShown(int arrowId) : this._(HintResultKind.alreadyShown, arrowId);

  /// The player has no hints left.
  const HintResult.noHints() : this._(HintResultKind.noHints);

  /// The game is paused, finished or otherwise not accepting input.
  const HintResult.notAvailable() : this._(HintResultKind.notAvailable);

  final HintResultKind kind;
  final int? arrowId;

  bool get hasArrow => kind == HintResultKind.shown || kind == HintResultKind.alreadyShown;
}

enum HintResultKind { shown, alreadyShown, noHints, notAvailable }

/// Final numbers for a completed campaign level.
class CampaignCompletion {
  const CampaignCompletion({
    required this.stars,
    required this.movesUsed,
    required this.timeSeconds,
    required this.coinsAwarded,
    required this.firstCompletion,
    required this.newBestStars,
    required this.newBestTime,
    required this.previousBestStars,
    required this.totalStars,
  });

  final int stars;
  final int movesUsed;
  final int timeSeconds;
  final int coinsAwarded;
  final bool firstCompletion;
  final bool newBestStars;
  final bool newBestTime;
  final int previousBestStars;
  final int totalStars;
}

/// Final numbers for a completed daily challenge.
class DailyCompletion {
  const DailyCompletion({
    required this.stars,
    required this.movesUsed,
    required this.timeSeconds,
    required this.baseCoins,
    required this.starBonus,
    required this.streakBonus,
    required this.coinsAwarded,
    required this.newStreak,
    required this.alreadyRewarded,
  });

  final int stars;
  final int movesUsed;
  final int timeSeconds;

  /// Base reward for the day (without the star bonus).
  final int baseCoins;
  final int starBonus;
  final int streakBonus;

  /// Total coins added to the wallet by this run (0 when already rewarded).
  final int coinsAwarded;
  final int newStreak;
  final bool alreadyRewarded;
}

/// UI-free controller for one playthrough of a campaign level or a daily
/// challenge. Owns the [GameSession], the clock, rewards and stats.
class GameController extends ChangeNotifier {
  GameController._({
    required this.session,
    required this.gateway,
    required this.clock,
    required this.feedback,
    required this.tickInterval,
    this.level,
    this.challenge,
  }) {
    _accSeconds = 0;
    _resumeClock();
  }

  /// Campaign level: relaxing, untimed, no move limit.
  factory GameController.campaign({
    required LevelDefinition level,
    required GameProgressGateway gateway,
    required DateTime Function() clock,
    GameFeedback feedback = const NoopGameFeedback(),
    Duration tickInterval = const Duration(milliseconds: 250),
  }) {
    final session = _campaignSession(level);
    return GameController._(
      session: session,
      gateway: gateway,
      clock: clock,
      feedback: feedback,
      tickInterval: tickInterval,
      level: level,
    );
  }

  /// Hearts per campaign attempt.
  static const int campaignLives = 3;

  /// Daily challenge: move limit + countdown timer.
  factory GameController.daily({
    required DailyChallenge challenge,
    required GameProgressGateway gateway,
    required DateTime Function() clock,
    GameFeedback feedback = const NoopGameFeedback(),
    Duration tickInterval = const Duration(milliseconds: 250),
  }) {
    final session = _dailySession(challenge);
    return GameController._(
      session: session,
      gateway: gateway,
      clock: clock,
      feedback: feedback,
      tickInterval: tickInterval,
      challenge: challenge,
    );
  }

  static GameSession _dailySession(DailyChallenge challenge) => GameSession(
        puzzle: challenge.puzzle,
        mode: GameMode.daily,
        moveLimit: challenge.moveLimit,
        timeLimitSeconds: challenge.timeLimitSeconds,
        preferredSolution: challenge.solution,
      );

  final GameProgressGateway gateway;
  final DateTime Function() clock;
  final Duration tickInterval;
  final LevelDefinition? level;
  final DailyChallenge? challenge;

  /// Presentation hook; the screen swaps this in when it mounts.
  GameFeedback feedback;

  GameSession session;

  GamePhase _phase = GamePhase.playing;
  GamePhase get phase => _phase;

  GameFailReason? _failReason;
  GameFailReason? get failReason => _failReason;

  bool _paused = false;
  bool get isPaused => _paused;

  int _accSeconds = 0;
  DateTime? _runningSince;
  Timer? _timer;
  bool _disposed = false;

  int _elapsed = 0;
  int _extraTime = 0;

  int? _hintArrowId;
  int? get hintArrowId => _hintArrowId;

  /// Arrows tapped while blocked. They stay red and leave on their own as soon
  /// as their path clears.
  final Set<int> _waiting = {};
  Set<int> get waitingArrowIds => Set<int>.unmodifiable(_waiting);

  int _escapeSerial = 0;
  int get escapeSerial => _escapeSerial;

  int _blockSerial = 0;
  int get blockSerial => _blockSerial;

  CampaignCompletion? _campaignResult;
  CampaignCompletion? get campaignResult => _campaignResult;

  DailyCompletion? _dailyResult;
  DailyCompletion? get dailyResult => _dailyResult;

  bool get isDaily => challenge != null;

  /// Total seconds spent actively playing (pauses excluded).
  int get elapsedSeconds => _elapsed;

  /// Displayed clock: counts up in campaign mode, counts down in daily mode.
  int get displaySeconds {
    if (isDaily) return math.max(0, challenge!.timeLimitSeconds + _extraTime - _elapsed);
    return _elapsed;
  }

  int get timeLeftSeconds => isDaily ? displaySeconds : 0;

  int get totalTimeBudget => isDaily ? challenge!.timeLimitSeconds + _extraTime : 0;

  /// Remaining moves in move-limited modes, null otherwise.
  int? get movesLeft => session.movesLeft;
  int get moveLimit => session.moveLimit ?? 0;

  bool get isPlaying => _phase == GamePhase.playing && !_paused;

  // --- Clock -------------------------------------------------------------------

  void _resumeClock() {
    if (_disposed || _runningSince != null || _phase != GamePhase.playing || _paused) return;
    _runningSince = clock();
    _timer ??= Timer.periodic(tickInterval, (_) => _onTick());
  }

  void _pauseClock() {
    _syncElapsed();
    _runningSince = null;
    _timer?.cancel();
    _timer = null;
  }

  void _syncElapsed() {
    final since = _runningSince;
    if (since == null) return;
    final whole = clock().difference(since).inSeconds;
    if (whole > 0) {
      _accSeconds += whole;
      _runningSince = since.add(Duration(seconds: whole));
    }
    _elapsed = _accSeconds;
  }

  void _onTick() {
    if (_disposed || _phase != GamePhase.playing || _paused) return;
    final before = displaySeconds;
    _syncElapsed();
    if (isDaily && displaySeconds <= 0) {
      _elapsed = challenge!.timeLimitSeconds + _extraTime;
      _fail(GameFailReason.time);
      return;
    }
    if (displaySeconds != before) notifyListeners();
  }

  /// Pauses gameplay (pause overlay or app moved to background).
  void pause() {
    if (_phase != GamePhase.playing || _paused) return;
    _pauseClock();
    _paused = true;
    notifyListeners();
  }

  void resume() {
    if (!_paused || _phase != GamePhase.playing) return;
    _paused = false;
    _resumeClock();
    notifyListeners();
  }

  // --- Gameplay actions ----------------------------------------------------------

  TapOutcome tapCell(GridPos cell) {
    if (_phase != GamePhase.playing || _paused) return const TapOutcome(status: TapStatus.invalid);
    final arrow = session.puzzle.arrowAt(cell);
    if (arrow != null && _waiting.contains(arrow.id)) {
      // Already queued: nudge it again without charging a second heart or move.
      final repeat = TapOutcome(
        status: TapStatus.blocked,
        arrowId: arrow.id,
        blockerId: session.puzzle.firstBlocker(arrow),
        movesLeft: session.movesLeft,
      );
      _blockSerial++;
      feedback.onBlocked(arrow, repeat);
      return repeat;
    }
    final outcome = session.tapCell(cell);
    switch (outcome.status) {
      case TapStatus.escaped:
        if (_hintArrowId == outcome.arrowId) _hintArrowId = null;
        _escapeSerial++;
        _syncElapsed();
        feedback.onEscape(arrow!, outcome);
        _releaseWaiting();
        if (session.isComplete) {
          _complete();
        } else if (session.isFailed) {
          _fail(GameFailReason.moves);
        }
      case TapStatus.blocked:
        _blockSerial++;
        _waiting.add(outcome.arrowId!);
        _syncElapsed();
        if (outcome.failed) {
          _fail(isDaily ? GameFailReason.moves : GameFailReason.lives);
        }
        feedback.onBlocked(arrow!, outcome);
      case TapStatus.invalid:
        return outcome;
      case TapStatus.finished:
        return outcome;
    }
    notifyListeners();
    return outcome;
  }

  void _releaseWaiting() {
    var step = 0;
    while (true) {
      final id = _waiting.where(session.puzzle.isFree).firstOrNull;
      if (id == null) return;
      _waiting.remove(id);
      final arrow = session.puzzle.arrowById(id)!;
      if (!session.releaseArrow(id)) continue;
      if (_hintArrowId == id) _hintArrowId = null;
      feedback.onRelease(arrow, ++step);
    }
  }

  bool undo() {
    if (_phase != GamePhase.playing || _paused) return false;
    if (!session.canUndo) return false;
    final before = session.puzzle.arrows.map((a) => a.id).toSet();
    if (!session.undo()) return false;
    final restored = session.puzzle.arrows.where((a) => !before.contains(a.id)).firstOrNull;
    gateway.recordUndo();
    _hintArrowId = null;
    notifyListeners();
    feedback.onUndo(restored);
    return true;
  }

  HintResult requestHint() {
    if (_phase != GamePhase.playing || _paused) return const HintResult.notAvailable();
    final existing = _hintArrowId;
    if (existing != null && session.puzzle.isFree(existing)) {
      return HintResult.alreadyShown(existing);
    }
    if (!gateway.consumeHint()) return const HintResult.noHints();
    final id = session.requestHint();
    if (id == null) return const HintResult.notAvailable();
    _hintArrowId = id;
    notifyListeners();
    feedback.onHint(id);
    return HintResult.shown(id);
  }

  void clearHint() {
    if (_hintArrowId == null) return;
    _hintArrowId = null;
    notifyListeners();
  }

  void restart() {
    _pauseClock();
    session = isDaily ? _dailySession(challenge!) : GameController._campaignSession(level!);
    _phase = GamePhase.playing;
    _failReason = null;
    _paused = false;
    _accSeconds = 0;
    _elapsed = 0;
    _extraTime = 0;
    _runningSince = null;
    _hintArrowId = null;
    _waiting.clear();
    _campaignResult = null;
    _dailyResult = null;
    _resumeClock();
    notifyListeners();
  }

  static GameSession _campaignSession(LevelDefinition level) => GameSession(
        puzzle: level.puzzle,
        mode: GameMode.classic,
        mistakeLimit: campaignLives,
        preferredSolution: PuzzleSolver.solve(level.puzzle).order,
      );

  // --- Continue options ------------------------------------------------------------

  /// Restores one heart after a campaign level ran out of them.
  bool continueWithExtraLife() {
    if (_phase != GamePhase.failed || isDaily) return false;
    session.addLives(1);
    _resumeAfterContinue();
    feedback.onResumedWithMoves();
    notifyListeners();
    return true;
  }

  /// Adds [RewardRules.continueMoveBonus] moves after a move-limit failure
  /// (or after a time failure when moves were also exhausted).
  bool continueWithExtraMoves({int moves = 3}) {
    if (_phase != GamePhase.failed || !isDaily) return false;
    final timeLeft = challenge!.timeLimitSeconds + _extraTime - _elapsed;
    if (timeLeft <= 0) {
      // Both resources are gone: top the clock up just enough to keep playing.
      _extraTime += 30;
    }
    session.addMoves(moves);
    _resumeAfterContinue();
    feedback.onResumedWithMoves();
    notifyListeners();
    return true;
  }

  /// Adds 30 seconds after a time failure (or after a move failure when the
  /// clock was already empty).
  bool continueWithExtraTime({int seconds = 30, int emergencyMoves = 3}) {
    if (_phase != GamePhase.failed || !isDaily) return false;
    _extraTime += seconds;
    if ((session.movesLeft ?? 1) <= 0) {
      session.addMoves(emergencyMoves);
    }
    _resumeAfterContinue();
    feedback.onResumedWithTime();
    notifyListeners();
    return true;
  }

  void _resumeAfterContinue() {
    _phase = GamePhase.playing;
    _failReason = null;
    _paused = false;
    _runningSince = null;
    _resumeClock();
  }

  // --- Finishing -------------------------------------------------------------------

  void _complete() {
    _pauseClock();
    _syncElapsed();
    _phase = GamePhase.completed;
    final stars = session.computeStars();
    final time = _elapsed;
    gateway.recordPlayStats(taps: session.movesUsed, seconds: time);
    if (isDaily) {
      final c = challenge!;
      final applied = gateway.applyDailyResult(
        dateKey: c.dateKey,
        stars: stars,
        movesUsed: session.movesUsed,
        timeSeconds: time,
        baseCoins: c.coinsForStars(stars),
      );
      _dailyResult = DailyCompletion(
        stars: stars,
        movesUsed: session.movesUsed,
        timeSeconds: time,
        baseCoins: c.baseCoinReward,
        starBonus: stars * 25,
        streakBonus: applied.streakBonus,
        coinsAwarded: applied.coinsAwarded,
        newStreak: applied.newStreak,
        alreadyRewarded: applied.alreadyRewarded,
      );
    } else {
      final l = level!;
      final outcome = gateway.completeLevel(
        levelId: l.id,
        stars: stars,
        moves: session.movesUsed,
        timeMs: time * 1000,
        arrowCount: l.arrowCount,
        difficulty: l.difficulty,
      );
      _campaignResult = CampaignCompletion(
        stars: stars,
        movesUsed: session.movesUsed,
        timeSeconds: time,
        coinsAwarded: outcome.coinsAwarded,
        firstCompletion: outcome.firstCompletion,
        newBestStars: outcome.newBestStars,
        newBestTime: outcome.newBestTime,
        previousBestStars: outcome.previousBestStars,
        totalStars: outcome.totalStarsAfter,
      );
    }
    feedback.onCompleted(stars);
  }

  void _fail(GameFailReason reason) {
    _pauseClock();
    _syncElapsed();
    _phase = GamePhase.failed;
    _failReason = reason;
    // A move-limit failure with an empty clock is really a time failure.
    if (reason == GameFailReason.moves && challenge != null && challenge!.timeLimitSeconds + _extraTime - _elapsed <= 0) {
      _failReason = GameFailReason.time;
    }
    gateway.recordPlayStats(taps: session.movesUsed, seconds: _elapsed);
    if (isDaily) gateway.recordDailyFailure(challenge!.dateKey);
    feedback.onFailed(_failReason!);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
