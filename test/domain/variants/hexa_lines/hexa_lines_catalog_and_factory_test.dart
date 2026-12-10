import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';

void main() {
  group('defaultHexaLinesCatalog', () {
    test(
      'should_expose_13_unmodifiable_1_to_5_cell_pieces_anchored_at_origin_when_inspected',
      () {
        // Given / When
        final catalog = defaultHexaLinesCatalog;

        // Then
        expect(catalog, hasLength(13));
        expect(() => catalog.add(catalog.first), throwsUnsupportedError);
        for (final piece in catalog) {
          expect(piece.cellCount, inInclusiveRange(1, 5));
          expect(piece.cells.containsKey(const Coord(0, 0)), isTrue);
        }
        final colors = {
          for (final piece in catalog) ...piece.cells.values,
        };
        expect(colors, equals(HexColor.values.toSet()));
      },
    );

    test(
      'should_contain_only_connected_and_rotation_distinct_polyhexes_when_validated',
      () {
        // Given
        const topology = HexTopology();
        final canonicalRotationClasses = <String>{};

        String translationSignature(Iterable<Coord> coords) {
          final sorted = coords.toList()
            ..sort((a, b) {
              final byQ = a.q.compareTo(b.q);
              return byQ != 0 ? byQ : a.r.compareTo(b.r);
            });
          final anchor = sorted.first;
          return [
            for (final c in sorted) '${c.q - anchor.q},${c.r - anchor.r}',
          ].join(';');
        }

        // When / Then
        for (final piece in defaultHexaLinesCatalog) {
          final coords = piece.cells.keys.toSet();

          final visited = <Coord>{coords.first};
          final queue = <Coord>[coords.first];
          while (queue.isNotEmpty) {
            final current = queue.removeLast();
            for (final neighbor in topology.neighbors(current)) {
              if (coords.contains(neighbor) && visited.add(neighbor)) {
                queue.add(neighbor);
              }
            }
          }
          expect(visited, equals(coords));

          final rotationSignatures = [
            for (var step = 0; step < topology.rotationSteps; step++)
              translationSignature(
                piece.rotate(step, topology).cells.keys,
              ),
          ]..sort();
          expect(
            canonicalRotationClasses.add(rotationSignatures.first),
            isTrue,
          );
        }
        expect(canonicalRotationClasses, hasLength(13));
      },
    );
  });

  group('HexaLinesFactory and domain guards', () {
    test(
      'should_register_and_expose_endless_capabilities_without_undo_or_timer_when_assembled',
      () {
        // Given
        final registry = GameVariantRegistry();
        final factory = HexaLinesFactory();

        // When
        registry.register(factory);
        final assembled = const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 7),
        );

        // Then
        expect(factory.gameId, equals('hexa_lines'));
        expect(factory.mode, equals(GameMode.endless));
        expect(factory.isTimed, isFalse);
        expect(factory.createHistory(), isNull);
        expect(factory.createProgressModel(), isA<HighScoreProgress>());
        expect(registry.get('hexa_lines'), same(factory));
        expect(assembled.undoable, isNull);
        expect(assembled.timed, isNull);
        expect(assembled.seeded, isNotNull);
      },
    );

    test(
      'should_construct_default_piece_source_when_factory_methods_are_called_without_assembler',
      () {
        // Given
        final factory = HexaLinesFactory();

        // When
        final initialState = factory.createInitialState(
          const EndlessConfig(seed: 19),
        );
        final rules = factory.createRules(SeededRandom(19));

        // Then
        expect(initialState.board.shape.cells(), hasLength(61));
        expect(initialState.tray, hasLength(3));
        expect(initialState.tray.every((piece) => piece != null), isTrue);
        expect(rules, isA<HexaLinesRules>());
      },
    );

    test(
      'should_throw_argument_error_when_configured_with_invalid_parameters',
      () {
        // Given / When / Then
        expect(() => HexaLinesFactory(boardRadius: 0), throwsArgumentError);
        expect(() => HexaLinesFactory(traySize: 0), throwsArgumentError);
        expect(() => HexaLinesFactory(catalog: const []), throwsArgumentError);
      },
    );

    test(
      'should_throw_argument_error_when_initial_state_receives_non_endless_config',
      () {
        // Given
        final factory = HexaLinesFactory();
        final levelConfig = LevelConfig<HexColor>(
          levelId: 'not_endless',
          shape: HexagonShape(2),
          pieces: [defaultHexaLinesCatalog.first],
        );

        // When / Then
        expect(
          () => factory.createInitialState(levelConfig),
          throwsArgumentError,
        );
      },
    );

    test(
      'should_throw_argument_error_when_lines_state_has_negative_streak',
      () {
        // Given
        final board = BoardBuilder.hex<HexColor>(radius: 1).buildHex();

        // When / Then
        expect(
          () => LinesState(board: board, tray: const [null], streak: -1),
          throwsArgumentError,
        );
      },
    );

    test(
      'should_throw_argument_error_when_rules_tray_size_is_non_positive',
      () {
        // Given
        final source = FixedPieceSource<Piece<HexColor>>([
          defaultHexaLinesCatalog.first,
        ]);

        // When / Then
        expect(
          () => HexaLinesRules(pieceSource: source, traySize: 0),
          throwsArgumentError,
        );
      },
    );
  });
}
