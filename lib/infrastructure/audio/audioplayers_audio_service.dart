import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hexa/application/application.dart';

import 'sound_asset_registry.dart';

/// Offline `audioplayers`-backed implementation of [IAudioService] (`ADR-0010`).
///
/// Manages a bounded, asset-keyed LRU pool of [AudioPlayer] instances whose
/// [AudioPlayer.positionUpdater] is disabled so fire-and-forget SFX never
/// schedule perpetual `SchedulerBinding` frame callbacks. Each player is
/// configured once (`ReleaseMode.stop` + non-stealing game [AudioContext] on
/// native platforms) and replays its loaded asset via `stop()` + `resume()`
/// without reloading or leaking Android `SoundPoolPlayer` source entries.
final class AudioplayersAudioService implements IAudioService {
  static const int defaultNativePoolSize = 8;
  static const int defaultWebPoolSize = 4;
  static const int defaultPoolSize = kIsWeb
      ? defaultWebPoolSize
      : defaultNativePoolSize;

  static final AudioContext _nativeSfxAudioContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  final SoundAssetRegistry _assetRegistry;
  final int _poolSize;
  final AudioPlayer Function() _playerFactory;
  final List<_PlayerSlot> _slots = <_PlayerSlot>[];

  int _usageClock = 0;
  bool _sfxEnabled;
  double _sfxVolume;
  bool _disposed = false;

  AudioplayersAudioService({
    required this._assetRegistry,
    int? poolSize,
    this._sfxEnabled = true,
    double sfxVolume = AppPreferences.defaultSfxVolume,
    AudioPlayer Function()? playerFactory,
  }) : _poolSize = (poolSize ?? defaultPoolSize) < 1
           ? 1
           : (poolSize ?? defaultPoolSize),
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

    final _PlayerSlot slot;
    try {
      slot = _acquireSlot(assetPath);
    } catch (_) {
      // Degrade silently on missing plugins or platform player creation errors.
      return;
    }

    final requestGeneration = ++slot.playGeneration;
    await slot.runSerialized(() async {
      if (_disposed ||
          !_sfxEnabled ||
          _sfxVolume <= 0.0 ||
          slot.playGeneration != requestGeneration) {
        return;
      }

      try {
        final player = slot.player;
        if (!slot.configured) {
          final mode = kIsWeb ? PlayerMode.mediaPlayer : PlayerMode.lowLatency;
          await player.setPlayerMode(mode);
          await player.setReleaseMode(ReleaseMode.stop);
          if (!kIsWeb) {
            await player.setAudioContext(_nativeSfxAudioContext);
          }
          slot.configured = true;
        }

        if (_disposed ||
            !_sfxEnabled ||
            _sfxVolume <= 0.0 ||
            slot.playGeneration != requestGeneration) {
          return;
        }

        final targetVolume = _sfxVolume;
        if (slot.loadedAssetPath != assetPath) {
          final hadSource = slot.loadedAssetPath != null;
          slot.loadedAssetPath = null;
          slot.lastVolume = null;
          if (hadSource) {
            // Release prior source cleanly so Android SoundPoolPlayer removes
            // this player from urlToPlayers and Web tears down old nodes.
            await player.release();
          }
          await player.setSource(AssetSource(assetPath));
          slot.loadedAssetPath = assetPath;
          await player.setVolume(targetVolume);
          slot.lastVolume = targetVolume;
        } else {
          await player.stop();
          if (slot.lastVolume != targetVolume) {
            await player.setVolume(targetVolume);
            slot.lastVolume = targetVolume;
          }
        }

        if (_disposed ||
            !_sfxEnabled ||
            _sfxVolume <= 0.0 ||
            slot.playGeneration != requestGeneration) {
          return;
        }

        await player.resume();
      } catch (_) {
        // Degrade silently on missing plugins, Web autoplay policies, or I/O errors.
        slot.loadedAssetPath = null;
        slot.lastVolume = null;
      }
    });
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
    if (!_sfxEnabled) {
      for (final slot in _slots) {
        slot.playGeneration++;
        unawaited(slot.runSerialized(() => _safeStop(slot.player)));
      }
    }
  }

  @override
  void setSfxVolume(double volume) {
    if (!volume.isFinite) {
      return;
    }
    _sfxVolume = volume.clamp(0.0, 1.0).toDouble();
    final targetVolume = _sfxVolume;
    for (final slot in _slots) {
      unawaited(
        slot.runSerialized(() async {
          if (_disposed || slot.loadedAssetPath == null) {
            return;
          }
          await _safeSetVolume(slot.player, targetVolume);
          slot.lastVolume = targetVolume;
        }),
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final snapshot = List<_PlayerSlot>.of(_slots);
    _slots.clear();
    for (final slot in snapshot) {
      slot.playGeneration++;
      await slot.runSerialized(() async {
        try {
          await slot.player.dispose();
        } catch (_) {
          // Ignore disposal errors during teardown.
        }
      });
    }
  }

  _PlayerSlot _acquireSlot(String assetPath) {
    final tick = ++_usageClock;

    for (final slot in _slots) {
      if (slot.assignedAssetPath == assetPath) {
        slot.lastUsedTick = tick;
        return slot;
      }
    }

    if (_slots.length < _poolSize) {
      final player = _playerFactory();
      // SFX playback never observes position streams. Clearing the default
      // FramePositionUpdater prevents audioplayers from stacking perpetual
      // 60/120 Hz SchedulerBinding frame callbacks (especially in lowLatency
      // mode where onPlayerComplete never fires).
      player.positionUpdater = null;
      final slot = _PlayerSlot(player)
        ..assignedAssetPath = assetPath
        ..lastUsedTick = tick;
      _slots.add(slot);
      return slot;
    }

    var lru = _slots.first;
    for (var i = 1; i < _slots.length; i++) {
      if (_slots[i].lastUsedTick < lru.lastUsedTick) {
        lru = _slots[i];
      }
    }
    lru
      ..assignedAssetPath = assetPath
      ..lastUsedTick = tick;
    return lru;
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

final class _PlayerSlot {
  final AudioPlayer player;
  String? assignedAssetPath;
  String? loadedAssetPath;
  bool configured = false;
  double? lastVolume;
  int lastUsedTick = 0;
  int playGeneration = 0;

  Future<void> _tail = Future<void>.value();

  _PlayerSlot(this.player);

  Future<void> runSerialized(Future<void> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.catchError((Object _, StackTrace _) {});
    return next;
  }
}
