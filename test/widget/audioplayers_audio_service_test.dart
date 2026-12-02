import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/audio/audioplayers_audio_service.dart';
import 'package:hexa/infrastructure/audio/sound_asset_registry.dart';

/// Records every platform channel invocation made by real [AudioPlayer]
/// instances and mimics Android `PlayerMode.lowLatency` (`SoundPoolPlayer`)
/// behavior: `setSourceUrl` emits `audio.onPrepared`, `getCurrentPosition`
/// returns `null`, and `audio.onComplete` is never emitted.
final class _FakeAudioplayersChannelHarness {
  static const MethodChannel _playersChannel = MethodChannel(
    'xyz.luan/audioplayers',
  );
  static const MethodChannel _globalChannel = MethodChannel(
    'xyz.luan/audioplayers.global',
  );
  static const MethodChannel _globalEventsChannel = MethodChannel(
    'xyz.luan/audioplayers.global/events',
  );
  static const StandardMethodCodec _codec = StandardMethodCodec();

  final TestDefaultBinaryMessenger _messenger;
  final List<MethodCall> calls = <MethodCall>[];
  final Set<String> _registeredEventChannels = <String>{};

  _FakeAudioplayersChannelHarness(this._messenger);

  void install() {
    _messenger.setMockMethodCallHandler(_globalChannel, (call) async => 1);
    _messenger.setMockMethodCallHandler(_globalEventsChannel, (call) async {
      return null;
    });
    _messenger.setMockMethodCallHandler(_playersChannel, _handlePlayerCall);
  }

  void uninstall() {
    _messenger.setMockMethodCallHandler(_playersChannel, null);
    _messenger.setMockMethodCallHandler(_globalChannel, null);
    _messenger.setMockMethodCallHandler(_globalEventsChannel, null);
    for (final channelName in _registeredEventChannels) {
      _messenger.setMockMethodCallHandler(MethodChannel(channelName), null);
    }
    _registeredEventChannels.clear();
  }

  List<MethodCall> callsNamed(String method) =>
      calls.where((call) => call.method == method).toList(growable: false);

  Future<Object?> _handlePlayerCall(MethodCall call) async {
    calls.add(call);
    final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
    final playerId = args['playerId'] as String?;

    switch (call.method) {
      case 'create':
        if (playerId != null) {
          _registerPlayerEvents(playerId);
        }
        return 1;
      case 'setSourceUrl':
        if (playerId != null) {
          scheduleMicrotask(() => _emitPrepared(playerId));
        }
        return 1;
      case 'getCurrentPosition':
      case 'getDuration':
        // Android SoundPoolPlayer cannot report position or duration.
        return null;
      default:
        return 1;
    }
  }

  void _registerPlayerEvents(String playerId) {
    final channelName = 'xyz.luan/audioplayers/events/$playerId';
    _registeredEventChannels.add(channelName);
    _messenger.setMockMethodCallHandler(
      MethodChannel(channelName),
      (call) async => null,
    );
  }

  void _emitPrepared(String playerId) {
    final channelName = 'xyz.luan/audioplayers/events/$playerId';
    final encoded = _codec.encodeSuccessEnvelope(<String, Object?>{
      'event': 'audio.onPrepared',
      'value': true,
    });
    unawaited(
      _messenger.handlePlatformMessage(channelName, encoded, (ByteData? _) {}),
    );
  }
}

final class _StubAudioCache extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => '/virtual/$fileName';
}

AudioPlayer _createTestAudioPlayer() =>
    AudioPlayer()..audioCache = _StubAudioCache();

