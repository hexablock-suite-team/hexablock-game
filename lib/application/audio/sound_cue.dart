/// Open immutable string-ID value object identifying a logical sound effect cue
/// (`ADR-0010`).
///
/// Central variant-agnostic cues are declared as static constants here;
/// variant-specific cues are defined alongside their sound mappers in outer
/// layers without modifying this type.
final class SoundCue {
  static const SoundCue uiTap = SoundCue('core.ui_tap');
  static const SoundCue undo = SoundCue('core.undo');
  static const SoundCue redo = SoundCue('core.redo');
  static const SoundCue invalidMove = SoundCue('core.invalid_move');
  static const SoundCue victory = SoundCue('core.victory');
  static const SoundCue gameOver = SoundCue('core.game_over');

  final String id;

  const SoundCue(this.id);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is SoundCue && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'SoundCue($id)';
}
