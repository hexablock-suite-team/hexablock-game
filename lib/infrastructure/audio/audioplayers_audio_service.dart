import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hexa/application/application.dart';

import 'sound_asset_registry.dart';

/// Offline `audioplayers`-backed implementation of [IAudioService] (`ADR-0010`).
///
/// Uses a small lazy round-robin pool of low-latency [AudioPlayer] instances so
/// rapid UI taps and gameplay cues do not cut each other off, while degrading
/// silently on missing asset registrations, Web audio restrictions, or
/// platform playback errors.
final class AudioplayersAudioService implements IAudioService {
  static const int defaultPoolSize = 4;

  final SoundAssetRegistry _assetRegistry;
  final int _poolSize;
  final AudioPlayer Function() _playerFactory;
  final List<AudioPlayer> _players = <AudioPlayer>[];

  int _nextPlayerIndex = 0;
  bool _sfxEnabled;
  double _sfxVolume;
  bool _disposed = false;

  AudioplayersAudioService({
    required SoundAssetRegistry assetRegistry,
    int poolSize = defaultPoolSize,
    bool sfxEnabled = true,
    double sfxVolume = AppPreferences.defaultSfxVolume,
    AudioPlayer Function()? playerFactory,
  }) : _assetRegistry = assetRegistry,
       _poolSize = poolSize < 1 ? 1 : poolSize,
       _sfxEnabled = sfxEnabled,
       _sfxVolume = sfxVolume.isFinite
           ? sfxVolume.clamp(0.0, 1.0).toDouble()
           : AppPreferences.defaultSfxVolume,
       _playerFactory = playerFactory ?? AudioPlayer.new;

  @override
  bool get sfxEnabled => _sfxEnabled;

  @override
  double get sfxVolume => _sfxVolume;

  @override
  Future<void> play(SoundCue cue) async {
    if (_disposed || !_sfxEnabled || _sfxVolume <= 0.0) {
      return;
    }

    final rawPath = _assetRegistry.tryGet(cue);
    if (rawPath == null || rawPath.isEmpty) {
      return;
    }

    final assetPath = rawPath.startsWith('assets/')
        ? rawPath.substring('assets/'.length)
        : rawPath;

    try {
      final player = _acquirePlayer();
      final mode = kIsWeb ? PlayerMode.mediaPlayer : PlayerMode.lowLatency;
      await player.play(
        AssetSource(assetPath),
        volume: _sfxVolume,
        mode: mode,
      );
    } catch (_) {
      // Degrade silently on missing plugins, Web autoplay policies, or I/O errors.
    }
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
    if (!_sfxEnabled) {
      for (final player in _players) {
        unawaited(_safeStop(player));
      }
    }
  }

  @override
  void setSfxVolume(double volume) {
    if (!volume.isFinite) {
      return;
    }
    _sfxVolume = volume.clamp(0.0, 1.0).toDouble();
    for (final player in _players) {
      unawaited(_safeSetVolume(player, _sfxVolume));
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final snapshot = List<AudioPlayer>.of(_players);
    _players.clear();
    for (final player in snapshot) {
      try {
        await player.dispose();
      } catch (_) {
        // Ignore disposal errors during teardown.
      }
    }
  }

  AudioPlayer _acquirePlayer() {
    if (_players.length < _poolSize) {
      final player = _playerFactory();
      _players.add(player);
      return player;
    }
    final player = _players[_nextPlayerIndex];
    _nextPlayerIndex = (_nextPlayerIndex + 1) % _players.length;
    return player;
  }

  Future<void> _safeStop(AudioPlayer player) async {
    try {
      await player.stop();
    } catch (_) {
      // Ignore platform stop errors.
    }
  }

  Future<void> _safeSetVolume(AudioPlayer player, double volume) async {
    try {
      await player.setVolume(volume);
    } catch (_) {
      // Ignore platform volume errors.
    }
  }
}
