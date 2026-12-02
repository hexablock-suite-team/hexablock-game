import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/audio/audioplayers_audio_service.dart';
import 'package:hexa/infrastructure/audio/sound_asset_registry.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';
import '../_support/robots/settings_robot.dart';

final Piece<HexColor> _defeatPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.red,
  const Coord(1, -1): HexColor.red,
  const Coord(0, 1): HexColor.red,
  const Coord(-1, 0): HexColor.red,
});

VariantUiRegistry _defeatUiRegistry() {
  final factory = HexaLinesFactory(
    boardRadius: 1,
    catalog: <Piece<HexColor>>[_defeatPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('Audio UI tap cues and infrastructure degradation', () {
    testWidgets(
      'should_play_ui_tap_on_home_settings_resume_and_settings_controls_when_tapped',
      (tester) async {
        // Given
        final audio = FakeAudioService();
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        final settingsRobot = SettingsRobot(tester);
        audio.clear();

        // When — Tap Home Settings button
        await settingsRobot.openFromHome();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();

        // When — Select Theme & Language controls and tap Settings Back button
        await settingsRobot.selectThemeLabel('Dark');
        await settingsRobot.selectLanguageLabel('Español');
        await settingsRobot.tapBack();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            SoundCue.uiTap,
            SoundCue.uiTap,
            SoundCue.uiTap,
          ]),
        );

        // Given — Create a real saved session by playing one move and returning
        await robot.openVariantFromHome('hexa_merge');
        await robot.tapDirection(HexDirection.e);
        await robot.tapBackToHome();
        audio.clear();

        // When — Tap variant card then New Game button in Resume dialog
        await robot.home.tapVariant('hexa_merge');
        expect(robot.home.resumeDialog, findsOneWidget);
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();

        await robot.home.tapNewGame();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));

        // Given — Create another saved session and test Continue button
        await robot.tapDirection(HexDirection.e);
        await robot.tapBackToHome();
        audio.clear();

        // When — Tap variant card then Continue button in Resume dialog
        await robot.home.tapVariant('hexa_merge');
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();
        await robot.home.tapContinue();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_play_ui_tap_on_direction_pad_and_game_back_when_tapped',
      (tester) async {
        // Given — Hexa Merge active session
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');
        audio.clear();

        // When — Tap direction pad then Game back button
        await robot.tapDirection(HexDirection.e);
        expect(
          audio.playedCues.where((cue) => cue == SoundCue.uiTap),
          equals(const <SoundCue>[SoundCue.uiTap]),
        );
        audio.clear();

        await robot.tapBackToHome();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_play_ui_tap_on_play_again_and_overlay_home_when_tapped',
      (tester) async {
        // Given — Single-move defeat session to test Play Again & overlay Home
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [101]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        expect(robot.gameOverOverlay, findsOneWidget);
        audio.clear();

        // When — Tap Play Again
        await robot.tapPlayAgain();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();

        // When — Trigger Game Over again and tap overlay Home
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.piecePlace,
            SoundCue.gameOver,
          ]),
        );
        audio.clear();
        await robot.tapOverlayHome();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_play_ui_tap_on_pause_resume_and_exit_when_tapped',
      (tester) async {
        // Given — Active Hexa Lines session
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        audio.clear();

        // When — Tap Pause, Resume, Pause, and Exit
        await robot.tapPause();
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();

        await robot.tapPauseResume();
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
        audio.clear();

        await robot.tapPause();
        audio.clear();
        await robot.tapPauseExit();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_degrade_silently_when_asset_is_missing_or_audio_plugin_fails',
      (tester) async {
        // Given
        final registry = SoundAssetRegistry()
          ..register(SoundCue.uiTap, 'audio/ui_tap.wav');
        final service = AudioplayersAudioService(
          assetRegistry: registry,
          playerFactory: () => throw StateError('No audio platform in test'),
        );

        // When / Then — Missing cue, plugin failure, mute, volume, dispose all stay safe
        await service.play(const SoundCue('unregistered.cue'));
        await service.play(SoundCue.uiTap);
        service.setSfxVolume(0.5);
        service.setSfxEnabled(false);
        await service.play(SoundCue.uiTap);
        await service.dispose();

        expect(service.sfxEnabled, isFalse);
        expect(service.sfxVolume, equals(0.5));
        expect(registry.contains(SoundCue.uiTap), isTrue);
        expect(
          () => registry.register(SoundCue.uiTap, 'audio/duplicate.wav'),
          throwsArgumentError,
        );
      },
    );
  });
}
