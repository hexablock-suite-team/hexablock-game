import 'package:hexa/application/application.dart';

/// Hexa Lines (`hexa_lines`) logical [SoundCue] constants (`ADR-0010`).
///
/// Scoped under `hexa_lines.*` so variant cues remain decoupled from the core
/// [SoundCue] type.
abstract final class HexaLinesSoundCues {
  static const SoundCue piecePlace = SoundCue('hexa_lines.piece_place');
  static const SoundCue pieceRotate = SoundCue('hexa_lines.piece_rotate');
  static const SoundCue lineClear = SoundCue('hexa_lines.line_clear');
  static const SoundCue comboClear = SoundCue('hexa_lines.combo_clear');
  static const SoundCue piecePickup = SoundCue('hexa_lines.piece_pickup');
  static const SoundCue pieceSnapBack = SoundCue('hexa_lines.piece_snap_back');
}
