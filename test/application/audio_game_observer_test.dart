import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';

final class _FakeCustomDomainEvent implements IDomainEvent {
  final int magnitude;

  const _FakeCustomDomainEvent(this.magnitude);
}

final class _BatchCapturingMapper implements ISoundEventMapper {
  final List<List<IDomainEvent>> recordedBatches = <List<IDomainEvent>>[];
  final SoundCue cueToEmit;

  _BatchCapturingMapper(this.cueToEmit);

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    recordedBatches.add(List<IDomainEvent>.unmodifiable(events));
    return <SoundCue>[cueToEmit];
  }
}

final class _FakeCustomEventMapper implements ISoundEventMapper {
  static const SoundCue customBurst = SoundCue('fake_custom.burst');

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    final bursts = events.whereType<_FakeCustomDomainEvent>().toList();
    if (bursts.isEmpty) {
      return const <SoundCue>[];
    }
    return const <SoundCue>[customBurst];
  }
}

final class _ThrowingSoundMapper implements ISoundEventMapper {
  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    throw StateError('mapper failure');
  }
}

final class _ThrowingAudioService implements IAudioService {
  final bool throwSync;

  _ThrowingAudioService({this.throwSync = false});

  @override
  bool get sfxEnabled => true;

  @override
  double get sfxVolume => 1.0;

  @override
  Future<void> play(SoundCue cue) {
    if (throwSync) {
      throw StateError('sync audio failure');
    }
    return Future<void>.error(StateError('async audio failure'));
  }

  @override
  void setSfxEnabled(bool enabled) {}

  @override
  void setSfxVolume(double volume) {}

  @override
  Future<void> dispose() async {}
}

final class _CustomEventRules extends StubRules {
  final List<IDomainEvent> extraApplyEvents;

  _CustomEventRules({this.extraApplyEvents = const <IDomainEvent>[]});

  @override
  Transition<FakeState> apply(FakeState state, FakeMove move) {
    final base = super.apply(state, move);
    return Transition<FakeState>(
      state: base.state,
      events: <IDomainEvent>[...base.events, ...extraApplyEvents],
    );
  }
}

