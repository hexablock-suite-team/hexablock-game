import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import 'hexa_lines_sound_cues.dart';

/// Pure-Dart [ISoundEventMapper] for Hexa Lines (`hexa_lines`) turn event
/// batches (`ADR-0010`).
///
/// Coalesces a turn's synchronous domain events into a single crisp cue:
/// - 2+ [LineCleared] events -> [HexaLinesSoundCues.comboClear]
/// - 1 [LineCleared] event -> [HexaLinesSoundCues.lineClear]
/// - [PiecePlaced] without line clears -> [HexaLinesSoundCues.piecePlace]
/// - [PieceRotated] -> [HexaLinesSoundCues.pieceRotate]
/// - [TrayRefilled] and other events -> silent
final class HexaLinesSoundMapper implements ISoundEventMapper {
  const HexaLinesSoundMapper();

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    var lineClearedCount = 0;
    var hasPiecePlaced = false;
    var hasPieceRotated = false;
    for (final event in events) {
      if (event is LineCleared) {
        lineClearedCount++;
      } else if (event is PiecePlaced) {
        hasPiecePlaced = true;
      } else if (event is PieceRotated) {
        hasPieceRotated = true;
      }
    }
    if (lineClearedCount >= 2) {
      return const <SoundCue>[HexaLinesSoundCues.comboClear];
    }
    if (lineClearedCount == 1) {
      return const <SoundCue>[HexaLinesSoundCues.lineClear];
    }
    if (hasPiecePlaced) {
      return const <SoundCue>[HexaLinesSoundCues.piecePlace];
    }
    if (hasPieceRotated) {
      return const <SoundCue>[HexaLinesSoundCues.pieceRotate];
    }
    return const <SoundCue>[];
  }
}
