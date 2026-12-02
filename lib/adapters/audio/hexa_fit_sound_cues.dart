import 'package:hexa/application/application.dart';

/// Hexa Fit (`hexa_fit`) logical [SoundCue] constants (`ADR-0010`).
///
/// Scoped under `hexa_fit.*` so variant cues remain decoupled from the core
/// [SoundCue] type.
abstract final class HexaFitSoundCues {
  static const SoundCue piecePickup = SoundCue('hexa_fit.piece_pickup');
  static const SoundCue piecePlace = SoundCue('hexa_fit.piece_place');
  static const SoundCue pieceRotate = SoundCue('hexa_fit.piece_rotate');
  static const SoundCue pieceRemove = SoundCue('hexa_fit.piece_remove');
  static const SoundCue pieceSnapBack = SoundCue('hexa_fit.piece_snap_back');
}
