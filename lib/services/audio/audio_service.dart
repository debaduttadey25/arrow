import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Every sound effect shipped with the game.
enum Sfx {
  click,
  tap,
  escape,
  error,
  levelComplete,
  star,
  coin,
  hint,
  undo,
  unlock,
}

extension SfxAsset on Sfx {
  String get assetPath => switch (this) {
        Sfx.click => 'audio/sfx_click.wav',
        Sfx.tap => 'audio/sfx_tap.wav',
        Sfx.escape => 'audio/sfx_escape.wav',
        Sfx.error => 'audio/sfx_error.wav',
        Sfx.levelComplete => 'audio/sfx_level_complete.wav',
        Sfx.star => 'audio/sfx_star.wav',
        Sfx.coin => 'audio/sfx_coin.wav',
        Sfx.hint => 'audio/sfx_hint.wav',
        Sfx.undo => 'audio/sfx_undo.wav',
        Sfx.unlock => 'audio/sfx_unlock.wav',
      };
}

/// Sound effects and background music.
abstract interface class AudioService {
  Future<void> init();

  Future<void> playSfx(Sfx sfx);

  void setSfxEnabled(bool enabled);

  /// Enables/disables and starts/stops the looping background music.
  void setMusicEnabled(bool enabled);

  /// Pauses music while the app is in the background.
  Future<void> handleAppBackgrounded();

  /// Resumes music when the app returns to the foreground.
  Future<void> handleAppResumed();

  Future<void> dispose();
}

/// [AudioService] backed by `audioplayers`.
///
/// Music uses the media player (streamed from the APK asset, looped). Short
/// effects use a small pool of low-latency players so rapid taps overlap
/// cleanly without allocating a new native player per sound.
class AudioPlayersService implements AudioService {
  AudioPlayersService({this.sfxVolume = 0.9, this.musicVolume = 0.38, this.sfxPoolSize = 3});

  static const String musicAsset = 'audio/music_main.wav';

  final double sfxVolume;
  final double musicVolume;
  final int sfxPoolSize;

  final List<AudioPlayer> _sfxPool = [];
  AudioPlayer? _music;
  int _nextSfx = 0;
  bool _sfxEnabled = true;
  bool _musicEnabled = true;
  bool _musicStarted = false;
  bool _background = false;
  bool _initialized = false;
  bool _disposed = false;

  bool get isInitialized => _initialized;

  @override
  Future<void> init() async {
    if (_initialized || _disposed) return;
    try {
      for (var i = 0; i < sfxPoolSize; i++) {
        final player = AudioPlayer(playerId: 'arrow_escape_sfx_$i');
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        _sfxPool.add(player);
      }
      final music = AudioPlayer(playerId: 'arrow_escape_music');
      await music.setPlayerMode(PlayerMode.mediaPlayer);
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setVolume(musicVolume);
      _music = music;
      _initialized = true;
      await _syncMusic(startIfNeeded: true);
    } catch (error) {
      debugPrint('ArrowEscape: audio init failed ($error)');
    }
  }

  @override
  Future<void> playSfx(Sfx sfx) async {
    if (!_initialized || !_sfxEnabled || _sfxPool.isEmpty) return;
    try {
      final player = _sfxPool[_nextSfx % _sfxPool.length];
      _nextSfx++;
      await player.stop();
      await player.play(AssetSource(sfx.assetPath), volume: sfxVolume);
    } catch (error) {
      debugPrint('ArrowEscape: could not play ${sfx.name} ($error)');
    }
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
  }

  @override
  void setMusicEnabled(bool enabled) {
    _musicEnabled = enabled;
    unawaited(_syncMusic());
  }

  Future<void> _syncMusic({bool startIfNeeded = false}) async {
    final music = _music;
    if (!_initialized || music == null) return;
    try {
      final shouldPlay = _musicEnabled && !_background;
      if (shouldPlay) {
        if (!_musicStarted || startIfNeeded) {
          await music.stop();
          await music.play(AssetSource(musicAsset), volume: musicVolume);
          _musicStarted = true;
        } else {
          await music.resume();
        }
      } else if (_musicStarted) {
        await music.pause();
      }
    } catch (error) {
      debugPrint('ArrowEscape: music playback issue ($error)');
    }
  }

  @override
  Future<void> handleAppBackgrounded() async {
    _background = true;
    try {
      if (_musicStarted) await _music?.pause();
    } catch (_) {}
  }

  @override
  Future<void> handleAppResumed() async {
    _background = false;
    await _syncMusic();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final player in _sfxPool) {
      try {
        await player.dispose();
      } catch (_) {}
    }
    _sfxPool.clear();
    try {
      await _music?.dispose();
    } catch (_) {}
    _music = null;
  }
}

/// Silent implementation for tests and platforms without audio support.
class SilentAudioService implements AudioService {
  final List<Sfx> played = [];
  bool sfxEnabled = true;
  bool musicEnabled = true;

  @override
  Future<void> init() async {}

  @override
  Future<void> playSfx(Sfx sfx) async {
    if (sfxEnabled) played.add(sfx);
  }

  @override
  void setSfxEnabled(bool enabled) {
    sfxEnabled = enabled;
  }

  @override
  void setMusicEnabled(bool enabled) {
    musicEnabled = enabled;
  }

  @override
  Future<void> handleAppBackgrounded() async {}

  @override
  Future<void> handleAppResumed() async {}

  @override
  Future<void> dispose() async {}
}
