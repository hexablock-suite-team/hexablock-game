import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_audio_service.dart';

void main() {
  group('HexaFitSoundMapper', () {
    test('should_emit_piece_place_cue_when_fit_piece_is_placed', () {
      // Given
      const mapper = HexaFitSoundMapper();
      final events = <IDomainEvent>[
        FitPiecePlaced(
          pieceId: const PieceId(0),
          coords: const <Coord>[Coord(0, 0), Coord(1, 0)],
        ),
        const MovePlayed<FitMove>(
          FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        ),
      ];

      // When
      final cues = mapper.map(events);

      // Then
      expect(cues, equals(const <SoundCue>[HexaFitSoundCues.piecePlace]));
    });

    test('should_emit_piece_rotate_cue_when_fit_piece_is_rotated', () {
      // Given
      const mapper = HexaFitSoundMapper();
      const events = <IDomainEvent>[
        FitPieceRotated(pieceId: PieceId(1), steps: 1),
        MovePlayed<FitMove>(FitRotatePiece(pieceId: PieceId(1), steps: 1)),
      ];

      // When
      final cues = mapper.map(events);

      // Then
      expect(cues, equals(const <SoundCue>[HexaFitSoundCues.pieceRotate]));
    });

    test('should_emit_piece_remove_cue_when_fit_piece_is_removed', () {
      // Given
      const mapper = HexaFitSoundMapper();
      final events = <IDomainEvent>[
        FitPieceRemoved(
          pieceId: const PieceId(0),
          coords: const <Coord>[Coord(0, 0)],
        ),
        const MovePlayed<FitMove>(FitRemovePiece(pieceId: PieceId(0))),
      ];

      // When
      final cues = mapper.map(events);

      // Then
      expect(cues, equals(const <SoundCue>[HexaFitSoundCues.pieceRemove]));
    });

    test(
      'should_remain_silent_when_events_are_empty_or_engine_lifecycle_only',
      () {
        // Given
        const mapper = HexaFitSoundMapper();

        // When
        final emptyCues = mapper.map(const <IDomainEvent>[]);
        final lifecycleCues = mapper.map(const <IDomainEvent>[
          MoveUndone(),
          MoveRedone(),
          Victory(),
        ]);

        // Then
        expect(emptyCues, isEmpty);
        expect(lifecycleCues, isEmpty);
      },
    );
  });

  group('AudioGameObserver with HexaFitSoundMapper', () {
    test(
      'should_play_piece_place_and_victory_cues_when_winning_placement_completes_level',
      () async {
        // Given
        final audio = FakeAudioService();
        final registry = SoundEventMapperRegistry()
          ..register(HexaFitFactory.defaultGameId, const HexaFitSoundMapper());
        final observer = AudioGameObserver(
          gameId: HexaFitFactory.defaultGameId,
          audioService: audio,
          mapperRegistry: registry,
        );

        // When
        observer.onEvent(
          FitPiecePlaced(
            pieceId: const PieceId(1),
            coords: const <Coord>[Coord(0, 1)],
          ),
        );
        observer.onEvent(
          const MovePlayed<FitMove>(
            FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
          ),
        );
        observer.onEvent(const Victory());
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.piecePlace,
            SoundCue.victory,
          ]),
        );
        observer.dispose();
      },
    );

    test(
      'should_play_undo_and_redo_cues_when_engine_emits_history_events',
      () async {
        // Given
        final audio = FakeAudioService();
        final registry = SoundEventMapperRegistry()
          ..register(HexaFitFactory.defaultGameId, const HexaFitSoundMapper());
        final observer = AudioGameObserver(
          gameId: HexaFitFactory.defaultGameId,
          audioService: audio,
          mapperRegistry: registry,
        );

        // When
        observer.onEvent(const MoveUndone());
        await Future<void>.delayed(Duration.zero);
        observer.onEvent(const MoveRedone());
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[SoundCue.undo, SoundCue.redo]),
        );
        observer.dispose();
      },
    );
  });
}
