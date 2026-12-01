import 'dart:async';

import 'package:hexa/domain/domain.dart';

import '../ports/audio_service.dart';
import 'engine_sound_mapper.dart';
import 'sound_cue.dart';
import 'sound_event_mapper.dart';
import 'sound_event_mapper_registry.dart';

/// Optional lifecycle contract for [IGameObserver]s that hold queued timers,
/// microtasks, or subscriptions that should be torn down with a [RunningGame].
abstract interface class IDisposableGameObserver implements IGameObserver {
  void dispose();
}

/// Variant-agnostic [IGameObserver] that coalesces synchronous domain events
/// emitted during a single turn tick via [scheduleMicrotask], maps them through
/// [EngineSoundMapper] and an optional [ISoundEventMapper] looked up by
/// [gameId], and plays each resulting [SoundCue] via [IAudioService]
/// (`ADR-0010`).
///
/// Missing variant mappers and playback/mapping errors degrade silently without
/// disrupting gameplay. Calling [dispose] cancels any queued microtask batch
/// and ignores subsequent events.
final class AudioGameObserver implements IDisposableGameObserver {
  final String gameId;
  final IAudioService _audioService;
  final SoundEventMapperRegistry? _mapperRegistry;
  final ISoundEventMapper _engineMapper;

  final List<IDomainEvent> _pendingEvents = <IDomainEvent>[];
  bool _flushScheduled = false;
  bool _disposed = false;

  AudioGameObserver({
    required this.gameId,
    required IAudioService audioService,
    SoundEventMapperRegistry? mapperRegistry,
    ISoundEventMapper engineMapper = const EngineSoundMapper(),
  }) : _audioService = audioService,
       _mapperRegistry = mapperRegistry,
       _engineMapper = engineMapper;

  bool get isDisposed => _disposed;

  @override
  void onEvent(IDomainEvent event) {
    if (_disposed) {
      return;
    }
    _pendingEvents.add(event);
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_flush);
    }
  }

  /// Cancels any pending microtask batch and ignores future [onEvent] calls.
  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _flushScheduled = false;
    _pendingEvents.clear();
  }

  void _flush() {
    _flushScheduled = false;
    if (_disposed || _pendingEvents.isEmpty) {
      _pendingEvents.clear();
      return;
    }

    final batch = List<IDomainEvent>.unmodifiable(_pendingEvents);
    _pendingEvents.clear();

    final cues = <SoundCue>[];
    final variantMapper = _mapperRegistry?.tryGet(gameId);
    if (variantMapper != null) {
      try {
        cues.addAll(variantMapper.map(batch));
      } catch (_) {
        // Degrade silently when a variant mapper fails.
      }
    }

    try {
      cues.addAll(_engineMapper.map(batch));
    } catch (_) {
      // Degrade silently on unexpected mapping errors.
    }

    for (final cue in cues) {
      unawaited(_safePlay(cue));
    }
  }

  Future<void> _safePlay(SoundCue cue) async {
    try {
      await _audioService.play(cue);
    } catch (_) {
      // Audio playback errors must never propagate out of an observer.
    }
  }
}
