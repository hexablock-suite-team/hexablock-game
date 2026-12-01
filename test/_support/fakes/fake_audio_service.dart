import 'package:hexa/application/audio/sound_cue.dart';
import 'package:hexa/application/ports/audio_service.dart';
import 'package:hexa/application/preferences/app_preferences.dart';

/// Deterministic in-memory [IAudioService] fake for pure-Dart and widget tests
/// (`ADR-0004`, `ADR-0010`).
final class FakeAudioService implements IAudioService {
  final List<SoundCue> _playedCues = <SoundCue>[];
  final List<SoundCue> _attemptedCues = <SoundCue>[];
  bool _sfxEnabled;
  double _sfxVolume;
  bool disposed = false;

  FakeAudioService({
    bool sfxEnabled = true,
    double sfxVolume = AppPreferences.defaultSfxVolume,
  }) : _sfxEnabled = sfxEnabled,
       _sfxVolume = sfxVolume.isFinite
           ? sfxVolume.clamp(0.0, 1.0).toDouble()
           : AppPreferences.defaultSfxVolume;

  @override
  bool get sfxEnabled => _sfxEnabled;

  @override
  double get sfxVolume => _sfxVolume;

  /// Cues actually played while SFX was enabled and volume > 0.
  List<SoundCue> get playedCues => List<SoundCue>.unmodifiable(_playedCues);

  /// Every cue passed to [play], regardless of mute/volume state.
  List<SoundCue> get attemptedCues =>
      List<SoundCue>.unmodifiable(_attemptedCues);

  void clear() {
    _playedCues.clear();
    _attemptedCues.clear();
  }

  @override
  Future<void> play(SoundCue cue) async {
    _attemptedCues.add(cue);
    if (!_sfxEnabled || _sfxVolume <= 0.0) {
      return;
    }
    _playedCues.add(cue);
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
  }

  @override
  void setSfxVolume(double volume) {
    if (!volume.isFinite) return;
    _sfxVolume = volume.clamp(0.0, 1.0).toDouble();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
