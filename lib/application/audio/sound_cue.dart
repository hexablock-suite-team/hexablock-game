/// Open immutable string-ID value object identifying a logical sound effect cue
/// (`ADR-0010`).
///
/// Central variant-agnostic cues are declared as static constants here;
/// variant-specific cues are defined alongside their sound mappers in outer
/// layers without modifying this type.
final class SoundCue {
  static const SoundCue uiTap = SoundCue('core.ui_tap');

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