void main() {
  group('EngineSoundMapper', () {
    test(
      'should_map_lifecycle_events_and_silence_move_played_when_engine_mapper_invoked',
      () {
        // Given
        const mapper = EngineSoundMapper();
        const events = <IDomainEvent>[
          MovePlayed<FakeMove>(FakeMove.place(Coord(0, 0), 'A')),
          MoveUndone(),
          MoveRedone(),
          Victory(),
          GameOver(),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, const <SoundCue>[
          SoundCue.undo,
          SoundCue.redo,
          SoundCue.victory,
          SoundCue.gameOver,
        ]);
      },
    );

    test(
      'should_ignore_unknown_domain_events_when_engine_mapper_invoked',
      () {
        // Given
        const mapper = EngineSoundMapper();

        // When
        final cues = mapper.map(const <IDomainEvent>[
          _FakeCustomDomainEvent(3),
          MovePlayed<FakeMove>(FakeMove.place(Coord(0, 0), 'A')),
        ]);

        // Then
        expect(cues, isEmpty);
      },
    );
  });

  group('SoundEventMapperRegistry', () {
    test(
      'should_register_lookup_and_reject_duplicate_game_ids_when_using_mapper_registry',
      () {
        // Given
        final registry = SoundEventMapperRegistry();
        final mapper = _FakeCustomEventMapper();

        // When
        registry.register('custom_game', mapper);

        // Then
        expect(registry.contains('custom_game'), isTrue);
        expect(registry.tryGet('custom_game'), same(mapper));
        expect(registry.tryGet('unregistered'), isNull);
        expect(
          () => registry.register('custom_game', _FakeCustomEventMapper()),
          throwsArgumentError,
        );
      },
    );
  });

  group('AudioGameObserver', () {
    test(
      'should_coalesce_synchronous_turn_events_into_single_microtask_batch_when_published',
      () async {
        // Given
        final audioService = FakeAudioService();
        final capturingMapper = _BatchCapturingMapper(
          const SoundCue('test.coalesced'),
        );
        final registry = SoundEventMapperRegistry()
          ..register('test_variant', capturingMapper);
        final observer = AudioGameObserver(
          gameId: 'test_variant',
          audioService: audioService,
          mapperRegistry: registry,
        );

        // When — Publish multiple events synchronously within a single turn tick
        observer.onEvent(const _FakeCustomDomainEvent(1));
        observer.onEvent(const _FakeCustomDomainEvent(2));
        observer.onEvent(
          const MovePlayed<FakeMove>(FakeMove.place(Coord(0, 0), 'A')),
        );

        // Then — Nothing plays synchronously before the microtask flush
        expect(audioService.playedCues, isEmpty);
        expect(capturingMapper.recordedBatches, isEmpty);

        // When — Microtask flush runs
        await Future<void>.delayed(Duration.zero);

        // Then — All 3 synchronous events arrived in one batch
        expect(capturingMapper.recordedBatches, hasLength(1));
        expect(capturingMapper.recordedBatches.single, hasLength(3));
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue('test.coalesced'),
        ]);
      },
    );

    test(
      'should_emit_undo_redo_victory_and_game_over_cues_when_engine_publishes_events',
      () async {
        // Given
        final audioService = FakeAudioService();
        final engine = GameEngine<FakeCell, FakeMove, FakeState>(
          rules: StubRules(),
          scoring: const FixedScoringPolicy(10),
        );
        final undoable = UndoableEngine<FakeCell, FakeMove, FakeState>(
          inner: engine,
          history: BoundedUndoHistory<FakeState>(limit: 2, allowRedo: true),
        );
        final observer = AudioGameObserver(
          gameId: 'unregistered_variant',
          audioService: audioService,
        );
        undoable.subscribe(observer);
        undoable.start(
          FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );

        // When — Normal move (MovePlayed only -> silent), undo, redo, victory
        undoable.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await Future<void>.delayed(Duration.zero);
        expect(audioService.playedCues, isEmpty);

        undoable.undo();
        await Future<void>.delayed(Duration.zero);
        undoable.redo();
        await Future<void>.delayed(Duration.zero);
        undoable.submit(const FakeMove.win());
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.undo,
          SoundCue.redo,
          SoundCue.victory,
        ]);

        // Given — Fresh session reaching GameOver
        audioService.clear();
        undoable.start(
          FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );

        // When
        undoable.submit(const FakeMove.lose());
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(audioService.playedCues, const <SoundCue>[SoundCue.gameOver]);
      },
    );

    test(
      'should_degrade_silently_when_mapper_missing_or_mapper_or_audio_throws',
      () async {
        // Given — Missing variant mapper + failing mapper + failing audio services
        final audioService = FakeAudioService();
        final missingMapperObserver = AudioGameObserver(
          gameId: 'no_mapper',
          audioService: audioService,
          mapperRegistry: SoundEventMapperRegistry(),
        );
        final throwingMapperRegistry = SoundEventMapperRegistry()
          ..register('broken_mapper', _ThrowingSoundMapper());
        final throwingMapperObserver = AudioGameObserver(
          gameId: 'broken_mapper',
          audioService: audioService,
          mapperRegistry: throwingMapperRegistry,
        );
        final syncThrowingAudioObserver = AudioGameObserver(
          gameId: 'no_mapper',
          audioService: _ThrowingAudioService(throwSync: true),
        );
        final asyncThrowingAudioObserver = AudioGameObserver(
          gameId: 'no_mapper',
          audioService: _ThrowingAudioService(throwSync: false),
        );

        // When
        missingMapperObserver.onEvent(const _FakeCustomDomainEvent(1));
        missingMapperObserver.onEvent(const Victory());
        throwingMapperObserver.onEvent(const _FakeCustomDomainEvent(2));
        throwingMapperObserver.onEvent(const GameOver());
        syncThrowingAudioObserver.onEvent(const Victory());
        asyncThrowingAudioObserver.onEvent(const Victory());
        await Future<void>.delayed(Duration.zero);

        // Then — No exception thrown; core cues still play when audio works
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.victory,
          SoundCue.gameOver,
        ]);
      },
    );

    test(
      'should_cancel_queued_microtask_and_ignore_events_when_disposed',
      () async {
        // Given
        final audioService = FakeAudioService();
        final observer = AudioGameObserver(
          gameId: 'test_variant',
          audioService: audioService,
        );

        // When — Emit event, dispose before microtask flushes, and emit again
        observer.onEvent(const Victory());
        observer.dispose();
        observer.onEvent(const GameOver());
        await Future<void>.delayed(Duration.zero);

        // Then — Zero cues played
        expect(audioService.playedCues, isEmpty);
        expect(audioService.attemptedCues, isEmpty);
      },
    );

    test(
      'should_emit_custom_cue_for_fake_domain_event_via_registered_mapper_when_open_closed_extended',
      () async {
        // Given — Real GameEngine with StubRules emitting a fake IDomainEvent
        final audioService = FakeAudioService();
        final registry = SoundEventMapperRegistry()
          ..register('custom_ocp_variant', _FakeCustomEventMapper());
        final engine = GameEngine<FakeCell, FakeMove, FakeState>(
          rules: _CustomEventRules(
            extraApplyEvents: const <IDomainEvent>[
              _FakeCustomDomainEvent(1),
              _FakeCustomDomainEvent(2),
            ],
          ),
          scoring: const FixedScoringPolicy(5),
        );
        final observer = AudioGameObserver(
          gameId: 'custom_ocp_variant',
          audioService: audioService,
          mapperRegistry: registry,
        );
        engine.subscribe(observer);
        engine.start(
          FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );

        // When
        final result = engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await Future<void>.delayed(Duration.zero);

        // Then — Custom cue emitted once for coalesced fake events; MovePlayed silent
        expect(result.accepted, isTrue);
        expect(audioService.playedCues, const <SoundCue>[
          _FakeCustomEventMapper.customBurst,
        ]);
      },
    );
  });
}
