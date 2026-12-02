import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'hexa_fit_sound_cues.dart';

/// Pure-Dart [ISoundEventMapper] for Hexa Fit (`hexa_fit`) turn event batches
/// (`ADR-0010`).
///
/// Maps:
/// - [FitPiecePlaced] -> [HexaFitSoundCues.piecePlace]
/// - [FitPieceRemoved] -> [HexaFitSoundCues.pieceRemove]
/// - [FitPieceRotated] -> [HexaFitSoundCues.pieceRotate]
/// - Other/empty events -> silent (engine lifecycle cues such as `undo`,
///   `redo`, and `victory` are emitted separately by [EngineSoundMapper]).
final class HexaFitSoundMapper implements ISoundEventMapper {
  const HexaFitSoundMapper();

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    for (final event in events) {
      switch (event) {
        case FitPiecePlaced():
          return const <SoundCue>[HexaFitSoundCues.piecePlace];
        case FitPieceRemoved():
          return const <SoundCue>[HexaFitSoundCues.pieceRemove];
        case FitPieceRotated():
          return const <SoundCue>[HexaFitSoundCues.pieceRotate];
        default:
          break;
      }
    }
    return const <SoundCue>[];
  }
}