void main() {
  group('AudioplayersAudioService performance and player lifecycle', () {
    late _FakeAudioplayersChannelHarness harness;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      harness = _FakeAudioplayersChannelHarness(
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger,
      )..install();
    });

    tearDown(() {
      harness.uninstall();
    });

    final androidVariant = TargetPlatformVariant.only(TargetPlatform.android);

    testWidgets(
      'should_disable_position_updater_and_never_poll_position_when_playing_cues',
      variant: androidVariant,
      (tester) async {
        // Given
        final registry = SoundAssetRegistry()
          ..register(SoundCue.uiTap, 'audio/ui_tap.wav')
          ..register(SoundCue.undo, 'audio/undo.wav');
        final service = AudioplayersAudioService(
          assetRegistry: registry,
          playerFactory: _createTestAudioPlayer,
        );
        addTearDown(() async {
          await tester.runAsync(service.dispose);
        });

        // When — Play 25 cues like a real gameplay session and pump frames
        await tester.runAsync(() async {
          for (var i = 0; i < 25; i++) {
            await service.play(i.isEven ? SoundCue.uiTap : SoundCue.undo);
          }
        });
        for (var frame = 0; frame < 10; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }

        // Then — Zero position polls and no lingering frame callbacks
        expect(harness.callsNamed('getCurrentPosition'), isEmpty);
        expect(SchedulerBinding.instance.transientCallbackCount, equals(0));
      },
    );

    testWidgets(
      'should_reuse_loaded_player_slot_without_reloading_source_when_replaying_same_cue',
      (tester) async {
        // Given
        final registry = SoundAssetRegistry()
          ..register(SoundCue.uiTap, 'audio/ui_tap.wav');
        final service = AudioplayersAudioService(
          assetRegistry: registry,
          playerFactory: _createTestAudioPlayer,
        );
        addTearDown(() async {
          await tester.runAsync(service.dispose);
        });

        // When — Replay the exact same cue 10 times
        await tester.runAsync(() async {
          for (var i = 0; i < 10; i++) {
            await service.play(SoundCue.uiTap);
          }
        });

        // Then — Source, player mode, and release mode configured once; replays use stop + resume
        expect(harness.callsNamed('create'), hasLength(1));
        expect(harness.callsNamed('setPlayerMode'), hasLength(1));
        expect(harness.callsNamed('setReleaseMode'), hasLength(1));
        expect(harness.callsNamed('setSourceUrl'), hasLength(1));
        expect(harness.callsNamed('resume'), hasLength(10));
        expect(harness.callsNamed('stop').length, greaterThanOrEqualTo(9));
      },
    );

    testWidgets(
      'should_release_evicted_player_before_switching_asset_when_pool_is_full',
      (tester) async {
        // Given — Pool of size 2 with 3 distinct cues
        const cueA = SoundCue('test.a');
        const cueB = SoundCue('test.b');
        const cueC = SoundCue('test.c');
        final registry = SoundAssetRegistry()
          ..register(cueA, 'audio/a.wav')
          ..register(cueB, 'audio/b.wav')
          ..register(cueC, 'audio/c.wav');
        final service = AudioplayersAudioService(
          assetRegistry: registry,
          poolSize: 2,
          playerFactory: _createTestAudioPlayer,
        );
        addTearDown(() async {
          await tester.runAsync(service.dispose);
        });

        // When — Warm both slots, touch cueA so cueB becomes LRU, then play cueC
        await tester.runAsync(() async {
          await service.play(cueA);
          await service.play(cueB);
          await service.play(cueA);
          harness.calls.clear();
          await service.play(cueC);
        });

        // Then — Evicted slot calls release() before setSourceUrl() for cueC
        final methods = harness.calls.map((c) => c.method).toList();
        final releaseIndex = methods.indexOf('release');
        final setSourceIndex = methods.indexOf('setSourceUrl');
        expect(releaseIndex, greaterThanOrEqualTo(0));
        expect(setSourceIndex, greaterThan(releaseIndex));
      },
    );

    testWidgets(
      'should_configure_non_stealing_game_audio_context_when_initializing_native_player',
      variant: androidVariant,
      (tester) async {
        // Given
        final registry = SoundAssetRegistry()
          ..register(SoundCue.uiTap, 'audio/ui_tap.wav');
        final service = AudioplayersAudioService(
          assetRegistry: registry,
          playerFactory: _createTestAudioPlayer,
        );
        addTearDown(() async {
          await tester.runAsync(service.dispose);
        });

        // When
        await tester.runAsync(() async {
          await service.play(SoundCue.uiTap);
          await service.play(SoundCue.uiTap);
        });

        // Then — AudioContext configured once with AndroidAudioFocus.none + game usage
        final contextCalls = harness.callsNamed('setAudioContext');
        expect(contextCalls, hasLength(1));
        final args = contextCalls.single.arguments as Map<Object?, Object?>;
        expect(args['audioFocus'], equals(AndroidAudioFocus.none.value));
        expect(args['usageType'], equals(AndroidUsageType.game.value));
        expect(
          args['contentType'],
          equals(AndroidContentType.sonification.value),
        );
      },
    );
  });
}
