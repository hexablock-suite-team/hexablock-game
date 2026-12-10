import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

void main() {
  group('HexaLinesSoundMapper', () {
    test(
      'should_emit_piece_place_cue_when_piece_placed_without_line_clear',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        const events = <IDomainEvent>[
          PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 3),
          MovePlayed<LinesMove>(
            PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
          ),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaLinesSoundCues.piecePlace]));
      },
    );

    test(
      'should_emit_line_clear_cue_without_piece_place_when_single_line_cleared',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        final line = Line(
          axis: LineAxis.q,
          index: 0,
          coords: const <Coord>[Coord(0, -1), Coord(0, 0), Coord(0, 1)],
        );
        final events = <IDomainEvent>[
          const PiecePlaced(slotIndex: 1, origin: Coord(0, 0), cellCount: 1),
          LineCleared(line),
          const MovePlayed<LinesMove>(
            PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
          ),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaLinesSoundCues.lineClear]));
      },
    );

    test(
      'should_coalesce_multiple_line_clears_into_single_combo_clear_cue_when_combo_occurs',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        final lineQ = Line(
          axis: LineAxis.q,
          index: 0,
          coords: const <Coord>[Coord(0, -1), Coord(0, 0), Coord(0, 1)],
        );
        final lineR = Line(
          axis: LineAxis.r,
          index: 0,
          coords: const <Coord>[Coord(-1, 0), Coord(0, 0), Coord(1, 0)],
        );
        final events = <IDomainEvent>[
          const PiecePlaced(slotIndex: 2, origin: Coord(0, 0), cellCount: 1),
          LineCleared(lineQ),
          LineCleared(lineR),
          TrayRefilled([
            Piece<HexColor>(<Coord, HexColor>{
              const Coord(0, 0): HexColor.red,
            }),
          ]),
          const MovePlayed<LinesMove>(
            PlacePiece(slotIndex: 2, origin: Coord(0, 0)),
          ),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaLinesSoundCues.comboClear]));
      },
    );

    test(
      'should_remain_silent_when_only_tray_refilled_or_empty_events_occur',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        final refillEvents = <IDomainEvent>[
          TrayRefilled([
            Piece<HexColor>(<Coord, HexColor>{
              const Coord(0, 0): HexColor.cyan,
            }),
          ]),
        ];

        // When
        final refillCues = mapper.map(refillEvents);
        final emptyCues = mapper.map(const <IDomainEvent>[]);

        // Then
        expect(refillCues, isEmpty);
        expect(emptyCues, isEmpty);
      },
    );

    test(
      'should_emit_only_piece_place_when_piece_placed_triggers_tray_refill_without_clear',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        final events = <IDomainEvent>[
          const PiecePlaced(slotIndex: 2, origin: Coord(1, 0), cellCount: 2),
          TrayRefilled([
            Piece<HexColor>(<Coord, HexColor>{
              const Coord(0, 0): HexColor.green,
            }),
          ]),
          const MovePlayed<LinesMove>(
            PlacePiece(slotIndex: 2, origin: Coord(1, 0)),
          ),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaLinesSoundCues.piecePlace]));
      },
    );

    test(
      'should_emit_piece_rotate_cue_when_tray_piece_rotated',
      () {
        // Given
        const mapper = HexaLinesSoundMapper();
        const events = <IDomainEvent>[
          PieceRotated(slotIndex: 0, steps: 1),
          MovePlayed<LinesMove>(RotatePiece(slotIndex: 0, steps: 1)),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaLinesSoundCues.pieceRotate]));
      },
    );
  });
}
