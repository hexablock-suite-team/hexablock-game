import '../audio/sound_cue.dart';

/// Pure-Dart application port for offline SFX playback and volume/mute control
/// (`ADR-0010`, `RF-008`, `BR-G1`).
///
/// Implementations in `lib/infrastructure/audio/` must degrade safely on Web or
/// playback/asset errors without throwing to callers.
abstract interface class IAudioService {
  bool get sfxEnabled;

  double get sfxVolume;

  /// Plays [cue] if SFX is enabled and [sfxVolume] is greater than zero.
  Future<void> play(SoundCue cue);

  /// Enables or mutes SFX playback immediately.
  void setSfxEnabled(bool enabled);

  /// Updates the active SFX playback volume (clamped to `0.0..1.0`).
  void setSfxVolume(double volume);

  /// Releases any underlying platform audio resources.
  Future<void> dispose();
}

/// Non-throwing convenience playback helpers for [IAudioService] callers.
extension SafeAudioPlayback on IAudioService {
  /// Plays [cue], absorbing any unexpected error so audio failures never
  /// disrupt gameplay or UI interactions.
  Future<void> playSafely(SoundCue cue) async {
    try {
      await play(cue);
    } catch (_) {
      // Audio playback errors must not propagate out of callers.
    }
  }
}
